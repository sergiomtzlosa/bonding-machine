#import "BMAppDelegate.h"
#import "BMMainWindowController.h"
#import "BMMenuBuilder.h"
#import "BMRootViewController.h"
#import "BMScreenshotExporter.h"
#import "BMStore.h"

@interface BMAppDelegate ()
@property (nonatomic, strong) BMMainWindowController *windowController;
@end

@implementation BMAppDelegate

- (void)applicationWillFinishLaunching:(NSNotification *)notification {
    NSApp.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    NSApp.mainMenu = [BMMenuBuilder mainMenu];
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
    if ([args containsObject:@"--reset-store"]) [BMStore resetPersistedData];
    NSString *exportDir = nil;
    NSUInteger idx = [args indexOfObject:@"--export-screenshots"];
    if (idx != NSNotFound && idx + 1 < args.count) exportDir = args[idx + 1];

    BOOL screenshotMode = exportDir.length > 0;
    self.windowController = [[BMMainWindowController alloc] initWithScreenshotMode:screenshotMode];
    [self.windowController showWindow:nil];

    if (screenshotMode) {
        NSString *dir = [exportDir stringByExpandingTildeInPath];
        if (![dir isAbsolutePath]) {
            dir = [[[NSFileManager defaultManager] currentDirectoryPath] stringByAppendingPathComponent:dir];
        }
        BMRootViewController *root = self.windowController.rootViewController;
        root.hostWindow = self.windowController.window;
        BMScreenshotExporter *exporter = [[BMScreenshotExporter alloc] initWithRoot:root window:self.windowController.window];
        dispatch_async(dispatch_get_main_queue(), ^{
            [exporter runWithDirectory:dir completion:^(BOOL ok, NSArray<NSString *> *paths) {
                for (NSString *p in paths) {
                    printf("%s\n", p.UTF8String);
                }
                fflush(stdout);
                exit(ok ? 0 : 1);
            }];
        });
    } else {
        BMRootViewController *root = self.windowController.rootViewController;
        root.hostWindow = self.windowController.window;
        [root loadDemoLot];
        [self.windowController.window makeKeyAndOrderFront:nil];
    }
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender {
    return YES;
}

- (BOOL)applicationSupportsSecureRestorableState:(NSApplication *)app {
    return YES;
}

@end
