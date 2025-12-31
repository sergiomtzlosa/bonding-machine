#import <Cocoa/Cocoa.h>
#import "BMModel.h"
#import "BMSimulationEngine.h"
#import "BMStore.h"
#import "BMRootViewController.h"
#import "BMMicroscopeView.h"

@class BMTopBarView, BMStatusStripView, BMSidebarView, BMConsoleView;
@class BMToastView, BMRunLogView, BMMachineViewController, BMInspectionViewController;
@class BMCryostatViewController, BMRecipesViewController, BMFlippedView, BMCardClipView;

NS_ASSUME_NONNULL_BEGIN

#pragma mark - Synthetic events

/// NSEvent subclass used to drive controls directly in unit tests.
/// NSEvent cannot be instantiated through its public initialisers for arbitrary
/// event types, so every property read by the UI is overridden here.
@interface BMFakeEvent : NSEvent
@property (nonatomic, assign) NSEventType fakeType;
@property (nonatomic, assign) NSPoint fakeLocationInWindow;
@property (nonatomic, assign) NSInteger fakeClickCount;
@property (nonatomic, assign) NSEventModifierFlags fakeModifierFlags;
@property (nonatomic, assign) CGFloat fakeScrollingDeltaY;
@property (nonatomic, assign) BOOL fakeHasPreciseScrollingDeltas;
@property (nonatomic, assign) CGFloat fakeMagnification;
@property (nonatomic, copy) NSString *fakeCharactersIgnoringModifiers;
@property (nonatomic, copy) NSString *fakeCharacters;
@property (nonatomic, assign) unsigned short fakeKeyCode;
@property (nonatomic, assign) BOOL fakeIsARepeat;
@property (nonatomic, assign) CGFloat fakeDeltaY;
@property (nonatomic, weak, nullable) NSWindow *fakeWindow;
@end

BMFakeEvent *BMFakeMouse(NSEventType type, NSPoint windowPoint, NSInteger clickCount, NSEventModifierFlags flags);
BMFakeEvent *BMFakeMouseInView(NSView *view, NSPoint pointInView, NSEventType type, NSInteger clickCount, NSEventModifierFlags flags);
BMFakeEvent *BMFakeKey(NSString *chars, unsigned short keyCode, NSEventModifierFlags flags, BOOL isRepeat);
BMFakeEvent *BMFakeScroll(CGFloat dy, BOOL precise, NSEventModifierFlags flags);
BMFakeEvent *BMFakeMagnify(CGFloat magnification);

#pragma mark - Offscreen windows and rendering

/// Attaches a view to an offscreen window (sized to the view's bounds unless a
/// size is given) so AppKit drawing and first-responder logic behave normally.
/// The window is retained for as long as the view lives.
NSWindow *BMTestHostView(NSView *view);
NSWindow *BMTestHostViewSized(NSView *view, NSSize size);

NSBitmapImageRep *BMTestRenderView(NSView *view);
NSBitmapImageRep *BMTestRenderViewSize(NSView *view, NSSize size);
NSBitmapImageRep *BMTestRenderWindowContent(NSWindow *window, NSSize size);
NSString *BMTestBitmapDigest(NSBitmapImageRep *rep);
NSInteger BMTestBitmapColorCount(NSBitmapImageRep *rep);
BOOL BMTestBitmapHasVariation(NSBitmapImageRep *rep);
BOOL BMTestViewHasVisibleVariation(NSView *view);

#pragma mark - Engine helpers

void BMTestAdvance(BMSimulationEngine *engine, NSTimeInterval seconds);
BMSimulationEngine *BMTestEngineReady(NSString *identifier);
BMSimulationEngine *BMTestEngineReadyWithRecipe(NSString *identifier, BMRecipe * _Nullable recipe);
BOOL BMTestRunBond(BMSimulationEngine *engine);
BOOL BMTestCloseCurrentNet(BMSimulationEngine *engine);
BMSimulationEngine *BMTestEngineWithClosedNets(NSString *identifier, BMRecipe * _Nullable recipe, NSInteger netsToClose);

@interface BMTestEngineObserver : NSObject <BMSimulationEngineDelegate>
@property (nonatomic, assign) NSInteger updateCount;
@property (nonatomic, assign) NSInteger logCount;
@property (nonatomic, strong) NSMutableArray<BMLogEntry *> *appended;
@property (nonatomic, copy, nullable) void (^onUpdate)(BMSimulationEngine *engine);
@end

#pragma mark - Persistent state snapshot

@interface BMTestStateSnapshot : NSObject
@property (nonatomic, strong, nullable) NSData *recipesData;
@property (nonatomic, assign) BOOL recipesExisted;
@property (nonatomic, assign) BOOL guidedHints;
@property (nonatomic, assign) BOOL reducedMotion;
@property (nonatomic, assign) BOOL soundEnabled;
@property (nonatomic, assign) BOOL imperialUnits;
@end

BMTestStateSnapshot *BMTestSnapshotState(void);
void BMTestRestoreState(BMTestStateSnapshot *snap);
NSString *BMTestRecipesPath(void);

#pragma mark - Root view controller access

@interface BMRootViewController (BMTestPrivate)
@property (nonatomic, strong) BMTopBarView *topBar;
@property (nonatomic, strong) BMStatusStripView *statusStrip;
@property (nonatomic, strong) BMSidebarView *sidebar;
@property (nonatomic, strong) BMConsoleView *console;
@property (nonatomic, strong) BMMicroscopeView *microscope;
@property (nonatomic, strong) BMMicroscopeView *focusMicroscope;
@property (nonatomic, strong) BMToastView *toast;
@property (nonatomic, strong) BMRunLogView *runLog;
@property (nonatomic, strong) BMMachineViewController *machineVC;
@property (nonatomic, strong) BMInspectionViewController *inspectionVC;
@property (nonatomic, strong) BMCryostatViewController *cryostatVC;
@property (nonatomic, strong) BMRecipesViewController *recipesVC;
@property (nonatomic, assign) BOOL spaceHolding;
@property (nonatomic, assign) CGFloat toastWidth;
@property (nonatomic, strong, nullable) NSString *lastChromeSignature;
@property (nonatomic, strong) NSView *centerContainer;
@property (nonatomic, strong) NSScrollView *sidebarScroll;
@property (nonatomic, strong) NSScrollView *consoleScroll;
@property (nonatomic, strong) NSScrollView *workspaceScroll;
@property (nonatomic, strong) BMFlippedView *workspaceContainer;
@property (nonatomic, strong) BMCardClipView *microscopeCard;
@property (nonatomic, strong) BMFlippedView *focusContainer;
@property (nonatomic, strong) NSView *filmstrip;
@property (nonatomic, strong, nullable) NSTimer *timer;
- (BOOL)freeformInputActive;
- (void)setFreeformTool:(BMFreeformTool)tool;
- (void)resetFreeformTools;
- (void)removeSelectedFreeformContact;
- (NSEvent *)handleKeyDown:(NSEvent *)event;
- (NSString *)chromeSignature;
- (NSString *)csvField:(nullable NSString *)field;
- (void)tick:(nullable NSTimer *)timer;
- (void)relayout;
- (void)layoutContent;
- (void)applyVisibility;
- (void)loadSampleFromSidebar:(BMSample *)sample;
- (NSViewController *)workspaceForTab:(NSInteger)tab;
- (void)confirmTitle:(NSString *)title message:(NSString *)message actionTitle:(NSString *)actionTitle block:(void (^)(void))block;
- (void)showInfoTitle:(NSString *)title text:(NSString *)text;
- (IBAction)newSession:(nullable id)sender;
- (IBAction)loadDemoLot:(nullable id)sender;
- (IBAction)showMachine:(nullable id)sender;
- (IBAction)showBonder:(nullable id)sender;
- (IBAction)showInspection:(nullable id)sender;
- (IBAction)showCryostat:(nullable id)sender;
- (IBAction)showRecipes:(nullable id)sender;
- (IBAction)toggleFocusMode:(nullable id)sender;
- (IBAction)toggleLog:(nullable id)sender;
- (IBAction)powerKey:(nullable id)sender;
- (IBAction)toggleVacuum:(nullable id)sender;
- (IBAction)toggleHeater:(nullable id)sender;
- (IBAction)ultrasonicTest:(nullable id)sender;
- (IBAction)abortBond:(nullable id)sender;
- (IBAction)emergencyStop:(nullable id)sender;
- (IBAction)resetEstop:(nullable id)sender;
- (IBAction)clearFault:(nullable id)sender;
- (IBAction)showHelp:(nullable id)sender;
- (IBAction)exportBondLog:(nullable id)sender;
- (void)showShortcuts:(nullable id)sender;
- (void)showSimulationGuide:(nullable id)sender;
@end

/// Creates a root view controller and immediately invalidates its 1/60 s timer
/// so tests stay deterministic and no run-loop retains accumulate.
BMRootViewController *BMTestMakeRoot(BOOL screenshotMode);

NS_ASSUME_NONNULL_END
