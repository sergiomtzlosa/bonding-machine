#import <XCTest/XCTest.h>
#import "BMTestSupport.h"
#import "BMTheme.h"
#import "BMControls.h"
#import "BMUIKit.h"
#import "BMToastView.h"
#import "BMTopBarView.h"
#import "BMStatusStripView.h"
#import "BMSidebarView.h"
#import "BMConsoleView.h"
#import "BMRunLogView.h"
#import "BMMachineViewController.h"
#import "BMInspectionViewController.h"
#import "BMCryostatViewController.h"
#import "BMRecipesViewController.h"
#import "BMHelpWindowController.h"
#import "BMMainWindowController.h"
#import "BMMenuBuilder.h"
#import "BMAppDelegate.h"
#import "BMScreenshotExporter.h"
#import "BMStore.h"
#import "BMAboutPanelController.h"

#pragma mark - Test-side private declarations

@interface BMRootViewController (BMAppTestPrivate)
- (BOOL)validateMenuItem:(NSMenuItem *)menuItem;
@end

@interface BMInspectionViewController (BMAppTestPrivate)
@property (nonatomic, assign) NSInteger selectedBondIndex;
@end

@interface BMMachineViewController (BMAppTestPrivate)
@property (nonatomic, assign) BOOL active;
@end

@interface BMStore (BMAppTestPrivate)
- (void)loadUserRecipes;
@end

static void BMAppAssertRect(NSRect actual, NSRect expected, NSString *message) {
    XCTAssertEqualWithAccuracy(actual.origin.x, expected.origin.x, 1e-6, @"%@ (x)", message);
    XCTAssertEqualWithAccuracy(actual.origin.y, expected.origin.y, 1e-6, @"%@ (y)", message);
    XCTAssertEqualWithAccuracy(actual.size.width, expected.size.width, 1e-6, @"%@ (w)", message);
    XCTAssertEqualWithAccuracy(actual.size.height, expected.size.height, 1e-6, @"%@ (h)", message);
}

static NSString *BMAppDigest(NSView *view) {
    return BMTestBitmapDigest(BMTestRenderView(view));
}

static NSMenuItem *BMAppMenuItem(NSString *title, SEL action, NSString *key, NSEventModifierFlags mods) {
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:action keyEquivalent:key ?: @""];
    if (key.length) item.keyEquivalentModifierMask = mods;
    return item;
}

static void BMAppPump(NSTimeInterval seconds) {
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while ([until timeIntervalSinceNow] > 0) {
        [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
    }
}

static void BMAppWaitReady(BMSimulationEngine *engine) {
    NSInteger guard = 0;
    while (engine.state != BMMachineStateReady && guard++ < 1200) [engine advanceBy:0.05];
}

static NSArray<NSString *> *BMAppCustomMenuSelectors(void) {
    return @[@"newSession:", @"loadDemoLot:", @"exportBondLog:", @"showMachine:", @"showBonder:",
             @"showInspection:", @"showCryostat:", @"showRecipes:", @"toggleFocusMode:", @"toggleLog:",
             @"powerKey:", @"toggleVacuum:", @"toggleHeater:", @"ultrasonicTest:", @"abortBond:",
             @"emergencyStop:", @"resetEstop:", @"clearFault:", @"showHelp:", @"showShortcuts:",
             @"showSimulationGuide:", @"showAbout:", @"showPreferences:"];
}

#pragma mark - Tests

@interface BMAppTests : XCTestCase
@end

@implementation BMAppTests

- (void)setUp {
    [super setUp];
    (void)[NSApplication sharedApplication];
}

#pragma mark Root shell

- (void)testRootInitialStateAndTabSwitching {
    BMRootViewController *root = BMTestMakeRoot(NO);
    XCTAssertEqual(root.selectedTab, 1);
    XCTAssertFalse(root.focusMode);
    XCTAssertTrue(root.logVisible);
    XCTAssertFalse(root.screenshotMode);
    XCTAssertNil(root.engine.session);
    XCTAssertNil(root.machineVC);
    XCTAssertNil(root.inspectionVC);
    XCTAssertNil(root.cryostatVC);
    XCTAssertNil(root.recipesVC);
    XCTAssertNil([root workspaceForTab:1]);
    XCTAssertNil([root workspaceForTab:9]);
    XCTAssertNil([root workspaceForTab:-1]);

    BMAppAssertRect(root.view.frame, NSMakeRect(0, 0, 1440, 900), @"root view");
    BMAppAssertRect(root.topBar.frame, NSMakeRect(0, 0, 1440, 56), @"top bar");
    BMAppAssertRect(root.statusStrip.frame, NSMakeRect(0, 872, 1440, 28), @"status strip");
    BMAppAssertRect(root.sidebarScroll.frame, NSMakeRect(0, 56, 248, 816), @"sidebar scroll");
    BMAppAssertRect(root.consoleScroll.frame, NSMakeRect(1068, 56, 372, 816), @"console scroll");
    BMAppAssertRect(root.centerContainer.frame, NSMakeRect(248, 56, 820, 816), @"center container");
    BMAppAssertRect(root.runLog.frame, NSMakeRect(12, 628, 796, 176), @"run log");
    BMAppAssertRect(root.microscopeCard.frame, NSMakeRect(12, 12, 796, 608), @"microscope card");
    BMAppAssertRect(root.focusContainer.frame, NSMakeRect(0, 56, 1440, 844), @"focus container");
    BMAppAssertRect(root.filmstrip.frame, NSMakeRect(434, 776, 572, 56), @"filmstrip (12 nets)");
    XCTAssertTrue(root.focusContainer.hidden);
    XCTAssertFalse(root.centerContainer.hidden);
    XCTAssertTrue(root.workspaceScroll.hidden);

    [root setSelectedTab:0 animated:NO];
    XCTAssertEqual(root.selectedTab, 0);
    XCTAssertNotNil(root.machineVC);
    XCTAssertTrue([root workspaceForTab:0] == root.machineVC);
    XCTAssertTrue(root.centerContainer.hidden);
    XCTAssertFalse(root.workspaceScroll.hidden);
    XCTAssertTrue(root.machineVC.active);
    XCTAssertNil(root.inspectionVC);

    [root setSelectedTab:2 animated:NO];
    XCTAssertEqual(root.selectedTab, 2);
    XCTAssertNotNil(root.inspectionVC);
    XCTAssertTrue([root workspaceForTab:2] == root.inspectionVC);
    XCTAssertFalse(root.machineVC.active);
    XCTAssertTrue(root.centerContainer.hidden);
    XCTAssertFalse(root.workspaceScroll.hidden);

    [root setSelectedTab:3 animated:NO];
    XCTAssertNotNil(root.cryostatVC);
    XCTAssertTrue([root workspaceForTab:3] == root.cryostatVC);

    [root setSelectedTab:4 animated:NO];
    XCTAssertNotNil(root.recipesVC);
    XCTAssertTrue([root workspaceForTab:4] == root.recipesVC);

    [root setSelectedTab:9 animated:NO];
    XCTAssertEqual(root.selectedTab, 4, @"Out-of-range tabs are ignored");
    [root setSelectedTab:-1 animated:NO];
    XCTAssertEqual(root.selectedTab, 4);

    // Switching tabs while in focus mode leaves focus mode.
    [root setSelectedTab:1 animated:NO];
    [root toggleFocusMode];
    XCTAssertTrue(root.focusMode);
    XCTAssertTrue(root.engine.focusMode);
    [root setSelectedTab:2 animated:NO];
    XCTAssertFalse(root.focusMode);
    XCTAssertFalse(root.engine.focusMode);
    XCTAssertEqual(root.selectedTab, 2);

    // Switching tabs with a host window restores root first-responder status.
    NSWindow *window = BMTestHostViewSized(root.view, NSMakeSize(1440, 900));
    root.hostWindow = window;
    [window makeFirstResponder:root.console];
    [root setSelectedTab:3 animated:NO];
    XCTAssertTrue(window.firstResponder == root.view);
}

- (void)testFocusModeLogToggleFilmstripAndRender {
    BMRootViewController *root = BMTestMakeRoot(NO);
    [root loadDemoLot];
    XCTAssertEqualObjects(root.toast.message, @"", @"No toast without a visible window");
    XCTAssertEqualObjects(root.engine.session.sample.identifier, @"SQ-01");
    XCTAssertTrue(root.engine.session.demo);
    XCTAssertEqual(root.selectedTab, 1);
    XCTAssertTrue(root.engine.session.demo);

    NSString *normalDigest = BMAppDigest(root.view);
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(root.view)));

    [root toggleFocusMode];
    XCTAssertTrue(root.focusMode);
    XCTAssertTrue(root.engine.focusMode);
    XCTAssertFalse(root.focusContainer.hidden);
    XCTAssertTrue(root.centerContainer.hidden);
    XCTAssertTrue(root.workspaceScroll.hidden);
    XCTAssertTrue(root.sidebarScroll.hidden);
    XCTAssertTrue(root.consoleScroll.hidden);
    XCTAssertTrue(root.statusStrip.hidden);
    XCTAssertEqualWithAccuracy(root.focusMicroscope.zoom, 90.0, 1e-9);
    BMAppAssertRect(root.focusMicroscope.frame, root.focusContainer.bounds, @"focus microscope");

    // Filmstrip selection works in focus mode.
    root.engine.selectedNetIndex = 0;
    [root.filmstrip mouseDown:BMFakeMouseInView(root.filmstrip, NSMakePoint(10 + 2 * 46 + 21, 34), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(root.engine.selectedNetIndex, 2);
    [root.filmstrip mouseDown:BMFakeMouseInView(root.filmstrip, NSMakePoint(2, 2), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(root.engine.selectedNetIndex, 2, @"Clicks outside net tiles are ignored");
    [root.filmstrip mouseDown:BMFakeMouseInView(root.filmstrip, NSMakePoint(10 + 11 * 46 + 21, 34), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(root.engine.selectedNetIndex, 11);

    NSString *focusDigest = BMAppDigest(root.view);
    XCTAssertNotEqualObjects(normalDigest, focusDigest, @"Focus mode changes the rendered root view");

    // Run log toggle is a no-op in focus mode.
    [root toggleLog:nil];
    XCTAssertTrue(root.logVisible);
    [root toggleFocusMode];
    XCTAssertFalse(root.focusMode);

    // Run log hides and the microscope expands to use its space.
    [root toggleLog:nil];
    XCTAssertFalse(root.logVisible);
    XCTAssertTrue(root.runLog.hidden);
    BMAppAssertRect(root.microscopeCard.frame, NSMakeRect(12, 12, 796, 792), @"microscope without log");
    [root toggleLog:nil];
    XCTAssertTrue(root.logVisible);
    XCTAssertFalse(root.runLog.hidden);
    BMAppAssertRect(root.microscopeCard.frame, NSMakeRect(12, 12, 796, 608), @"microscope with log");

    // Entering focus from another tab switches to the Bonder tab first.
    [root setSelectedTab:2 animated:NO];
    [root toggleFocusMode];
    XCTAssertEqual(root.selectedTab, 1);
    XCTAssertTrue(root.focusMode);
    [root showBonder:nil];
    XCTAssertFalse(root.focusMode);
    XCTAssertEqual(root.selectedTab, 1);
    XCTAssertFalse(root.focusContainer.hidden == NO);

    // loadDemoLot shows its toast only with a visible host window outside screenshot mode.
    [root loadDemoLot];
    XCTAssertEqualObjects(root.toast.message, @"");
    NSWindow *window = BMTestHostViewSized(root.view, NSMakeSize(1440, 900));
    root.hostWindow = window;
    [window orderFront:nil];
    BMAppPump(0.05);
    [root loadDemoLot];
    XCTAssertEqualObjects(root.toast.message, @"Demo lot loaded · SQ-01 · 9 of 12 nets closed");
    [window orderOut:nil];
    root.hostWindow = nil;
}

- (void)testKeyHandling {
    BMRootViewController *root = BMTestMakeRoot(NO);
    NSWindow *window = BMTestHostViewSized(root.view, NSMakeSize(1440, 900));
    root.hostWindow = window;
    [window makeFirstResponder:root.view];

    // Text inputs keep their keystrokes.
    NSTextView *text = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 100, 40)];
    [root.view addSubview:text];
    [window makeFirstResponder:text];
    BMFakeEvent *space = BMFakeKey(@" ", 49, 0, NO);
    XCTAssertTrue([root handleKeyDown:space] == space);
    [text removeFromSuperview];
    [window makeFirstResponder:root.view];

    // Command / Option / Control modified keys pass through.
    NSEventModifierFlags mods[] = {NSEventModifierFlagCommand, NSEventModifierFlagOption, NSEventModifierFlagControl};
    for (NSUInteger i = 0; i < 3; i++) {
        BMFakeEvent *e = BMFakeKey(@" ", 49, mods[i], NO);
        XCTAssertTrue([root handleKeyDown:e] == e);
    }

    // Space on the Machine tab is consumed without starting a bond.
    [root setSelectedTab:0 animated:NO];
    XCTAssertTrue([root handleKeyDown:BMFakeKey(@" ", 49, 0, NO)] == nil);
    XCTAssertFalse(root.engine.bonding);
    XCTAssertFalse(root.spaceHolding);

    // Space on Bonder with power off reports the interlock as a toast.
    [root setSelectedTab:1 animated:NO];
    XCTAssertTrue([root handleKeyDown:BMFakeKey(@" ", 49, 0, NO)] == nil);
    XCTAssertFalse(root.engine.bonding);
    XCTAssertEqualObjects(root.toast.message, [root.engine interlockReason]);
    XCTAssertEqualObjects(root.toast.message, @"Power is off");

    // Prepare a ready machine and start a hold-to-bond with Space.
    [root startNewSession];
    [root powerKey:nil];
    BMTestAdvance(root.engine, 1.3);
    [root toggleVacuum:nil];
    BMTestAdvance(root.engine, 5.0);
    [root loadSampleFromSidebar:[BMSampleLibrary sampleWithIdentifier:@"SQ-01"]];
    BMAppWaitReady(root.engine);
    XCTAssertEqual(root.engine.state, BMMachineStateReady);

    XCTAssertTrue([root handleKeyDown:BMFakeKey(@" ", 49, 0, NO)] == nil);
    XCTAssertTrue(root.spaceHolding);
    XCTAssertTrue(root.engine.bonding);
    XCTAssertEqual(root.engine.state, BMMachineStateFirstBond);

    // Key repeat and a second press while held are ignored.
    XCTAssertTrue([root handleKeyDown:BMFakeKey(@" ", 49, 0, YES)] == nil);
    XCTAssertTrue([root handleKeyDown:BMFakeKey(@" ", 49, 0, NO)] == nil);
    XCTAssertTrue(root.engine.bonding);
    XCTAssertTrue(root.spaceHolding);

    // Esc aborts the active bond.
    XCTAssertTrue([root handleKeyDown:BMFakeKey(@"\e", 53, 0, NO)] == nil);
    XCTAssertFalse(root.engine.bonding);
    XCTAssertEqual(root.engine.state, BMMachineStateReady);
    [root setValue:@NO forKey:@"spaceHolding"];

    // Esc passes through on a workspace tab when not bonding or focused.
    [root setSelectedTab:2 animated:NO];
    BMFakeEvent *esc = BMFakeKey(@"\e", 53, 0, NO);
    XCTAssertTrue([root handleKeyDown:esc] == esc);

    // F toggles focus only on Bonder or while focused.
    [root setSelectedTab:0 animated:NO];
    BMFakeEvent *fKey = BMFakeKey(@"f", 3, 0, NO);
    XCTAssertTrue([root handleKeyDown:fKey] == fKey);
    XCTAssertFalse(root.focusMode);
    [root setSelectedTab:1 animated:NO];
    XCTAssertTrue([root handleKeyDown:BMFakeKey(@"f", 3, 0, NO)] == nil);
    XCTAssertTrue(root.focusMode);
    XCTAssertTrue([root handleKeyDown:BMFakeKey(@"f", 3, 0, NO)] == nil);
    XCTAssertFalse(root.focusMode);

    // A focused knob receives Space itself.
    BMKnob *knob = [[BMKnob alloc] initWithFrame:NSMakeRect(20, 20, 60, 60)];
    [root.view addSubview:knob];
    XCTAssertTrue([window makeFirstResponder:knob]);
    BMFakeEvent *knobSpace = BMFakeKey(@" ", 49, 0, NO);
    XCTAssertTrue([root handleKeyDown:knobSpace] == knobSpace);
    XCTAssertFalse(root.engine.bonding);
    [knob removeFromSuperview];
    [window makeFirstResponder:root.view];

    // Tick is safe in screenshot mode and with every workspace active.
    BMRootViewController *shot = BMTestMakeRoot(YES);
    BMTestHostViewSized(shot.view, NSMakeSize(1440, 900));
    [shot tick:nil];
    XCTAssertNil(shot.engine.session);
    [shot loadDemoLot];
    [shot setSelectedTab:0 animated:NO];
    [shot tick:nil];
    [shot setSelectedTab:3 animated:NO];
    [shot tick:nil];
    XCTAssertEqualObjects(shot.topBar.clockText, @"14:32:08");
    XCTAssertEqual(shot.engine.session.bonds.count, 18u);
}

- (void)testSidebarGuardsAndFlows {
    BMRootViewController *root = BMTestMakeRoot(YES);
    BMSimulationEngine *e = root.engine;
    BMSample *sq = [BMSampleLibrary sampleWithIdentifier:@"SQ-01"];
    BMSample *mk = [BMSampleLibrary sampleWithIdentifier:@"MK-02"];
    XCTAssertNotNil(sq);
    XCTAssertNotNil(mk);
    [root startNewSession];

    root.sidebar.onRequestSample(sq);
    XCTAssertEqualObjects(root.toast.message, @"Power is off — press POWER or ⌘P first");

    [root powerKey:nil];
    XCTAssertTrue(e.powerOn);
    e.estop = YES;
    root.sidebar.onRequestSample(sq);
    XCTAssertEqualObjects(root.toast.message, @"Emergency stop engaged");
    e.estop = NO;

    root.sidebar.onRequestSample(sq);
    XCTAssertEqualObjects(root.toast.message, @"Self-test in progress");
    XCTAssertFalse(e.sampleLoaded);

    BMTestAdvance(e, 1.3);
    XCTAssertEqual(e.state, BMMachineStateIdle);
    XCTAssertFalse(e.vacuumOn);

    // Loading switches vacuum and heater on automatically — no manual vacuum step.
    root.sidebar.onRequestSample(sq);
    XCTAssertEqualObjects(root.toast.message, @"SQ-01 loaded · heating to 120 °C");
    XCTAssertTrue(e.sampleLoaded);
    XCTAssertTrue(e.vacuumOn);
    XCTAssertTrue(e.heaterOn);
    XCTAssertEqual(e.state, BMMachineStateHeating);
    XCTAssertEqualObjects(e.session.sample.identifier, @"SQ-01");

    root.sidebar.onRequestSample(sq);
    XCTAssertEqualObjects(root.toast.message, @"SQ-01 is already on the stage");

    // Replacing a loaded die auto-confirms in screenshot mode.
    root.sidebar.onRequestSample(mk);
    XCTAssertEqualObjects(e.session.sample.identifier, @"MK-02");
    XCTAssertEqualObjects(root.toast.message, @"MK-02 loaded · heating to 138 °C");
    XCTAssertTrue(e.vacuumOn);
    XCTAssertTrue(e.heaterOn);

    // A bond in progress blocks sample changes.
    BMAppWaitReady(e);
    XCTAssertTrue([e beginBond]);
    XCTAssertTrue(e.bonding);
    root.sidebar.onRequestSample(sq);
    XCTAssertEqualObjects(root.toast.message, @"Bond sequence in progress");
    [e abortBond];

    // Unload releases vacuum and clears the loaded state; a second call is a no-op.
    root.sidebar.onUnloadSample();
    XCTAssertFalse(e.sampleLoaded);
    XCTAssertFalse(e.vacuumOn);
    XCTAssertEqualObjects(root.toast.message, @"Sample unloaded · vacuum released");
    [root showToast:@"Sentinel"];
    root.sidebar.onUnloadSample();
    XCTAssertEqualObjects(root.toast.message, @"Sentinel");

    root.sidebar.onLoadDemo();
    XCTAssertTrue(e.session.demo);
    XCTAssertEqualObjects(e.session.sample.identifier, @"SQ-01");
    XCTAssertTrue(e.sampleLoaded);

    root.sidebar.onNewSession();
    XCTAssertFalse(e.session.demo);
    XCTAssertEqualObjects(e.session.sample.identifier, @"SQ-01");
    XCTAssertEqual(e.session.bonds.count, 0u);
    XCTAssertFalse(e.powerOn);
    XCTAssertEqual(e.state, BMMachineStateOff);
}

- (void)testRunLogAndTopBarCallbacks {
    BMRootViewController *root = BMTestMakeRoot(YES);
    [root loadDemoLot];
    BMSession *session = root.engine.session;
    XCTAssertEqual(session.sample.nets.count, 12u);
    XCTAssertEqual(session.bonds.count, 18u);

    BMNet *net = session.sample.nets[4];
    NSInteger lastIndex = NSNotFound;
    for (NSInteger i = (NSInteger)session.bonds.count - 1; i >= 0; i--) {
        if (session.bonds[(NSUInteger)i].netIndex == 4) { lastIndex = i; break; }
    }
    XCTAssertNotEqual(lastIndex, (NSInteger)NSNotFound);
    BMLogEntry *entry = [[BMLogEntry alloc] init];
    entry.kind = BMLogKindInfo;
    entry.netLabel = net.label;
    entry.message = @"Inspect me";
    root.runLog.onSelectEntry(entry);
    XCTAssertEqual(root.selectedTab, 2);
    XCTAssertNotNil(root.inspectionVC);
    XCTAssertEqual(root.inspectionVC.selectedBondIndex, lastIndex);

    // Empty net labels and unknown labels do not alter the selected bond.
    NSInteger before = root.inspectionVC.selectedBondIndex;
    BMLogEntry *empty = [[BMLogEntry alloc] init];
    empty.netLabel = @"";
    root.runLog.onSelectEntry(empty);
    XCTAssertEqual(root.selectedTab, 2);
    XCTAssertEqual(root.inspectionVC.selectedBondIndex, before);

    [root setSelectedTab:4 animated:NO];
    BMLogEntry *unknown = [[BMLogEntry alloc] init];
    unknown.netLabel = @"NOPE";
    root.runLog.onSelectEntry(unknown);
    XCTAssertEqual(root.selectedTab, 4, @"Unknown net labels do not switch tabs");
    XCTAssertEqual(root.inspectionVC.selectedBondIndex, before);

    // An open net with no bonds switches to Inspection without changing the selection.
    [root setSelectedTab:4 animated:NO];
    BMLogEntry *openNet = [[BMLogEntry alloc] init];
    openNet.netLabel = @"BUS.A";
    root.runLog.onSelectEntry(openNet);
    XCTAssertEqual(root.selectedTab, 2);
    XCTAssertEqual(root.inspectionVC.selectedBondIndex, before);

    root.topBar.onSelectTab(3);
    XCTAssertEqual(root.selectedTab, 3);
    root.topBar.onFocus();
    XCTAssertEqual(root.selectedTab, 1);
    XCTAssertTrue(root.focusMode);
    root.topBar.onSelectTab(2);
    XCTAssertEqual(root.selectedTab, 2);
    XCTAssertFalse(root.focusMode);

    // Help callback is a no-op in screenshot mode.
    [root showToast:@"Sentinel"];
    root.topBar.onHelp();
    XCTAssertEqualObjects(root.toast.message, @"Sentinel");
}

#pragma mark Demo and actions

- (void)testDemoNewSessionAndIBActions {
    BMRootViewController *root = BMTestMakeRoot(NO);
    BMSimulationEngine *e = root.engine;
    [root loadDemoLot];
    XCTAssertEqual(root.selectedTab, 1);
    XCTAssertEqualObjects(e.session.sample.identifier, @"SQ-01");
    XCTAssertTrue(e.session.demo);
    XCTAssertEqual(e.session.closedNetCount, 9);
    XCTAssertEqual(e.session.bonds.count, 18u);
    XCTAssertTrue(e.powerOn);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqualObjects(root.toast.message, @"");

    // Bonding guards both session resets.
    e.bonding = YES;
    [root loadDemoLot];
    XCTAssertEqualObjects(root.toast.message, @"Bond sequence in progress");
    [root startNewSession];
    XCTAssertEqualObjects(root.toast.message, @"Bond sequence in progress");
    XCTAssertTrue(e.session.demo);
    e.bonding = NO;

    [root startNewSession];
    XCTAssertEqualObjects(e.session.sample.identifier, @"SQ-01");
    XCTAssertEqual(e.session.bonds.count, 0u);
    XCTAssertFalse(e.powerOn);
    XCTAssertEqual(e.state, BMMachineStateOff);
    XCTAssertEqual(root.selectedTab, 1);
    XCTAssertEqualObjects(root.toast.message, @"New session · power on, then load a sample");

    // Workspace menu actions.
    [root showMachine:nil];
    XCTAssertEqual(root.selectedTab, 0);
    [root showBonder:nil];
    XCTAssertEqual(root.selectedTab, 1);
    [root showInspection:nil];
    XCTAssertEqual(root.selectedTab, 2);
    [root showCryostat:nil];
    XCTAssertEqual(root.selectedTab, 3);
    [root showRecipes:nil];
    XCTAssertEqual(root.selectedTab, 4);
    [root showBonder:nil];
    XCTAssertEqual(root.selectedTab, 1);

    // Machine power, vacuum and heater actions.
    XCTAssertFalse(e.powerOn);
    [root powerKey:nil];
    XCTAssertTrue(e.powerOn);
    [root toggleVacuum:nil];
    XCTAssertTrue(e.vacuumOn);
    [root toggleHeater:nil];
    XCTAssertTrue(e.heaterOn);
    [root toggleHeater:nil];
    XCTAssertFalse(e.heaterOn);

    // Ultrasonic test guards and success.
    [root startNewSession];
    [root ultrasonicTest:nil];
    XCTAssertEqualObjects(root.toast.message, @"Power is off");
    [root powerKey:nil];
    XCTAssertTrue(e.powerOn);
    e.bonding = YES;
    [root ultrasonicTest:nil];
    XCTAssertEqualObjects(root.toast.message, @"Bond sequence in progress");
    e.bonding = NO;
    e.estop = YES;
    [root ultrasonicTest:nil];
    XCTAssertEqualObjects(root.toast.message, @"Emergency stop engaged");
    e.estop = NO;
    [root ultrasonicTest:nil];
    XCTAssertEqualObjects(root.toast.message, @"Ultrasonic test · 62.5 kHz · 100 ms");
    XCTAssertGreaterThan(e.ultrasonicTestProgress, 0.0);

    // Abort with nothing in progress.
    [root abortBond:nil];
    XCTAssertEqualObjects(root.toast.message, @"No bond in progress");

    // Emergency stop / reset / clear fault.
    [root emergencyStop:nil];
    XCTAssertTrue(e.estop);
    XCTAssertFalse(e.powerOn);
    XCTAssertEqual(e.state, BMMachineStateEmergencyStop);
    XCTAssertEqualObjects(root.toast.message, @"EMERGENCY STOP · outputs disabled");
    [root showToast:@"Sentinel"];
    [root emergencyStop:nil];
    XCTAssertEqualObjects(root.toast.message, @"Sentinel", @"Second E-stop press is ignored");
    XCTAssertTrue(e.estop);

    [root resetEstop:nil];
    XCTAssertFalse(e.estop);
    XCTAssertFalse(e.powerOn);
    XCTAssertEqual(e.state, BMMachineStateOff);
    XCTAssertEqualObjects(root.toast.message, @"E-stop reset · power off");
    [root showToast:@"Sentinel"];
    [root resetEstop:nil];
    XCTAssertEqualObjects(root.toast.message, @"Sentinel", @"Reset E-stop without an active E-stop is ignored");

    e.estop = YES;
    [root clearFault:nil];
    XCTAssertEqualObjects(root.toast.message, @"Release the E-stop first");
    e.estop = NO;
    e.faults = BMFaultCodeNone;
    e.state = BMMachineStateOff;
    [root clearFault:nil];
    XCTAssertEqualObjects(root.toast.message, @"No active fault");
    e.faults = BMFaultCodeWire;
    e.state = BMMachineStateFault;
    [root clearFault:nil];
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertEqual(e.state, BMMachineStateIdle);
}

- (void)testValidateMenuItem {
    BMRootViewController *root = BMTestMakeRoot(YES);
    [root loadDemoLot];
    BMSimulationEngine *e = root.engine;

    NSMenuItem *machine = BMAppMenuItem(@"Machine", @selector(showMachine:), @"1", NSEventModifierFlagCommand);
    NSMenuItem *bonder = BMAppMenuItem(@"Bonder", @selector(showBonder:), @"2", NSEventModifierFlagCommand);
    NSMenuItem *inspection = BMAppMenuItem(@"Inspection", @selector(showInspection:), @"3", NSEventModifierFlagCommand);
    NSMenuItem *cryostat = BMAppMenuItem(@"Cryostat", @selector(showCryostat:), @"4", NSEventModifierFlagCommand);
    NSMenuItem *recipes = BMAppMenuItem(@"Recipes", @selector(showRecipes:), @"5", NSEventModifierFlagCommand);
    NSMenuItem *focus = BMAppMenuItem(@"Focus Mode", @selector(toggleFocusMode:), @"f", NSEventModifierFlagCommand | NSEventModifierFlagShift);
    NSMenuItem *log = BMAppMenuItem(@"Toggle Run Log", @selector(toggleLog:), @"l", NSEventModifierFlagCommand);
    NSMenuItem *newSession = BMAppMenuItem(@"New Session", @selector(newSession:), @"n", NSEventModifierFlagCommand);
    NSMenuItem *demo = BMAppMenuItem(@"Load Demo Lot", @selector(loadDemoLot:), @"d", NSEventModifierFlagCommand | NSEventModifierFlagShift);
    NSMenuItem *exportLog = BMAppMenuItem(@"Export Bond Log…", @selector(exportBondLog:), @"e", NSEventModifierFlagCommand);
    NSMenuItem *power = BMAppMenuItem(@"Power", @selector(powerKey:), @"p", NSEventModifierFlagCommand);
    NSMenuItem *vacuum = BMAppMenuItem(@"Vacuum", @selector(toggleVacuum:), @"v", NSEventModifierFlagCommand | NSEventModifierFlagShift);
    NSMenuItem *heater = BMAppMenuItem(@"Stage Heater", @selector(toggleHeater:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagShift);
    NSMenuItem *ultrasonic = BMAppMenuItem(@"Ultrasonic Test", @selector(ultrasonicTest:), @"u", NSEventModifierFlagCommand);
    NSMenuItem *abort = BMAppMenuItem(@"Abort Bond", @selector(abortBond:), @"", 0);
    NSMenuItem *estop = BMAppMenuItem(@"Emergency Stop", @selector(emergencyStop:), @".", NSEventModifierFlagCommand);
    NSMenuItem *reset = BMAppMenuItem(@"Reset E-Stop", @selector(resetEstop:), @"", 0);
    NSMenuItem *clear = BMAppMenuItem(@"Clear Fault", @selector(clearFault:), @"k", NSEventModifierFlagCommand | NSEventModifierFlagShift);
    NSMenuItem *help = BMAppMenuItem(@"Bonding Machine Help", @selector(showHelp:), @"?", NSEventModifierFlagCommand);
    NSMenuItem *shortcuts = BMAppMenuItem(@"Keyboard Shortcuts", @selector(showShortcuts:), @"", 0);
    NSMenuItem *guide = BMAppMenuItem(@"Simulation Guide", @selector(showSimulationGuide:), @"", 0);
    NSMenuItem *unknown = BMAppMenuItem(@"Unknown", NSSelectorFromString(@"someUnknownAction:"), @"", 0);

    XCTAssertTrue([root validateMenuItem:machine]);
    XCTAssertTrue([root validateMenuItem:bonder]);
    XCTAssertTrue([root validateMenuItem:inspection]);
    XCTAssertTrue([root validateMenuItem:cryostat]);
    XCTAssertTrue([root validateMenuItem:recipes]);
    XCTAssertEqual(machine.state, NSControlStateValueOff);
    XCTAssertEqual(bonder.state, NSControlStateValueOn);
    XCTAssertEqual(inspection.state, NSControlStateValueOff);
    XCTAssertEqual(cryostat.state, NSControlStateValueOff);
    XCTAssertEqual(recipes.state, NSControlStateValueOff);
    XCTAssertTrue([root validateMenuItem:focus]);
    XCTAssertEqualObjects(focus.title, @"Focus Mode");
    XCTAssertEqual(focus.state, NSControlStateValueOff);
    XCTAssertTrue([root validateMenuItem:log]);
    XCTAssertEqualObjects(log.title, @"Hide Run Log");
    XCTAssertEqual(log.state, NSControlStateValueOn);
    XCTAssertTrue([root validateMenuItem:newSession]);
    XCTAssertTrue([root validateMenuItem:demo]);
    XCTAssertTrue([root validateMenuItem:exportLog]);
    XCTAssertTrue([root validateMenuItem:power]);
    XCTAssertTrue([root validateMenuItem:vacuum]);
    XCTAssertTrue([root validateMenuItem:heater]);
    XCTAssertTrue([root validateMenuItem:ultrasonic]);
    XCTAssertFalse([root validateMenuItem:abort]);
    XCTAssertTrue([root validateMenuItem:estop]);
    XCTAssertFalse([root validateMenuItem:reset]);
    XCTAssertFalse([root validateMenuItem:clear]);
    XCTAssertTrue([root validateMenuItem:help]);
    XCTAssertTrue([root validateMenuItem:shortcuts]);
    XCTAssertTrue([root validateMenuItem:guide]);
    XCTAssertTrue([root validateMenuItem:unknown]);

    // Bond in progress disables power, motion, reset and export, enables abort.
    e.bonding = YES;
    XCTAssertFalse([root validateMenuItem:newSession]);
    XCTAssertFalse([root validateMenuItem:demo]);
    XCTAssertFalse([root validateMenuItem:exportLog]);
    XCTAssertFalse([root validateMenuItem:power]);
    XCTAssertFalse([root validateMenuItem:vacuum]);
    XCTAssertFalse([root validateMenuItem:heater]);
    XCTAssertFalse([root validateMenuItem:ultrasonic]);
    XCTAssertTrue([root validateMenuItem:abort]);
    XCTAssertTrue([root validateMenuItem:estop]);
    XCTAssertFalse([root validateMenuItem:reset]);
    e.bonding = NO;

    // E-stop disables power and reset enables E-stop reset.
    e.estop = YES;
    XCTAssertFalse([root validateMenuItem:power]);
    XCTAssertFalse([root validateMenuItem:vacuum]);
    XCTAssertFalse([root validateMenuItem:heater]);
    XCTAssertFalse([root validateMenuItem:ultrasonic]);
    XCTAssertFalse([root validateMenuItem:estop]);
    XCTAssertTrue([root validateMenuItem:reset]);
    XCTAssertFalse([root validateMenuItem:clear]);
    e.estop = NO;

    // Clear fault is enabled with an active fault or fault state.
    e.faults = BMFaultCodeWire;
    XCTAssertTrue([root validateMenuItem:clear]);
    e.faults = BMFaultCodeNone;
    XCTAssertFalse([root validateMenuItem:clear]);
    e.state = BMMachineStateFault;
    XCTAssertTrue([root validateMenuItem:clear]);
    e.state = BMMachineStateReady;

    // Focus mode updates titles and disables the run log toggle.
    [root toggleFocusMode];
    XCTAssertTrue([root validateMenuItem:focus]);
    XCTAssertEqualObjects(focus.title, @"Exit Focus Mode");
    XCTAssertEqual(focus.state, NSControlStateValueOn);
    XCTAssertFalse([root validateMenuItem:log]);
    XCTAssertTrue([root validateMenuItem:machine]);
    XCTAssertTrue([root validateMenuItem:bonder]);
    XCTAssertEqualObjects(log.title, @"Hide Run Log");
    XCTAssertEqual(machine.state, NSControlStateValueOff);
    XCTAssertEqual(bonder.state, NSControlStateValueOn);
    [root toggleFocusMode];

    [root toggleLog:nil];
    XCTAssertTrue([root validateMenuItem:log]);
    XCTAssertEqualObjects(log.title, @"Show Run Log");
    XCTAssertEqual(log.state, NSControlStateValueOff);

    [root setSelectedTab:2 animated:NO];
    XCTAssertTrue([root validateMenuItem:inspection]);
    XCTAssertTrue([root validateMenuItem:machine]);
    XCTAssertTrue([root validateMenuItem:bonder]);
    XCTAssertEqual(inspection.state, NSControlStateValueOn);
    XCTAssertEqual(machine.state, NSControlStateValueOff);
    XCTAssertEqual(bonder.state, NSControlStateValueOff);
}

#pragma mark Refresh and export

- (void)testChromeSignatureAndRefreshAll {
    BMRootViewController *root = BMTestMakeRoot(YES);
    [root loadDemoLot];
    BMSimulationEngine *e = root.engine;
    BMSession *session = e.session;
    XCTAssertEqualObjects(root.lastChromeSignature, [root chromeSignature]);

    void (^check)(NSString *, void (^)(void)) = ^(NSString *label, void (^mutate)(void)) {
        NSString *before = root.lastChromeSignature;
        mutate();
        [root refreshAll];
        XCTAssertNotEqualObjects(root.lastChromeSignature, before, @"%@ should change the chrome signature", label);
        XCTAssertEqualObjects(root.lastChromeSignature, [root chromeSignature], @"%@ signature should be current", label);
    };

    check(@"stageTempActual", ^{ e.stageTempActual += 5.0; });
    check(@"stageTempSet", ^{ e.stageTempSet += 5.0; });
    check(@"vacuumInHg", ^{ e.vacuumInHg += 0.5; });
    check(@"spoolRemainingPct", ^{ e.spoolRemainingPct -= 1.0; });
    check(@"toolLifePct", ^{ e.toolLifePct -= 0.01; });
    check(@"wireTailMil", ^{ e.wireTailMil += 1.0; });
    check(@"assistedStaging", ^{ e.assistedStaging = !e.assistedStaging; });
    check(@"selectedNetIndex", ^{ e.selectedNetIndex = (e.selectedNetIndex + 1) % (NSInteger)session.sample.nets.count; });
    check(@"currentOrdinal", ^{ e.currentOrdinal = 1; });
    check(@"cryostatProgress", ^{ e.cryostatProgress = 0.6; });
    check(@"cryostatTemperatureK", ^{ e.cryostatTemperatureK = 100.0; });
    check(@"experimentComplete", ^{ e.experimentComplete = YES; });
    check(@"recipe power", ^{ session.recipe.power1 += 0.01; });
    check(@"log entry", ^{
        BMLogEntry *entry = [[BMLogEntry alloc] init];
        entry.kind = BMLogKindInfo;
        entry.message = @"Extra log entry";
        [session.log addObject:entry];
    });

    // Freeform contact changes are part of the signature.
    [root loadSampleFromSidebar:[BMSampleLibrary freeformSample]];
    [root refreshAll];
    check(@"freeform contact", ^{ [e addFreeformContactAtPointMM:CGPointMake(0.5, 0.5)]; });

    // Chrome-only state changes.
    check(@"selected tab", ^{ [root setSelectedTab:2 animated:NO]; });
    check(@"focus mode", ^{ [root toggleFocusMode]; });
    check(@"focus mode off", ^{ [root toggleFocusMode]; });
    check(@"log visibility", ^{ [root toggleLog:nil]; });

    XCTAssertEqualObjects(root.topBar.clockText, @"14:32:08");
    XCTAssertEqualObjects(root.statusStrip.clockText, @"14:32:08");
    XCTAssertTrue(root.statusStrip.engine == e);
    XCTAssertTrue(root.console.engine == e);

    // The sidebar redraws when engine values change.
    [root setSelectedTab:1 animated:NO];
    [root refreshAll];
    NSString *beforeSidebar = BMAppDigest(root.sidebar);
    e.spoolRemainingPct -= 17.0;
    [root refreshAll];
    NSString *afterSidebar = BMAppDigest(root.sidebar);
    XCTAssertNotEqualObjects(beforeSidebar, afterSidebar);

    // Non-screenshot roots display a live clock.
    BMRootViewController *live = BMTestMakeRoot(NO);
    [live refreshAll];
    XCTAssertTrue(live.topBar.clockText.length > 0);
    XCTAssertEqualObjects(live.topBar.clockText, live.statusStrip.clockText);
    XCTAssertFalse([live.topBar.clockText isEqualToString:@"14:32:08"]);
}

- (void)testCSVExportAndHelpGuards {
    BMRootViewController *root = BMTestMakeRoot(YES);
    XCTAssertEqualObjects([root csvField:nil], @"");
    XCTAssertEqualObjects([root csvField:@"plain"], @"plain");
    XCTAssertEqualObjects([root csvField:@"a,b"], @"\"a,b\"");
    XCTAssertEqualObjects([root csvField:@"a\"b"], @"\"a\"\"b\"");
    XCTAssertEqualObjects([root csvField:@"a\nb"], @"\"a\nb\"");
    XCTAssertEqualObjects([root csvField:@"a\rb"], @"\"a\rb\"");

    // Screenshot mode never opens a save panel.
    [root loadDemoLot];
    [root showToast:@"Sentinel"];
    [root exportBondLog:nil];
    XCTAssertEqualObjects(root.toast.message, @"Sentinel");
    [root showHelp:nil];
    [root showShortcuts:nil];
    [root showSimulationGuide:nil];
    XCTAssertEqualObjects(root.toast.message, @"Sentinel");

    BMRootViewController *live = BMTestMakeRoot(NO);
    [live exportBondLog:nil];
    XCTAssertEqualObjects(live.toast.message, @"No session to export");
}

- (void)testRenderAllTabsAndFocus {
    BMRootViewController *root = BMTestMakeRoot(YES);
    NSWindow *window = BMTestHostViewSized(root.view, NSMakeSize(1440, 900));
    root.hostWindow = window;
    [root loadDemoLot];
    [root refreshAll];

    NSMutableArray<NSString *> *digests = [NSMutableArray array];
    for (NSInteger tab = 0; tab <= 4; tab++) {
        [root setSelectedTab:tab animated:NO];
        [root refreshAll];
        NSBitmapImageRep *rep = BMTestRenderView(root.view);
        XCTAssertTrue(BMTestBitmapHasVariation(rep), @"Tab %ld should render content", (long)tab);
        XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(rep), 12, @"Tab %ld should render colour", (long)tab);
        [digests addObject:BMTestBitmapDigest(rep)];
    }
    for (NSUInteger i = 0; i < digests.count; i++) {
        for (NSUInteger j = i + 1; j < digests.count; j++) {
            XCTAssertNotEqualObjects(digests[i], digests[j], @"Tabs %lu and %lu should differ", (unsigned long)i, (unsigned long)j);
        }
    }

    [root setSelectedTab:1 animated:NO];
    [root toggleFocusMode];
    [root refreshAll];
    NSBitmapImageRep *focusRep = BMTestRenderView(root.view);
    XCTAssertTrue(BMTestBitmapHasVariation(focusRep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(focusRep), 12);
    XCTAssertNotEqualObjects(BMTestBitmapDigest(focusRep), digests[1]);
    [root toggleFocusMode];
}

#pragma mark App shell

- (void)testMainWindowController {
    BMMainWindowController *normal = [[BMMainWindowController alloc] initWithScreenshotMode:NO];
    NSWindow *w = normal.window;
    XCTAssertNotNil(w);
    XCTAssertEqualObjects(w.title, @"Bonding Machine");
    NSWindowStyleMask mask = w.styleMask;
    XCTAssertTrue((mask & NSWindowStyleMaskTitled) != 0);
    XCTAssertTrue((mask & NSWindowStyleMaskClosable) != 0);
    XCTAssertTrue((mask & NSWindowStyleMaskMiniaturizable) != 0);
    XCTAssertTrue((mask & NSWindowStyleMaskResizable) != 0);
    XCTAssertTrue((mask & NSWindowStyleMaskFullSizeContentView) != 0);
    XCTAssertTrue((mask & NSWindowStyleMaskBorderless) == 0);
    XCTAssertEqualObjects(w.appearance.name, NSAppearanceNameDarkAqua);
    XCTAssertEqualWithAccuracy(w.contentMinSize.width, 1180.0, 1e-6);
    XCTAssertEqualWithAccuracy(w.contentMinSize.height, 760.0, 1e-6);
    XCTAssertTrue(w.contentViewController == normal.rootViewController);
    XCTAssertFalse(normal.rootViewController.screenshotMode);
    XCTAssertFalse(normal.rootViewController.engine.screenshotMode);
    XCTAssertTrue([w.backgroundColor isEqual:[BMTheme ink]]);
    XCTAssertEqual(w.titleVisibility, NSWindowTitleHidden);
    XCTAssertTrue(w.titlebarAppearsTransparent);
    XCTAssertTrue(w.hasShadow);
    XCTAssertTrue((w.collectionBehavior & NSWindowCollectionBehaviorFullScreenPrimary) != 0);
    XCTAssertEqualObjects(w.frameAutosaveName, @"BondingMachineMainWindow");
    XCTAssertEqualWithAccuracy(normal.rootViewController.view.bounds.size.width, 1440.0, 1e-6);
    XCTAssertEqualWithAccuracy(normal.rootViewController.view.bounds.size.height, 900.0, 1e-6);
    XCTAssertNotNil(normal.rootViewController.hostWindow == nil ? nil : @"set");
    [w setFrameAutosaveName:@""];
    w.releasedWhenClosed = NO;
    [w close];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"NSWindow Frame BondingMachineMainWindow"];

    BMMainWindowController *shot = [[BMMainWindowController alloc] initWithScreenshotMode:YES];
    NSWindow *sw = shot.window;
    XCTAssertNotNil(sw);
    XCTAssertEqualObjects(sw.title, @"Bonding Machine");
    XCTAssertEqual(sw.styleMask, NSWindowStyleMaskBorderless);
    XCTAssertEqualObjects(sw.appearance.name, NSAppearanceNameDarkAqua);
    XCTAssertEqualWithAccuracy(sw.frame.origin.x, 40.0, 1e-6);
    XCTAssertEqualWithAccuracy(sw.frame.origin.y, 40.0, 1e-6);
    XCTAssertEqualWithAccuracy(sw.frame.size.width, 1440.0, 1e-6);
    XCTAssertEqualWithAccuracy(sw.frame.size.height, 900.0, 1e-6);
    XCTAssertEqualWithAccuracy(sw.contentMinSize.width, 1180.0, 1e-6);
    XCTAssertEqualWithAccuracy(sw.contentMinSize.height, 760.0, 1e-6);
    XCTAssertTrue(shot.rootViewController.screenshotMode);
    XCTAssertTrue(shot.rootViewController.engine.screenshotMode);
    sw.releasedWhenClosed = NO;
    [sw close];
}

- (void)testMenuBuilder {
    NSMenu *menu = [BMMenuBuilder mainMenu];
    XCTAssertNotNil(menu);
    XCTAssertEqualObjects(menu.title, @"Main");
    XCTAssertEqual(menu.numberOfItems, 7);
    NSArray<NSString *> *topTitles = @[@"Bonding Machine", @"File", @"Edit", @"View", @"Machine", @"Window", @"Help"];
    for (NSInteger i = 0; i < 7; i++) {
        NSMenuItem *top = [menu itemAtIndex:i];
        XCTAssertEqualObjects(top.title, topTitles[(NSUInteger)i], @"Top-level menu %ld title", (long)i);
        XCTAssertNotNil(top.submenu);
        XCTAssertEqualObjects(top.submenu.title, topTitles[(NSUInteger)i]);
    }
    NSApp.mainMenu = menu;

    // App menu
    NSMenu *app = [menu itemAtIndex:0].submenu;
    XCTAssertEqual(app.numberOfItems, 11);
    NSArray<NSString *> *appTitles = @[@"About Bonding Machine", @"", @"Preferences…", @"", @"Services", @"", @"Hide Bonding Machine", @"Hide Others", @"Show All", @"", @"Quit Bonding Machine"];
    for (NSInteger i = 0; i < (NSInteger)appTitles.count; i++) {
        XCTAssertEqualObjects([app itemAtIndex:i].title, appTitles[(NSUInteger)i], @"App menu item %ld", (long)i);
    }
    XCTAssertEqual([app itemAtIndex:0].action, @selector(showAbout:));
    XCTAssertEqual([app itemAtIndex:2].action, @selector(showPreferences:));
    XCTAssertEqualObjects([app itemAtIndex:2].keyEquivalent, @",");
    XCTAssertEqual([app itemAtIndex:2].keyEquivalentModifierMask, NSEventModifierFlagCommand);
    XCTAssertNotNil([app itemAtIndex:4].submenu);
    XCTAssertNotNil(NSApp.servicesMenu);
    XCTAssertEqualObjects(NSApp.servicesMenu.title, @"Services");
    XCTAssertNotNil([app itemAtIndex:4].submenu);
    XCTAssertEqualObjects([app itemAtIndex:4].submenu.title, @"Services");
    XCTAssertEqual([app itemAtIndex:6].action, @selector(hide:));
    XCTAssertEqualObjects([app itemAtIndex:6].keyEquivalent, @"h");
    XCTAssertEqual([app itemAtIndex:7].action, @selector(hideOtherApplications:));
    XCTAssertEqual([app itemAtIndex:7].keyEquivalentModifierMask, NSEventModifierFlagCommand | NSEventModifierFlagOption);
    XCTAssertEqual([app itemAtIndex:8].action, @selector(unhideAllApplications:));
    XCTAssertEqual([app itemAtIndex:10].action, @selector(terminate:));
    XCTAssertEqualObjects([app itemAtIndex:10].keyEquivalent, @"q");
    for (NSInteger i = 0; i < app.numberOfItems; i++) {
        NSMenuItem *item = [app itemAtIndex:i];
        if (item.submenu == nil) XCTAssertTrue(item.target == nil, @"App menu item %ld target", (long)i);
    }

    // File menu
    NSMenu *file = [menu itemAtIndex:1].submenu;
    XCTAssertEqual(file.numberOfItems, 4);
    XCTAssertEqualObjects([file itemAtIndex:0].title, @"New Session");
    XCTAssertEqual([file itemAtIndex:0].action, @selector(newSession:));
    XCTAssertEqualObjects([file itemAtIndex:0].keyEquivalent, @"n");
    XCTAssertEqual([file itemAtIndex:0].keyEquivalentModifierMask, NSEventModifierFlagCommand);
    XCTAssertEqualObjects([file itemAtIndex:1].title, @"Load Demo Lot");
    XCTAssertEqual([file itemAtIndex:1].action, @selector(loadDemoLot:));
    XCTAssertEqualObjects([file itemAtIndex:1].keyEquivalent, @"d");
    XCTAssertEqual([file itemAtIndex:1].keyEquivalentModifierMask, NSEventModifierFlagCommand | NSEventModifierFlagShift);
    XCTAssertTrue([file itemAtIndex:2].isSeparatorItem);
    XCTAssertEqualObjects([file itemAtIndex:3].title, @"Export Bond Log…");
    XCTAssertEqual([file itemAtIndex:3].action, @selector(exportBondLog:));
    XCTAssertEqualObjects([file itemAtIndex:3].keyEquivalent, @"e");

    // Edit menu
    NSMenu *edit = [menu itemAtIndex:2].submenu;
    XCTAssertEqual(edit.numberOfItems, 7);
    NSArray<NSString *> *editTitles = @[@"Undo", @"Redo", @"", @"Cut", @"Copy", @"Paste", @"Select All"];
    for (NSInteger i = 0; i < (NSInteger)editTitles.count; i++) XCTAssertEqualObjects([edit itemAtIndex:i].title, editTitles[(NSUInteger)i]);
    XCTAssertEqual([edit itemAtIndex:0].action, NSSelectorFromString(@"undo:"));
    XCTAssertEqualObjects([edit itemAtIndex:0].keyEquivalent, @"z");
    XCTAssertEqual([edit itemAtIndex:1].action, NSSelectorFromString(@"redo:"));
    XCTAssertEqual([edit itemAtIndex:1].keyEquivalentModifierMask, NSEventModifierFlagCommand | NSEventModifierFlagShift);
    XCTAssertEqual([edit itemAtIndex:3].action, @selector(cut:));
    XCTAssertEqual([edit itemAtIndex:4].action, @selector(copy:));
    XCTAssertEqual([edit itemAtIndex:5].action, @selector(paste:));
    XCTAssertEqual([edit itemAtIndex:6].action, @selector(selectAll:));

    // View menu
    NSMenu *view = [menu itemAtIndex:3].submenu;
    XCTAssertEqual(view.numberOfItems, 8);
    NSArray<NSString *> *viewTitles = @[@"Machine", @"Bonder", @"Inspection", @"Cryostat", @"Recipes", @"", @"Focus Mode", @"Toggle Run Log"];
    NSArray<NSString *> *viewKeys = @[@"1", @"2", @"3", @"4", @"5", @"", @"f", @"l"];
    for (NSInteger i = 0; i < (NSInteger)viewTitles.count; i++) {
        NSMenuItem *item = [view itemAtIndex:i];
        XCTAssertEqualObjects(item.title, viewTitles[(NSUInteger)i]);
        if (i != 5) XCTAssertEqualObjects(item.keyEquivalent, viewKeys[(NSUInteger)i]);
    }
    XCTAssertEqual([view itemAtIndex:0].action, @selector(showMachine:));
    XCTAssertEqual([view itemAtIndex:1].action, @selector(showBonder:));
    XCTAssertEqual([view itemAtIndex:2].action, @selector(showInspection:));
    XCTAssertEqual([view itemAtIndex:3].action, @selector(showCryostat:));
    XCTAssertEqual([view itemAtIndex:4].action, @selector(showRecipes:));
    XCTAssertTrue([view itemAtIndex:5].isSeparatorItem);
    XCTAssertEqual([view itemAtIndex:6].action, @selector(toggleFocusMode:));
    XCTAssertEqual([view itemAtIndex:6].keyEquivalentModifierMask, NSEventModifierFlagCommand | NSEventModifierFlagShift);
    XCTAssertEqual([view itemAtIndex:7].action, @selector(toggleLog:));
    XCTAssertEqual([view itemAtIndex:7].keyEquivalentModifierMask, NSEventModifierFlagCommand);

    // Machine menu
    NSMenu *machine = [menu itemAtIndex:4].submenu;
    XCTAssertEqual(machine.numberOfItems, 9);
    NSArray<NSString *> *machineTitles = @[@"Power", @"Vacuum", @"Stage Heater", @"Ultrasonic Test", @"", @"Abort Bond", @"Emergency Stop", @"Reset E-Stop", @"Clear Fault"];
    for (NSInteger i = 0; i < (NSInteger)machineTitles.count; i++) XCTAssertEqualObjects([machine itemAtIndex:i].title, machineTitles[(NSUInteger)i]);
    XCTAssertEqual([machine itemAtIndex:0].action, @selector(powerKey:));
    XCTAssertEqual([machine itemAtIndex:1].action, @selector(toggleVacuum:));
    XCTAssertEqual([machine itemAtIndex:2].action, @selector(toggleHeater:));
    XCTAssertEqual([machine itemAtIndex:3].action, @selector(ultrasonicTest:));
    XCTAssertTrue([machine itemAtIndex:4].isSeparatorItem);
    XCTAssertEqual([machine itemAtIndex:5].action, @selector(abortBond:));
    XCTAssertEqualObjects([machine itemAtIndex:5].keyEquivalent, @"");
    XCTAssertEqual([machine itemAtIndex:6].action, @selector(emergencyStop:));
    XCTAssertEqualObjects([machine itemAtIndex:6].keyEquivalent, @".");
    XCTAssertEqual([machine itemAtIndex:7].action, @selector(resetEstop:));
    XCTAssertEqualObjects([machine itemAtIndex:7].keyEquivalent, @"");
    XCTAssertEqual([machine itemAtIndex:8].action, @selector(clearFault:));

    // Window menu
    NSMenu *window = [menu itemAtIndex:5].submenu;
    XCTAssertEqual(window.numberOfItems, 4);
    XCTAssertEqualObjects([window itemAtIndex:0].title, @"Minimize");
    XCTAssertEqual([window itemAtIndex:0].action, @selector(performMiniaturize:));
    XCTAssertEqual([window itemAtIndex:1].action, @selector(performZoom:));
    XCTAssertTrue([window itemAtIndex:2].isSeparatorItem);
    XCTAssertEqual([window itemAtIndex:3].action, @selector(arrangeInFront:));
    XCTAssertTrue(NSApp.windowsMenu == window);

    // Help menu
    NSMenu *help = [menu itemAtIndex:6].submenu;
    XCTAssertEqual(help.numberOfItems, 4);
    XCTAssertEqualObjects([help itemAtIndex:0].title, @"Bonding Machine Help");
    XCTAssertEqual([help itemAtIndex:0].action, @selector(showHelp:));
    XCTAssertEqualObjects([help itemAtIndex:0].keyEquivalent, @"?");
    XCTAssertEqual([help itemAtIndex:0].keyEquivalentModifierMask, NSEventModifierFlagCommand);
    XCTAssertTrue([help itemAtIndex:1].isSeparatorItem);
    XCTAssertEqualObjects([help itemAtIndex:2].title, @"Keyboard Shortcuts");
    XCTAssertEqual([help itemAtIndex:2].action, @selector(showShortcuts:));
    XCTAssertEqualObjects([help itemAtIndex:3].title, @"Simulation Guide");
    XCTAssertEqual([help itemAtIndex:3].action, @selector(showSimulationGuide:));
    XCTAssertTrue(NSApp.helpMenu == help);

    // Every custom action is implemented by the root controller.
    BMRootViewController *root = BMTestMakeRoot(YES);
    for (NSString *selName in BMAppCustomMenuSelectors()) {
        XCTAssertTrue([root respondsToSelector:NSSelectorFromString(selName)], @"Root should implement %@", selName);
    }
}

- (void)testAppDelegateAndBundle {
    NSMenu *servicesBefore = NSApp.servicesMenu;
    BMAppDelegate *delegate = [[BMAppDelegate alloc] init];
    [delegate applicationWillFinishLaunching:[NSNotification notificationWithName:NSApplicationWillFinishLaunchingNotification object:NSApp]];
    XCTAssertEqualObjects(NSApp.appearance.name, NSAppearanceNameDarkAqua);
    XCTAssertNotNil(NSApp.mainMenu);
    XCTAssertEqualObjects(NSApp.mainMenu.title, @"Main");
    XCTAssertEqual(NSApp.mainMenu.numberOfItems, 7);
    XCTAssertNotNil(NSApp.helpMenu);
    NSMenuItem *appTop = [NSApp.mainMenu itemAtIndex:0];
    NSMenu *appMenu = appTop.submenu;
    NSMenuItem *servicesItem = [appMenu itemAtIndex:4];
    if (servicesBefore == nil) XCTAssertTrue(NSApp.servicesMenu == servicesItem.submenu, @"Builder should register the Services menu");
    XCTAssertTrue([delegate applicationShouldTerminateAfterLastWindowClosed:NSApp]);
    XCTAssertTrue([delegate applicationSupportsSecureRestorableState:NSApp]);

    NSString *rootDir = [[@__FILE__ stringByDeletingLastPathComponent] stringByDeletingLastPathComponent];
    NSString *bundlePath = [rootDir stringByAppendingPathComponent:@"build/Build/Products/Debug/BondingMachine.app"];
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[bundlePath stringByAppendingPathComponent:@"Contents/Info.plist"]];
    XCTAssertNotNil(info, @"Built app Info.plist should exist at %@", bundlePath);
    XCTAssertEqualObjects(info[@"CFBundleIconName"], @"AppIcon");
    XCTAssertEqualObjects(info[@"CFBundleIconFile"], @"AppIcon");
    XCTAssertEqualObjects(info[@"CFBundleIdentifier"], @"com.bondingmachine.app");
    XCTAssertEqualObjects(info[@"CFBundleDisplayName"], @"Bonding Machine");
    XCTAssertEqualObjects(info[@"LSMinimumSystemVersion"], @"13.0");
    XCTAssertEqualObjects(info[@"NSPrincipalClass"], @"NSApplication");

    NSString *resources = [bundlePath stringByAppendingPathComponent:@"Contents/Resources"];
    NSString *icnsPath = [resources stringByAppendingPathComponent:@"AppIcon.icns"];
    NSData *icns = [NSData dataWithContentsOfFile:icnsPath];
    XCTAssertNotNil(icns);
    XCTAssertGreaterThan(icns.length, 20 * 1024);
    XCTAssertEqualObjects([icns subdataWithRange:NSMakeRange(0, 4)], [NSData dataWithBytes:"icns" length:4]);
    NSString *carPath = [resources stringByAppendingPathComponent:@"Assets.car"];
    NSData *car = [NSData dataWithContentsOfFile:carPath];
    XCTAssertNotNil(car);
    XCTAssertGreaterThan(car.length, 100 * 1024);

    NSImage *icon = NSApp.applicationIconImage;
    XCTAssertNotNil(icon);
    XCTAssertGreaterThanOrEqual(icon.size.width, 32.0);
    XCTAssertGreaterThanOrEqual(icon.size.height, 32.0);
}

#pragma mark Persistence

- (void)testStorePersistenceAndPreferences {
    BMTestStateSnapshot *snapshot = BMTestSnapshotState();
    BMStore *store = [BMStore shared];
    [store.userRecipes removeAllObjects];
    [store saveUserRecipes];
    NSString *path = BMTestRecipesPath();
    XCTAssertTrue([[NSFileManager defaultManager] fileExistsAtPath:path]);
    NSArray *empty = [NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:path] options:0 error:nil];
    XCTAssertEqual(empty.count, 0u);

    BMRecipe *recipe = [[BMRecipeLibrary defaultRecipe] copy];
    recipe.identifier = @"TEST-RECIPE";
    recipe.name = @"Test Recipe";
    recipe.power1 = 0.61;
    [store addUserRecipe:recipe];
    XCTAssertEqual(store.userRecipes.count, 1u);
    NSArray *saved = [NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:path] options:0 error:nil];
    XCTAssertEqual(saved.count, 1u);
    XCTAssertEqualObjects(saved[0][@"identifier"], @"TEST-RECIPE");
    XCTAssertEqualWithAccuracy([saved[0][@"power1"] doubleValue], 0.61, 1e-9);

    BMRecipe *updated = [recipe copy];
    updated.power1 = 0.72;
    [store addUserRecipe:updated];
    XCTAssertEqual(store.userRecipes.count, 1u, @"Upsert keeps one recipe per identifier");
    saved = [NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:path] options:0 error:nil];
    XCTAssertEqual(saved.count, 1u);
    XCTAssertEqualWithAccuracy([saved[0][@"power1"] doubleValue], 0.72, 1e-9);

    // Missing fields receive defaults and out-of-range values are clamped.
    NSDictionary *partial = @{@"identifier": @"PARTIAL",
                              @"power1": @9.0, @"time1": @5000.0, @"force1": @1.0,
                              @"stageTempC": @999.0, @"wireDiameterUM": @1000.0,
                              @"loopHeightMil": @100.0, @"tailMil": @0.1, @"pullbackPct": @500.0,
                              @"rampMS": @0.0};
    NSData *partialData = [NSJSONSerialization dataWithJSONObject:@[partial] options:0 error:nil];
    XCTAssertTrue([partialData writeToFile:path atomically:YES]);
    [store.userRecipes removeAllObjects];
    [store loadUserRecipes];
    XCTAssertEqual(store.userRecipes.count, 1u);
    BMRecipe *loaded = store.userRecipes.firstObject;
    XCTAssertEqualObjects(loaded.identifier, @"PARTIAL");
    XCTAssertFalse(loaded.builtIn);
    XCTAssertEqualObjects(loaded.name, @"Custom recipe");
    XCTAssertEqualObjects(loaded.summary, @"");
    XCTAssertEqualObjects(loaded.wireMaterial, @"Al");
    XCTAssertEqualObjects(loaded.stitchMode, @"1-2-2");
    XCTAssertFalse(loaded.stitchEnabled);
    XCTAssertFalse(loaded.highPower);
    XCTAssertTrue(loaded.rampEnabled);
    XCTAssertEqualWithAccuracy(loaded.power1, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(loaded.time1, 400.0, 1e-9);
    XCTAssertEqualWithAccuracy(loaded.force1, 15.0, 1e-9);
    XCTAssertEqualWithAccuracy(loaded.stageTempC, 250.0, 1e-9);
    XCTAssertEqualWithAccuracy(loaded.wireDiameterUM, 50.8, 1e-9);
    XCTAssertEqualWithAccuracy(loaded.loopHeightMil, 15.0, 1e-9);
    XCTAssertEqualWithAccuracy(loaded.tailMil, 2.0, 1e-9);
    XCTAssertEqualWithAccuracy(loaded.pullbackPct, 100.0, 1e-9);
    XCTAssertEqualWithAccuracy(loaded.rampMS, 60.0, 1e-9);
    XCTAssertEqualWithAccuracy(loaded.power2, 0.48, 1e-9);
    XCTAssertEqualWithAccuracy(loaded.time2, 40.0, 1e-9);
    XCTAssertEqualWithAccuracy(loaded.force2, 40.0, 1e-9);

    // Preferences write through to user defaults.
    store.guidedHints = NO;
    store.reducedMotion = YES;
    store.soundEnabled = NO;
    store.imperialUnits = YES;
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    XCTAssertNotNil([defaults objectForKey:@"bm.guidedHints"]);
    XCTAssertFalse([defaults boolForKey:@"bm.guidedHints"]);
    XCTAssertNotNil([defaults objectForKey:@"bm.reducedMotion"]);
    XCTAssertTrue([defaults boolForKey:@"bm.reducedMotion"]);
    XCTAssertNotNil([defaults objectForKey:@"bm.sound"]);
    XCTAssertFalse([defaults boolForKey:@"bm.sound"]);
    XCTAssertNotNil([defaults objectForKey:@"bm.imperial"]);
    XCTAssertTrue([defaults boolForKey:@"bm.imperial"]);

    [store resetPreferences];
    XCTAssertTrue(store.guidedHints);
    XCTAssertFalse(store.reducedMotion);
    XCTAssertTrue(store.soundEnabled);
    XCTAssertFalse(store.imperialUnits);
    for (NSString *key in @[@"bm.guidedHints", @"bm.reducedMotion", @"bm.sound", @"bm.imperial"]) {
        XCTAssertNil([defaults objectForKey:key], @"%@ should be removed", key);
    }

    BMTestRestoreState(snapshot);
}

#pragma mark Exporter

- (void)testScreenshotExporter {
    BMMainWindowController *wc = [[BMMainWindowController alloc] initWithScreenshotMode:YES];
    BMRootViewController *root = wc.rootViewController;
    NSWindow *window = wc.window;
    root.hostWindow = window;
    NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"BondingMachineTests-%@", NSUUID.UUID.UUIDString]];
    BMScreenshotExporter *exporter = [[BMScreenshotExporter alloc] initWithRoot:root window:window];
    __block BOOL completed = NO;
    __block BOOL ok = NO;
    __block NSArray<NSString *> *paths = nil;
    [exporter runWithDirectory:dir completion:^(BOOL ok_, NSArray<NSString *> *paths_) {
        completed = YES;
        ok = ok_;
        paths = paths_;
    }];
    XCTAssertTrue(completed);
    XCTAssertTrue(ok);
    XCTAssertEqual(paths.count, 6u);
    NSArray<NSString *> *names = @[@"01-machine", @"02-bonder", @"03-focus", @"04-inspection", @"05-cryostat", @"06-recipes"];
    NSMutableSet<NSString *> *digests = [NSMutableSet set];
    for (NSInteger i = 0; i < (NSInteger)names.count; i++) {
        NSString *expectedPath = [dir stringByAppendingPathComponent:[names[(NSUInteger)i] stringByAppendingString:@".png"]];
        XCTAssertEqualObjects(paths[(NSUInteger)i], expectedPath);
        NSData *data = [NSData dataWithContentsOfFile:expectedPath];
        XCTAssertNotNil(data, @"%@ should exist", expectedPath);
        NSBitmapImageRep *rep = [NSBitmapImageRep imageRepWithData:data];
        XCTAssertNotNil(rep);
        XCTAssertEqual(rep.pixelsWide, 2880);
        XCTAssertEqual(rep.pixelsHigh, 1800);
        XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(rep), 12);
        NSString *digest = BMTestBitmapDigest(rep);
        XCTAssertFalse([digests containsObject:digest], @"Scene %ld should be distinct", (long)i);
        [digests addObject:digest];
    }

    XCTAssertEqual(root.selectedTab, 1);
    XCTAssertFalse(root.focusMode);
    XCTAssertEqualObjects(root.engine.session.sample.identifier, @"SQ-01");
    XCTAssertEqual(root.engine.session.bonds.count, 18u);

    // A regular file at the destination path fails cleanly.
    NSString *filePath = [dir stringByAppendingPathComponent:@"not-a-directory"];
    XCTAssertTrue([[NSData dataWithBytes:"x" length:1] writeToFile:filePath atomically:YES]);
    __block BOOL failCompleted = NO;
    __block BOOL failOK = YES;
    __block NSArray<NSString *> *failPaths = nil;
    [exporter runWithDirectory:filePath completion:^(BOOL ok_, NSArray<NSString *> *paths_) {
        failCompleted = YES;
        failOK = ok_;
        failPaths = paths_;
    }];
    XCTAssertTrue(failCompleted);
    XCTAssertFalse(failOK);
    XCTAssertEqual(failPaths.count, 0u);

    [[NSFileManager defaultManager] removeItemAtPath:dir error:nil];
    window.releasedWhenClosed = NO;
    [window close];
}

#pragma mark Live SceneKit window

- (void)testLiveWindowTabCycle {
    BMMainWindowController *wc = [[BMMainWindowController alloc] initWithScreenshotMode:NO];
    NSWindow *window = wc.window;
    BMRootViewController *root = wc.rootViewController;
    root.hostWindow = window;
    [root loadDemoLot];
    [window makeKeyAndOrderFront:nil];
    BMAppPump(0.25);
    for (NSInteger pass = 0; pass < 2; pass++) {
        for (NSInteger tab = 0; tab <= 4; tab++) {
            [root setSelectedTab:tab animated:NO];
            BMAppPump(tab == 0 ? 0.6 : 0.15);
        }
        [root setSelectedTab:1 animated:NO];
        [root toggleFocusMode];
        BMAppPump(0.2);
        [root toggleFocusMode];
        BMAppPump(0.15);
    }
    XCTAssertTrue(window.isVisible);
    XCTAssertEqual(root.selectedTab, 1);
    [window setFrameAutosaveName:@""];
    window.releasedWhenClosed = NO;
    [window close];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"NSWindow Frame BondingMachineMainWindow"];
}

- (void)testAnimatedMachineTabSwitchKeepsSceneKitHostStable {
    BMTestStateSnapshot *snap = BMTestSnapshotState();
    BMRootViewController *root = BMTestMakeRoot(NO);
    NSWindow *window = BMTestHostViewSized(root.view, NSMakeSize(1440, 900));
    [root loadDemoLot];
    XCTAssertEqual(root.selectedTab, 1);
    XCTAssertNil(root.machineVC, @"Machine workspace is created lazily on first visit");

    // First visit from Bonder: the workspace is created, hosted once,
    // layer-backed up front, and revealed without an alpha fade.
    [root setSelectedTab:0 animated:YES];
    BMMachineViewController *machine = root.machineVC;
    XCTAssertNotNil(machine);
    NSView *mv = machine.view;
    XCTAssertNotNil(mv.layer);
    XCTAssertTrue(mv.wantsLayer, @"SceneKit host must be layer-backed before display");
    XCTAssertEqualWithAccuracy(mv.alphaValue, 1.0, 1e-9, @"Machine tab must not be alpha-faded in");
    XCTAssertTrue(mv.superview == root.workspaceContainer);
    XCTAssertFalse(mv.hidden);
    XCTAssertTrue(machine.active);

    NSView *card = (NSView *)[machine valueForKey:@"cardView"];
    NSView *sceneView = (NSView *)[machine valueForKey:@"sceneView"];
    XCTAssertNotNil(card);
    XCTAssertTrue(sceneView.superview == card);
    CALayer *hostLayer = mv.layer;
    CALayer *cardLayer = card.layer;

    // Visit every other workspace, then return to Machine through the same
    // animated path the top bar and View menu use.
    NSArray<NSNumber *> *others = @[@2, @3, @4, @1, @2, @1, @3, @4, @1];
    for (NSNumber *tabNumber in others) {
        NSInteger tab = tabNumber.integerValue;
        [root setSelectedTab:tab animated:YES];
        BMAppPump(0.05);
        if (tab != 1) {
            XCTAssertTrue(mv.hidden, @"Machine workspace hides while another workspace is shown");
            NSView *otherView = [root workspaceForTab:tab].view;
            XCTAssertTrue(otherView.superview == root.workspaceContainer);
            XCTAssertFalse(otherView.hidden);
            XCTAssertGreaterThanOrEqual(otherView.alphaValue, 0.0);
            XCTAssertTrue(mv.superview == root.workspaceContainer, @"Other tabs must not re-order or detach the 3D host");
            XCTAssertTrue(mv.layer == hostLayer);
            XCTAssertTrue(card.layer == cardLayer);
            XCTAssertTrue(sceneView.superview == card);
        }
        [root setSelectedTab:0 animated:YES];
        BMAppPump(0.05);
        XCTAssertEqual(root.selectedTab, 0);
        XCTAssertTrue(machine.active);
        XCTAssertEqualWithAccuracy(mv.alphaValue, 1.0, 1e-9, @"Animated switch to Machine must leave alpha untouched");
        XCTAssertFalse(mv.hidden);
        XCTAssertTrue(mv.superview == root.workspaceContainer);
        XCTAssertTrue(root.machineVC == machine, @"The Machine workspace is reused");
        XCTAssertTrue(mv.layer == hostLayer, @"The SceneKit host layer must not be rebuilt");
        XCTAssertTrue(card.layer == cardLayer, @"The card layer hosting the SCNView must stay stable");
        XCTAssertTrue(sceneView.superview == card);
        XCTAssertFalse(sceneView.hidden);
    }

    // Only the selected workspace is visible, so an older workspace can never
    // be covered by a later-created sibling.
    for (NSView *sub in root.workspaceContainer.subviews) {
        XCTAssertEqual(sub.hidden, sub != mv, @"Only the Machine workspace may be visible");
    }

    // A screenshot-export snapshot stays in place while the workspace is refreshed.
    [machine prepareSnapshotForExport];
    XCTAssertTrue(sceneView.hidden);
    [machine setActive:NO];
    [machine setActive:YES];
    XCTAssertTrue(sceneView.hidden, @"Export snapshots must not be replaced by the live scene view");
    XCTAssertNotNil([machine valueForKey:@"snapshotView"]);

    window.releasedWhenClosed = NO;
    [window close];
    BMTestRestoreState(snap);
}

@end
