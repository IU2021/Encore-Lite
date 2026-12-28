// App lifecycle stays in Objective-C so the typed Swift fixture does not
// depend on Swift's UIApplicationMain overlay.
#import <UIKit/UIKit.h>

@interface EncoreFixtureDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation EncoreFixtureDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [NSClassFromString(@"EncoreCompatFixtureController") new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(EncoreFixtureDelegate.class));
    }
}
