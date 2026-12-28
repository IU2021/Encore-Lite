// An ordinary test app with no link to Encore. Report only the origin of
// public methods and results of calls on our own controls.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import <CommonCrypto/CommonDigest.h>
#import <mach-o/dyld.h>

static NSString *sha256OfFile(NSString *path) {
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) return @"missing";
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *out = [NSMutableString string];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [out appendFormat:@"%02x", digest[i]];
    return out;
}

static NSArray<NSString *> *encoreImages(void) {
    NSMutableArray<NSString *> *images = [NSMutableArray array];
    NSString *own = NSBundle.mainBundle.executablePath.stringByStandardizingPath;
    uint32_t count = _dyld_image_count();
    for (uint32_t i = 0; i < count; i++) {
        const char *name = _dyld_get_image_name(i);
        if (!name) continue;
        NSString *path = @(name), *leaf = path.lastPathComponent;
        if ([path.stringByStandardizingPath isEqual:own]) continue;
        if ([leaf containsString:@"EncoreApps16"] || [leaf hasPrefix:@"EncoreUIKit"] || [path containsString:@"/encore-lite/"])
            [images addObject:path];
    }
    return images;
}

static NSString *provider(Class cls, NSString *name) {
    Method method = class_getInstanceMethod(cls, NSSelectorFromString(name));
    if (!method) return @"missing";
    Dl_info image = {0};
    if (!dladdr((const void *)method_getImplementation(method), &image) || !image.dli_fname)
        return @"unknown";
    return @(image.dli_fname).lastPathComponent;
}

static NSDictionary *providers(void) {
    NSString *input = @"writingToolsBehavior setWritingToolsBehavior: isWritingToolsActive "
        "allowedWritingToolsResultOptions setAllowedWritingToolsResultOptions: inlinePredictionType "
        "setInlinePredictionType: mathExpressionCompletionType setMathExpressionCompletionType: caretTransformForPosition:";
    NSDictionary *methods = @{
        @"UITextField":input, @"UITextView":input,
        @"UITraitCollection":@"imageDynamicRange changedTraitsFromTraitCollection: listEnvironment",
        @"UIImageView":@"imageDynamicRange preferredImageDynamicRange setPreferredImageDynamicRange:",
        @"UIKeyboardLayoutGuide":@"usesBottomSafeArea setUsesBottomSafeArea: keyboardDismissPadding setKeyboardDismissPadding:",
        @"UIScrollView":@"isScrollAnimating isZoomAnimating stopScrollingAndZooming withScrollIndicatorsShownForContentOffsetChanges:",
        @"+NSAttributedString":@"attributedStringWithAttachment:attributes:",
        @"NSAttributedString":@"prefersRTFDInRange:",
        @"+UIView":@"animateWithSpringDuration:bounce:initialSpringVelocity:delay:options:animations:completion:",
        @"UIViewController":@"setNeedsUpdateOfSupportedInterfaceOrientations",
        @"UIControl":@"performPrimaryAction",
        @"UISpringTimingParameters":@"initWithDuration:bounce: initWithDuration:bounce:initialVelocity:",
        @"+UIFeedbackGenerator":@"feedbackGeneratorForView:",
        @"+UIImpactFeedbackGenerator":@"feedbackGeneratorWithStyle:forView:",
        @"UIImpactFeedbackGenerator":@"impactOccurredAtLocation: impactOccurredWithIntensity:atLocation:",
        @"UINotificationFeedbackGenerator":@"notificationOccurred:atLocation:",
        @"UISelectionFeedbackGenerator":@"selectionChangedAtLocation:",
        @"+UIBackgroundConfiguration":@"listCellConfiguration listHeaderConfiguration listFooterConfiguration",
        @"+UIListContentConfiguration":@"headerConfiguration footerConfiguration",
    };
    NSMutableDictionary *result = [NSMutableDictionary dictionary];
    for (NSString *key in methods) {
        BOOL meta = [key hasPrefix:@"+"];
        Class cls = NSClassFromString(meta ? [key substringFromIndex:1] : key);
        if (meta) cls = object_getClass(cls);
        for (NSString *name in [methods[key] componentsSeparatedByString:@" "]) {
            result[[NSString stringWithFormat:@"%@ %@", key, name]] = provider(cls, name);
        }
    }
    return result;
}

// Record calls to the old APIs, without vibrating the test device.
@interface ProbeImpact : UIImpactFeedbackGenerator
@property(nonatomic) CGFloat intensity;
@property(nonatomic) NSUInteger impacts;
@end
@implementation ProbeImpact
- (void)impactOccurred { self.impacts++; }
- (void)impactOccurredWithIntensity:(CGFloat)value { self.intensity = value; }
@end

static NSDictionary *exerciseControls(void) {
    NSMutableDictionary *checks = [NSMutableDictionary dictionary];
    [[UIViewController new] setNeedsUpdateOfSupportedInterfaceOrientations];
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
    scroll.contentSize = CGSizeMake(100, 500);
    scroll.contentOffset = CGPointMake(0, 125);
    [scroll stopScrollingAndZooming];
    checks[@"scroll"] = @(!scroll.scrollAnimating && !scroll.zoomAnimating && scroll.contentOffset.y == 125);
    scroll.pagingEnabled = YES;
    [scroll withScrollIndicatorsShownForContentOffsetChanges:^{ scroll.contentOffset = CGPointMake(0, 175); }];
    [scroll stopScrollingAndZooming];
    checks[@"paging"] = @(scroll.contentOffset.y == 200);
    scroll.pagingEnabled = NO;
    scroll.contentInset = UIEdgeInsetsMake(4, 0, 5, 0);
    scroll.contentOffset = CGPointMake(0, 500);
    [scroll stopScrollingAndZooming];
    checks[@"edge"] = @(scroll.contentOffset.y == 405);
    UITextField *input = [UITextField new];
    input.inlinePredictionType = UITextInlinePredictionTypeYes;
    UITextView *editor = [UITextView new];
    editor.writingToolsBehavior = UIWritingToolsBehaviorDefault;
    checks[@"input"] = @(input.inlinePredictionType == UITextInlinePredictionTypeNo
        && !editor.writingToolsActive && editor.writingToolsBehavior == UIWritingToolsBehaviorNone);
    checks[@"caret"] = @(CGAffineTransformIsIdentity([input caretTransformForPosition:input.beginningOfDocument]));
    checks[@"keyboard"] = @(scroll.keyboardLayoutGuide.usesBottomSafeArea && scroll.keyboardLayoutGuide.keyboardDismissPadding == 0);
    checks[@"image"] = @([UIImageView new].preferredImageDynamicRange == UIImageDynamicRangeStandard);
    NSAttributedString *attachment = [NSAttributedString attributedStringWithAttachment:[NSTextAttachment new]
                                                                           attributes:@{@"test": @"yes"}];
    checks[@"attachment"] = @(attachment.length == 1 && [[attachment attribute:@"test" atIndex:0 effectiveRange:NULL] isEqual:@"yes"]);
    checks[@"rtfd"] = @([attachment prefersRTFDInRange:NSMakeRange(0, 1)] &&
        ![[[NSAttributedString alloc] initWithString:@"a"] prefersRTFDInRange:NSMakeRange(0, 1)]);
    __block BOOL ran = NO;
    [UIView animateWithSpringDuration:0 bounce:0 initialSpringVelocity:0 delay:0 options:0
                           animations:^{ ran = YES; } completion:nil];
    checks[@"spring"] = @(ran);
    UISpringTimingParameters *moving = [[UISpringTimingParameters alloc] initWithDuration:.5
        bounce:.3 initialVelocity:CGVectorMake(2, -1)];
    UISpringTimingParameters *rest = [[UISpringTimingParameters alloc] initWithDuration:.3 bounce:-.5];
    checks[@"timing"] = @(rest && moving && rest.initialVelocity.dx == 0 && moving.initialVelocity.dx == 2 &&
                           moving.initialVelocity.dy == -1);

    __block NSInteger hits = 0;
    UIControl *control = [UIControl new];
    [control addAction:[UIAction actionWithHandler:^(UIAction *a) { hits++; }]
       forControlEvents:UIControlEventPrimaryActionTriggered];
    [control performPrimaryAction];
    control.enabled = NO;
    [control performPrimaryAction];
    checks[@"action"] = @(hits == 1);

    ProbeImpact *impact = [ProbeImpact feedbackGeneratorWithStyle:UIImpactFeedbackStyleLight forView:scroll];
    [impact impactOccurredAtLocation:CGPointZero];
    [impact impactOccurredWithIntensity:.25 atLocation:CGPointMake(4, 6)];
    checks[@"haptics"] = @(impact.impacts == 1 && impact.intensity == .25 &&
        [[UISelectionFeedbackGenerator feedbackGeneratorForView:scroll] isKindOfClass:UISelectionFeedbackGenerator.class]);
    checks[@"lists"] = @([UIBackgroundConfiguration listCellConfiguration] &&
        [UIBackgroundConfiguration listHeaderConfiguration] && [UIBackgroundConfiguration listFooterConfiguration] &&
        [UIListContentConfiguration headerConfiguration] && [UIListContentConfiguration footerConfiguration] &&
        scroll.traitCollection.listEnvironment == UIListEnvironmentUnspecified);
    return checks;
}

@interface EncoreProbe : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@property(nonatomic, copy) NSString *reportText;
@end
@implementation EncoreProbe
- (void)shareReport {
    UIViewController *root = self.window.rootViewController;
    while (root.presentedViewController) root = root.presentedViewController;
    if (!root) return;
    UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[self.reportText ?: @"EncoreProbe15: no report"] applicationActivities:nil];
    if (share.popoverPresentationController) {
        share.popoverPresentationController.sourceView = root.view;
        share.popoverPresentationController.sourceRect = CGRectMake(root.view.bounds.size.width / 2, root.view.bounds.size.height / 2, 1, 1);
    }
    [root presentViewController:share animated:YES completion:nil];
}
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    NSDictionary *methods = providers();
    BOOL positive = PROBE_MINIMUM >= 16 && PROBE_MINIMUM <= 18;
    BOOL ok = [methods.allValues containsObject:@"EncoreUIKit16.dylib"] == positive &&
        ![provider(UIView.class, @"setNeedsLayout") isEqual:@"EncoreUIKit16.dylib"];
    NSDictionary *checks = @{};
    if (positive && ok) {
        ok = ![methods.allValues containsObject:@"missing"];
        if (ok) {
            checks = exerciseControls();
            for (NSNumber *passed in checks.allValues) ok &= passed.boolValue;
        }
    }
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSString *installationID = [defaults stringForKey:@"installationID"];
    if (!installationID.length) {
        installationID = NSUUID.UUID.UUIDString;
        [defaults setObject:installationID forKey:@"installationID"];
    }
    NSBundle *bundle = NSBundle.mainBundle;
    NSString *executableHash = sha256OfFile(bundle.executablePath);
    NSArray<NSString *> *images = encoreImages();
    NSDictionary *result = @{@"ok": @(ok), @"target": @(PROBE_MINIMUM), @"checks": checks, @"methods": methods,
                             @"pid": @(NSProcessInfo.processInfo.processIdentifier), @"os": UIDevice.currentDevice.systemVersion,
                             @"bundle": bundle.bundleIdentifier ?: @"", @"shortVersion": bundle.infoDictionary[@"CFBundleShortVersionString"] ?: @"",
                             @"build": bundle.infoDictionary[@"CFBundleVersion"] ?: @"", @"executableHash": executableHash,
                             @"installationID": installationID, @"encoreImages": images};
    NSURL *documents = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
    [result writeToURL:[documents URLByAppendingPathComponent:@"EncoreResult.plist"] atomically:YES];
    NSMutableString *report = [NSMutableString stringWithFormat:@"EncoreProbe%d\n%@\n\n", PROBE_MINIMUM, ok ? @"PASS" : @"FAIL"];
    [report appendFormat:@"iOS %@  pid %d\nbundle: %@ v%@ (%@)\ninstallation: %@\nexecutable: %@\nencore images: %lu\nmethods: %lu (Encore: %lu)\n",
        UIDevice.currentDevice.systemVersion, (int)NSProcessInfo.processInfo.processIdentifier, result[@"bundle"],
        result[@"shortVersion"], result[@"build"], installationID, executableHash, (unsigned long)images.count,
        (unsigned long)methods.count, (unsigned long)[methods.allValues filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF == 'EncoreUIKit16.dylib'"]].count];
    if (images.count) [report appendFormat:@"images: %@\n", [images componentsJoinedByString:@", "]];
    [report appendString:@"\nShare this report to send the results.\n"];
    self.reportText = report;
    // Exercise the same pre-scene app lifecycle on all deployment targets.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
#pragma clang diagnostic pop
    UIViewController *controller = [UIViewController new];
    UILabel *label = [[UILabel alloc] initWithFrame:self.window.bounds];
    label.textAlignment = NSTextAlignmentCenter;
    label.textColor = UIColor.whiteColor;
    label.backgroundColor = ok ? UIColor.systemGreenColor : UIColor.systemRedColor;
    if (PROBE_MINIMUM == 15) {
        label.numberOfLines = 0;
        label.font = [UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightRegular];
        label.text = [NSString stringWithFormat:@"UIKit 15  %@\n\n%@\n%@\nencore images: %lu\n\n(report shared automatically)",
            ok ? @"PASS" : @"FAIL", [executableHash substringToIndex:16], installationID, (unsigned long)images.count];
    } else {
        label.text = [NSString stringWithFormat:@"UIKit %d  %@", PROBE_MINIMUM, ok ? @"PASS" : @"FAIL"];
    }
    controller.view = label;
    self.window.rootViewController = controller;
    [self.window makeKeyAndVisible];
    if (PROBE_MINIMUM == 15) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self shareReport];
        });
    }
    return YES;
}
@end

int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(EncoreProbe.class)); }
}
