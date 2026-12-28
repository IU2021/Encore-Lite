// Loader probe for the iOS 15.6 compatibility library.
// Calls dlopen(RTLD_NOW) on the embedded EncoreApps16.dylib, verifies a few
// SwiftUI/UIKit shim symbols, runs one shim method, and shows/writes the result.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <dlfcn.h>

static NSArray<NSString *> *expectedSymbols(void) {
    return @[
        @"$s7SwiftUI15BadgeProminenceVMa",
        @"$s7SwiftUI14ScrollGeometryVMa",
        @"$s7SwiftUI4ViewPAAE10searchable4text11isPresented9placement6promptQrAA7BindingVySSG_AJySbGAA20SearchFieldPlacementVAA4TextVSgtFQOMQ",
        @"$s7SwiftUI4ViewPAAE12onTapGesture5count15coordinateSpace7performQrSi_qd__ySo7CGPointVctAA010CoordinateI8ProtocolRd__lFQOMQ",
        @"encore_symbol",
    ];
}

static NSDictionary *writeResult(NSDictionary *result) {
    NSURL *documents = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
    if (!documents) return result;
    NSDictionary *payload = @{
        @"ok": result[@"ok"] ?: @NO,
        @"state": result[@"state"] ?: @"unknown",
        @"path": result[@"path"] ?: @"",
        @"error": result[@"error"] ?: @"",
        @"symbols": result[@"symbols"] ?: @{},
        @"smoke": result[@"smoke"] ?: @{},
        @"os": UIDevice.currentDevice.systemVersion ?: @"",
        @"device": UIDevice.currentDevice.model ?: @"",
        @"pid": @(NSProcessInfo.processInfo.processIdentifier),
        @"timestamp": @([NSDate.date timeIntervalSince1970]),
    };
    NSData *plist = [NSPropertyListSerialization dataWithPropertyList:payload format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
    if (plist) [plist writeToURL:[documents URLByAppendingPathComponent:@"EncoreLoaderProbe.plist"] atomically:YES];
    if ([NSJSONSerialization isValidJSONObject:payload]) {
        NSData *json = [NSJSONSerialization dataWithJSONObject:payload options:NSJSONWritingPrettyPrinted error:nil];
        if (json) [json writeToURL:[documents URLByAppendingPathComponent:@"EncoreLoaderProbe.json"] atomically:YES];
    }
    return payload;
}

static NSDictionary *runProbe(void) {
    NSMutableDictionary *out = [NSMutableDictionary dictionaryWithDictionary:@{@"ok": @NO, @"state": @"starting", @"path": @"", @"error": @"", @"symbols": @{}, @"smoke": @{}}];

    NSBundle *bundle = NSBundle.mainBundle;
    NSString *embedded = [bundle.privateFrameworksPath stringByAppendingPathComponent:@"EncoreApps16.dylib"];
    NSArray<NSString *> *candidates = @[
        embedded,
        @"/usr/lib/EncoreApps16.dylib",
        @"/usr/local/lib/EncoreApps16.dylib",
    ];
    NSString *path = nil;
    for (NSString *candidate in candidates) {
        if ([[NSFileManager defaultManager] fileExistsAtPath:candidate]) { path = candidate; break; }
    }
    if (!path) {
        out[@"state"] = @"missing-library";
        out[@"error"] = [@"No EncoreApps16.dylib found in " stringByAppendingString:[candidates componentsJoinedByString:@", "]];
        return writeResult(out);
    }
    out[@"path"] = path;
    writeResult(out);
    out[@"state"] = @"loading";

    void *probe = dlopen(path.UTF8String, RTLD_NOW | RTLD_LOCAL);
    if (!probe) {
        const char *message = dlerror();
        out[@"state"] = @"dlopen-failed";
        out[@"error"] = message ? @(message) : @"dlopen returned NULL";
        return writeResult(out);
    }

    NSMutableDictionary *symbols = [NSMutableDictionary dictionary];
    BOOL allSymbols = YES;
    for (NSString *name in expectedSymbols()) {
        BOOL found = dlsym(probe, name.UTF8String) != NULL;
        symbols[name] = @(found);
        allSymbols = allSymbols && found;
    }
    out[@"symbols"] = symbols;

    NSMutableDictionary *smoke = [NSMutableDictionary dictionary];
    __block BOOL smokeOK = YES;
    void (^checkSelector)(NSString *, NSString *) = ^(NSString *className, NSString *selectorName) {
        Class cls = NSClassFromString(className);
        SEL sel = NSSelectorFromString(selectorName);
        BOOL responds = cls && sel && [cls respondsToSelector:sel];
        id value = responds ? ((id (*)(id, SEL))objc_msgSend)(cls, sel) : nil;
        smoke[[className stringByAppendingFormat:@".%@", selectorName]] = @(value != nil);
        if (!value) smokeOK = NO;
    };
    checkSelector(@"UIBackgroundConfiguration", @"listCellConfiguration");
    checkSelector(@"UIListContentConfiguration", @"headerConfiguration");

    typedef const void *(*EncoreSymbolFunction)(const char *, long *);
    EncoreSymbolFunction encoreSymbol = (EncoreSymbolFunction)dlsym(probe, "encore_symbol");
    if (encoreSymbol) {
        long length = -1;
        const void *value = encoreSymbol("probe", &length);
        BOOL passed = value == NULL && length == 0;
        smoke[@"encore_symbol()"] = @(passed);
        smokeOK = smokeOK && passed;
    } else {
        smoke[@"encore_symbol()"] = @NO;
        smokeOK = NO;
    }
    out[@"smoke"] = smoke;

    // Keep the loaded library for the lifetime of the app.
    out[@"ok"] = @(allSymbols && smokeOK);
    out[@"state"] = @"loaded";
    return writeResult(out);
}

@interface EncoreLoaderProbeDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@property(nonatomic, copy) NSString *resultText;
@end

@implementation EncoreLoaderProbeDelegate
- (void)shareResult {
    UIViewController *root = self.window.rootViewController;
    while (root.presentedViewController) root = root.presentedViewController;
    if (!root) return;
    UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[self.resultText ?: @"EncoreLoaderProbe: no result"] applicationActivities:nil];
    if (share.popoverPresentationController) {
        share.popoverPresentationController.sourceView = root.view;
        share.popoverPresentationController.sourceRect = CGRectMake(root.view.bounds.size.width / 2, root.view.bounds.size.height / 2, 1, 1);
    }
    [root presentViewController:share animated:YES completion:nil];
}
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    NSDictionary *result = nil;
    @try {
        result = runProbe();
    } @catch (NSException *exception) {
        result = writeResult(@{@"ok": @NO, @"state": @"exception", @"error": exception.description ?: @"exception",
                                @"path": @"", @"symbols": @{}, @"smoke": @{}});
    }
    BOOL ok = [result[@"ok"] isEqual:@YES];
    NSMutableString *text = [NSMutableString stringWithFormat:@"Encore Loader Probe\n%@\n\n", ok ? @"PASS" : @"FAIL"];
    [text appendFormat:@"state: %@\npath: %@\n", result[@"state"], result[@"path"]];
    if ([result[@"error"] length]) [text appendFormat:@"error: %@\n", result[@"error"]];
    [text appendFormat:@"iOS: %@  device: %@  pid: %@\n", result[@"os"], result[@"device"], result[@"pid"]];
    [text appendString:@"\nSymbols:\n"];
    for (NSString *key in [result[@"symbols"] allKeys]) {
        [text appendFormat:@"  %@  %@\n", [result[@"symbols"][key] boolValue] ? @"OK" : @"MISSING", key];
    }
    [text appendString:@"\nSmoke:\n"];
    for (NSString *key in [result[@"smoke"] allKeys]) {
        [text appendFormat:@"  %@  %@\n", [result[@"smoke"][key] boolValue] ? @"OK" : @"FAIL", key];
    }
    [text appendString:@"\nUse the share sheet to send this report.\n"];

    self.resultText = [text copy];
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    UIViewController *controller = [UIViewController new];
    controller.view.backgroundColor = UIColor.blackColor;
    UITextView *view = [[UITextView alloc] initWithFrame:controller.view.bounds];
    view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    view.backgroundColor = UIColor.blackColor;
    view.textColor = ok ? UIColor.systemGreenColor : UIColor.systemRedColor;
    view.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    view.editable = NO;
    view.selectable = YES;
    view.textContainerInset = UIEdgeInsetsMake(48, 12, 24, 12);
    view.text = text;
    [controller.view addSubview:view];
    self.window.rootViewController = controller;
    [self.window makeKeyAndVisible];
    // Present the system share sheet automatically once the window is on screen.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self shareResult];
    });
    return YES;
}
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(EncoreLoaderProbeDelegate.class));
    }
}
