#import "BMMainWindowController.h"
#import "BMTheme.h"

@interface BMWindow : NSWindow
@end
@implementation BMWindow
- (NSRect)constrainFrameRect:(NSRect)frameRect toScreen:(NSScreen *)screen {
    return frameRect;
}
@end

@interface BMMainWindowController ()
- (void)centerOnPrimaryScreen;
@end

@implementation BMMainWindowController

- (void)centerOnPrimaryScreen {
    // NSScreen.screens[0] is the primary display (the one with the menu bar).
    NSScreen *primary = NSScreen.screens.firstObject ?: NSScreen.mainScreen;
    if (!primary) return;
    NSRect visible = primary.visibleFrame;
    NSRect screenFrame = primary.frame;
    NSRect f = self.window.frame;
    f.origin.x = round(screenFrame.origin.x + (screenFrame.size.width - f.size.width) / 2.0);
    if (f.size.height <= visible.size.height) {
        f.origin.y = round(visible.origin.y + (visible.size.height - f.size.height) / 2.0);
    } else {
        // Taller than the visible area (e.g. 900 pt on a laptop display):
        // pin the top just below the menu bar and let the bottom reach the Dock.
        f.origin.y = NSMaxY(visible) - f.size.height;
    }
    [self.window setFrame:f display:NO];
}

- (instancetype)initWithScreenshotMode:(BOOL)screenshotMode {
    NSRect frame = NSMakeRect(0, 0, 1440, 900);
    NSWindowStyleMask mask = screenshotMode
        ? NSWindowStyleMaskBorderless
        : (NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView);
    NSWindow *window = [[BMWindow alloc] initWithContentRect:frame styleMask:mask backing:NSBackingStoreBuffered defer:NO];
    window.title = @"Bonding Machine";
    window.titleVisibility = NSWindowTitleHidden;
    window.titlebarAppearsTransparent = YES;
    window.backgroundColor = [BMTheme ink];
    window.opaque = YES;
    window.hasShadow = YES;
    window.contentMinSize = NSMakeSize(1180, 760);
    window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    window.collectionBehavior = NSWindowCollectionBehaviorFullScreenPrimary;
    self = [super initWithWindow:window];
    if (self) {
        _rootViewController = [[BMRootViewController alloc] initWithScreenshotMode:screenshotMode];
        _rootViewController.hostWindow = window;
        window.contentViewController = _rootViewController;
        if (!screenshotMode) {
            [window setContentSize:NSMakeSize(1440, 900)];
            BOOL resetFrame = [NSProcessInfo.processInfo.arguments containsObject:@"--reset-window-frame"];
            if (resetFrame) {
                // UI tests and scripted runs: ignore any autosaved frame and
                // open on the primary display so every control is reachable.
                [self centerOnPrimaryScreen];
            } else {
                window.frameAutosaveName = @"BondingMachineMainWindow";
                BOOL restored = [window setFrameUsingName:@"BondingMachineMainWindow"];
                BOOL onScreen = NO;
                for (NSScreen *screen in NSScreen.screens) {
                    if (NSIntersectsRect(NSInsetRect(window.frame, 60, 60), screen.visibleFrame)) { onScreen = YES; break; }
                }
                if (!restored || !onScreen) [self centerOnPrimaryScreen];
            }
        } else {
            [window setFrame:NSMakeRect(40, 40, 1440, 900) display:NO];
        }
    }
    return self;
}

@end
