#import "BMRootViewController.h"
#import "BMUIKit.h"
#import "BMTheme.h"
#import "BMAccessibility.h"
#import "BMTopBarView.h"
#import "BMStatusStripView.h"
#import "BMSidebarView.h"
#import "BMConsoleView.h"
#import "BMRunLogView.h"
#import "BMMicroscopeView.h"
#import "BMToastView.h"
#import "BMMachineViewController.h"
#import "BMInspectionViewController.h"
#import "BMCryostatViewController.h"
#import "BMRecipesViewController.h"
#import "BMAboutPanelController.h"
#import "BMHelpWindowController.h"
#import "BMStore.h"
#import "BMControls.h"
#import <QuartzCore/QuartzCore.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <math.h>

static const CGFloat BMContentTop = 56.0;
static const CGFloat BMStatusH = 28.0;
static const CGFloat BMSidebarW = 248.0;
static const CGFloat BMConsoleW = 372.0;
static const CGFloat BMRunLogH = 176.0;
static const CGFloat BMWorkspaceW = 820.0;
static const CGFloat BMWorkspaceH = 816.0;

@interface BMRootView : BMFlippedView
@property (nonatomic, weak, nullable) id actionTarget;
@end

@implementation BMRootView
- (BOOL)acceptsFirstResponder { return YES; }
- (void)mouseDown:(NSEvent *)event {
    [self.window makeFirstResponder:self];
}
- (id)supplementalTargetForAction:(SEL)action sender:(id)sender {
    if ([self.actionTarget respondsToSelector:action]) return self.actionTarget;
    return [super supplementalTargetForAction:action sender:sender];
}
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMFillGradient(b, @[[BMTheme colorWithHex:@"0B0E12"], [BMTheme colorWithHex:@"07090C"]], -90);
    BMDrawGlow(NSMakePoint(NSMidX(b), NSMidY(b)), MAX(NSWidth(b), NSHeight(b)) * 0.7, [BMTheme colorWithHex:@"1A2330"], 0.18);
}
@end

#pragma mark - Net filmstrip (focus mode)

@interface BMNetFilmstripView : BMFlippedView
@property (nonatomic, weak, nullable) BMSimulationEngine *engine;
@property (nonatomic, copy, nullable) void (^onSelectNet)(NSInteger index);
@end

@implementation BMNetFilmstripView
- (BOOL)isFlipped { return YES; }
- (void)mouseDown:(NSEvent *)event {
    BMSession *session = self.engine.session;
    if (!session.sample) return;
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    NSInteger n = (NSInteger)session.sample.nets.count;
    for (NSInteger i = 0; i < n; i++) {
        NSRect r = NSMakeRect(10 + i * 46.0, 20, 42, 28);
        if (NSPointInRect(p, r)) {
            if (self.onSelectNet) self.onSelectNet(i);
            return;
        }
    }
}
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMFillRoundedRect(b, 10, [[BMTheme colorWithHex:@"080B0F"] colorWithAlphaComponent:0.86], [[NSColor whiteColor] colorWithAlphaComponent:0.12], 1.0);
    BMSession *session = self.engine.session;
    if (!session.sample) return;
    BOOL freeform = session.sample.freeform;
    NSInteger n = (NSInteger)session.sample.nets.count;
    NSString *header = freeform ? @"CONTACTS · CLICK TO SELECT" : @"NETS · CLICK TO SELECT";
    BMDrawTrackingText(header, NSMakeRect(0, 5, NSWidth(b), 10), [BMTheme labelFont:7.5], [[BMTheme textDim] colorWithAlphaComponent:0.85], 1.1, NSTextAlignmentCenter);
    if (freeform && n == 0) {
        BMDrawText(@"Press P to place a contact", NSMakeRect(8, 21, NSWidth(b) - 16, 24), [BMTheme monoFont:9 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentCenter);
        return;
    }
    NSInteger selected = self.engine.selectedNetIndex;
    for (NSInteger i = 0; i < n; i++) {
        BMNet *net = session.sample.nets[(NSUInteger)i];
        NSRect r = NSMakeRect(10 + i * 46.0, 20, 42, 28);
        BOOL sel = (i == selected);
        NSColor *fill, *stroke, *text;
        if (sel) {
            fill = [[BMTheme amber] colorWithAlphaComponent:0.24];
            stroke = [[BMTheme amber] colorWithAlphaComponent:0.9];
            text = [BMTheme amber];
        } else if (net.closed) {
            fill = [[BMTheme green] colorWithAlphaComponent:0.13];
            stroke = [[BMTheme green] colorWithAlphaComponent:0.42];
            text = [BMTheme text];
        } else {
            fill = [[NSColor whiteColor] colorWithAlphaComponent:0.045];
            stroke = [[NSColor whiteColor] colorWithAlphaComponent:0.12];
            text = [BMTheme textDim];
        }
        BMFillRoundedRect(r, 6, fill, stroke, sel ? 1.2 : 0.8);
        NSString *label = net.label;
        NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
        ps.lineBreakMode = NSLineBreakByTruncatingTail;
        ps.alignment = NSTextAlignmentCenter;
        NSDictionary *attrs = @{NSFontAttributeName: [BMTheme monoFont:7.5 weight:NSFontWeightSemibold],
                                NSForegroundColorAttributeName: text, NSParagraphStyleAttributeName: ps};
        [label drawWithRect:NSMakeRect(NSMinX(r) + 2, NSMinY(r) + 7, NSWidth(r) - 4, 14)
                    options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingTruncatesLastVisibleLine attributes:attrs];
    }
}

#pragma mark - Accessibility

- (BOOL)isAccessibilityElement { return NO; }

- (NSArray *)accessibilityChildren {
    NSMutableArray *children = [NSMutableArray array];
    BMSession *session = self.engine.session;
    if (!session.sample) { return BMAccessibilityCacheChildren(self, children); }
    NSArray<BMNet *> *nets = session.sample.nets;
    if (session.sample.freeform && nets.count == 0) {
        [children addObject:BMMakeAXStaticText(@"Press P to place a contact", @"filmstrip.empty", BMScreenRectFromViewRect(self, NSMakeRect(8, 21, NSWidth(self.bounds) - 16, 24)))];
        return BMAccessibilityCacheChildren(self, children);
    }
    NSInteger selected = self.engine.selectedNetIndex;
    for (NSInteger i = 0; i < (NSInteger)nets.count; i++) {
        BMNet *net = nets[(NSUInteger)i];
        NSRect r = NSMakeRect(10 + i * 46.0, 20, 42, 28);
        BMAccessibilityElement *el = BMMakeAXButton(net.label, [NSString stringWithFormat:@"filmstrip.net.%ld", (long)i], BMScreenRectFromViewRect(self, r), ^BOOL{
            if (self.onSelectNet) { self.onSelectNet(i); return YES; }
            return NO;
        });
        NSMutableString *val = [NSMutableString stringWithString:net.closed ? @"Closed" : @"Open"];
        if (i == selected) [val appendString:@" · Selected"];
        el.bmValue = val;
        [children addObject:el];
    }
    return BMAccessibilityCacheChildren(self, children);
}

- (id)accessibilityHitTest:(NSPoint)point {
    id hit = BMAccessibilityVirtualHitTest(self, point);
    if (hit) return hit;
    return [super accessibilityHitTest:point];
}
@end

#pragma mark - Root view controller

@interface BMRootViewController () <BMSimulationEngineDelegate, NSMenuItemValidation>
@property (nonatomic, strong, readwrite) BMSimulationEngine *engine;
@property (nonatomic, assign, readwrite) BOOL screenshotMode;
@property (nonatomic, strong) BMTopBarView *topBar;
@property (nonatomic, strong) BMStatusStripView *statusStrip;
@property (nonatomic, strong) NSScrollView *sidebarScroll;
@property (nonatomic, strong) BMSidebarView *sidebar;
@property (nonatomic, strong) NSScrollView *consoleScroll;
@property (nonatomic, strong) BMConsoleView *console;
@property (nonatomic, strong) BMFlippedView *centerContainer;
@property (nonatomic, strong) BMCardClipView *microscopeCard;
@property (nonatomic, strong) BMMicroscopeView *microscope;
@property (nonatomic, strong) BMRunLogView *runLog;
@property (nonatomic, strong) NSScrollView *workspaceScroll;
@property (nonatomic, strong) BMFlippedView *workspaceContainer;
@property (nonatomic, strong) BMFlippedView *focusContainer;
@property (nonatomic, strong) BMMicroscopeView *focusMicroscope;
@property (nonatomic, strong) BMNetFilmstripView *filmstrip;
@property (nonatomic, strong) BMToastView *toast;
@property (nonatomic, assign) CGFloat toastWidth;
@property (nonatomic, copy) NSString *lastChromeSignature;
@property (nonatomic, strong, nullable) NSTimer *timer;
@property (nonatomic, assign) NSTimeInterval lastTickTime;
@property (nonatomic, assign) BOOL spaceHolding;
@property (nonatomic, strong, nullable) id keyDownMonitor;
@property (nonatomic, strong, nullable) id keyUpMonitor;
@property (nonatomic, strong, nullable) BMMachineViewController *machineVC;
@property (nonatomic, strong, nullable) BMInspectionViewController *inspectionVC;
@property (nonatomic, strong, nullable) BMCryostatViewController *cryostatVC;
@property (nonatomic, strong, nullable) BMRecipesViewController *recipesVC;
- (NSViewController *)workspaceForTab:(NSInteger)tab;
- (IBAction)showInspection:(id)sender;
- (IBAction)showShortcuts:(id)sender;
- (IBAction)showHelp:(id)sender;
- (void)showInfoTitle:(NSString *)title text:(NSString *)text;
- (void)setFreeformTool:(BMFreeformTool)tool;
- (void)resetFreeformTools;
- (void)wireFreeformCallbacksForMicroscope:(BMMicroscopeView *)microscope;
- (BOOL)freeformInputActive;
@end

@implementation BMRootViewController

- (instancetype)initWithScreenshotMode:(BOOL)screenshotMode {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _screenshotMode = screenshotMode;
        _selectedTab = 1;
        _focusMode = NO;
        _logVisible = YES;
        _lastChromeSignature = @"";
        BMRootView *root = [[BMRootView alloc] initWithFrame:NSMakeRect(0, 0, 1440, 900)];
        root.actionTarget = self;
        self.view = root;
        [self buildUI];
        _engine = [[BMSimulationEngine alloc] initWithSession:nil];
        _engine.delegate = self;
        _engine.screenshotMode = screenshotMode;
        [self bindEngine];
        [self layoutContent];
        [self refreshAll];
        [self installTimer];
    }
    return self;
}

- (void)dealloc {
    [self.timer invalidate];
    if (self.keyDownMonitor) [NSEvent removeMonitor:self.keyDownMonitor];
    if (self.keyUpMonitor) [NSEvent removeMonitor:self.keyUpMonitor];
}

- (void)buildUI {
    __weak BMRootViewController *ws = self;

    _topBar = [[BMTopBarView alloc] initWithFrame:NSMakeRect(0, 0, 1440, 56)];
    _topBar.autoresizingMask = NSViewWidthSizable;
    _topBar.screenshotMode = self.screenshotMode;
    _topBar.onSelectTab = ^(NSInteger tab) { [ws setSelectedTab:tab animated:YES]; };
    _topBar.onFocus = ^{ [ws toggleFocusMode]; };
    _topBar.onPreferences = ^{ [BMPreferencesWindowController showPreferences]; };
    _topBar.onHelp = ^{ [ws showHelp:nil]; };
    [self.view addSubview:_topBar];

    _statusStrip = [[BMStatusStripView alloc] initWithFrame:NSMakeRect(0, 872, 1440, 28)];
    _statusStrip.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
    [self.view addSubview:_statusStrip];

    _sidebar = [[BMSidebarView alloc] initWithFrame:NSMakeRect(0, 0, BMSidebarW, 806)];
    _sidebar.autoresizingMask = NSViewWidthSizable;
    _sidebarScroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 56, BMSidebarW, 816)];
    _sidebarScroll.drawsBackground = NO;
    _sidebarScroll.hasVerticalScroller = YES;
    _sidebarScroll.autohidesScrollers = YES;
    _sidebarScroll.borderType = NSNoBorder;
    _sidebarScroll.documentView = _sidebar;
    _sidebarScroll.autoresizingMask = NSViewHeightSizable;
    [self.view addSubview:_sidebarScroll];

    _console = [[BMConsoleView alloc] initWithFrame:NSMakeRect(0, 0, BMConsoleW, 796)];
    _console.autoresizingMask = NSViewWidthSizable;
    _consoleScroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(1068, 56, BMConsoleW, 816)];
    _consoleScroll.drawsBackground = NO;
    _consoleScroll.hasVerticalScroller = YES;
    _consoleScroll.autohidesScrollers = YES;
    _consoleScroll.borderType = NSNoBorder;
    _consoleScroll.documentView = _console;
    _consoleScroll.autoresizingMask = NSViewHeightSizable | NSViewMinXMargin;
    [self.view addSubview:_consoleScroll];

    _centerContainer = [[BMFlippedView alloc] initWithFrame:NSMakeRect(248, 56, 820, 816)];
    _centerContainer.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    _centerContainer.wantsLayer = YES;
    _centerContainer.layer.masksToBounds = YES;
    [self.view addSubview:_centerContainer];

    _microscopeCard = [[BMCardClipView alloc] initWithFrame:NSMakeRect(12, 12, 796, 608)];
    _microscopeCard.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    _microscope = [[BMMicroscopeView alloc] initWithFrame:_microscopeCard.bounds];
    _microscope.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [_microscopeCard addSubview:_microscope];
    [_centerContainer addSubview:_microscopeCard];

    _runLog = [[BMRunLogView alloc] initWithFrame:NSMakeRect(12, 628, 796, BMRunLogH)];
    _runLog.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
    [_centerContainer addSubview:_runLog];

    _workspaceContainer = [[BMFlippedView alloc] initWithFrame:NSMakeRect(0, 0, BMWorkspaceW, BMWorkspaceH)];
    _workspaceScroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(248, 56, 820, 816)];
    _workspaceScroll.drawsBackground = NO;
    _workspaceScroll.hasVerticalScroller = YES;
    _workspaceScroll.hasHorizontalScroller = YES;
    _workspaceScroll.autohidesScrollers = YES;
    _workspaceScroll.borderType = NSNoBorder;
    _workspaceScroll.documentView = _workspaceContainer;
    _workspaceScroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    _workspaceScroll.hidden = YES;
    [self.view addSubview:_workspaceScroll];

    _focusContainer = [[BMFlippedView alloc] initWithFrame:NSMakeRect(0, 56, 1440, 844)];
    _focusContainer.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    _focusContainer.wantsLayer = YES;
    _focusContainer.layer.masksToBounds = YES;
    _focusContainer.hidden = YES;
    _focusMicroscope = [[BMMicroscopeView alloc] initWithFrame:_focusContainer.bounds];
    _focusMicroscope.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    _focusMicroscope.zoom = 90.0;
    _focusMicroscope.showHUD = YES;
    [self wireFreeformCallbacksForMicroscope:_microscope];
    [self wireFreeformCallbacksForMicroscope:_focusMicroscope];
    [_focusContainer addSubview:_focusMicroscope];
    _filmstrip = [[BMNetFilmstripView alloc] initWithFrame:NSMakeRect(400, 776, 572, 56)];
    _filmstrip.onSelectNet = ^(NSInteger index) {
        BMRootViewController *s = ws;
        if (!s) return;
        [s.engine selectNetAtIndex:index];
        [s.filmstrip setNeedsDisplay:YES];
        [s refreshAll];
    };
    [_focusContainer addSubview:_filmstrip];
    [self.view addSubview:_focusContainer];

    _toast = [[BMToastView alloc] initWithFrame:NSMakeRect(500, 800, 360, 36)];
    [self.view addSubview:_toast];

    // Sidebar callbacks
    _sidebar.onRequestSample = ^(BMSample *sample) {
        BMRootViewController *s = ws; if (!s) return;
        BMSimulationEngine *e = s.engine;
        if (e.bonding) { [s showToast:@"Bond sequence in progress"]; return; }
        if (!e.powerOn) { [s showToast:@"Power is off — press POWER or ⌘P first"]; return; }
        if (e.estop) { [s showToast:@"Emergency stop engaged"]; return; }
        if (e.state == BMMachineStateBoot) { [s showToast:@"Self-test in progress"]; return; }
        if (e.sampleLoaded) {
            if ([e.session.sample.identifier isEqualToString:sample.identifier]) {
                [s showToast:[NSString stringWithFormat:@"%@ is already on the stage", sample.identifier]]; return;
            }
            [s confirmTitle:[NSString stringWithFormat:@"Replace %@ with %@?", e.session.sample.identifier, sample.identifier]
                    message:@"The current die and its bond log will be removed from the stage."
                actionTitle:@"Replace Sample" block:^{ [s loadSampleFromSidebar:sample]; }];
        } else {
            [s loadSampleFromSidebar:sample];
        }
    };
    _sidebar.onUnloadSample = ^{
        BMRootViewController *s = ws; if (!s) return;
        BMSimulationEngine *e = s.engine;
        if (!e.sampleLoaded) return;
        [s confirmTitle:@"Unload sample?" message:@"Vacuum will be released and the current die returned to the sample rail."
            actionTitle:@"Unload" block:^{
                [s.engine unloadSample];
                [s resetWorkspaceStateForNewSample];
                [s refreshAll];
                [s showToast:@"Sample unloaded · vacuum released"];
            }];
    };
    _sidebar.onNewSession = ^{ [ws startNewSession]; };
    _sidebar.onLoadDemo = ^{ [ws loadDemoLot]; };

    _runLog.onSelectEntry = ^(BMLogEntry *entry) {
        BMRootViewController *s = ws; if (!s || entry.netLabel.length == 0) return;
        BMSession *session = s.engine.session;
        NSInteger netIdx = [session.sample.nets indexOfObjectPassingTest:^BOOL(BMNet *obj, NSUInteger idx, BOOL *stop) {
            return [obj.label isEqualToString:entry.netLabel];
        }];
        if (netIdx == NSNotFound) return;
        [s showInspection:nil];
        NSInteger bondIdx = NSNotFound;
        for (NSInteger i = (NSInteger)session.bonds.count - 1; i >= 0; i--) {
            if (session.bonds[(NSUInteger)i].netIndex == netIdx) { bondIdx = i; break; }
        }
        if (bondIdx != NSNotFound) [s.inspectionVC selectBondAtIndex:bondIdx];
    };
}

- (void)bindEngine {
    self.sidebar.engine = self.engine;
    self.console.engine = self.engine;
    self.runLog.engine = self.engine;
    self.microscope.engine = self.engine;
    self.focusMicroscope.engine = self.engine;
    self.filmstrip.engine = self.engine;
    self.statusStrip.engine = self.engine;
    __weak BMRootViewController *ws = self;
    self.console.onRecipeChanged = ^{
        BMRootViewController *s = ws; if (!s) return;
        s.lastChromeSignature = nil;
        [s refreshAll];
    };
    self.console.onToast = ^(NSString *message) { [ws showToast:message]; };
}

- (void)viewDidAppear {
    [super viewDidAppear];
    if (self.hostWindow) [self.hostWindow makeFirstResponder:self.view];
    [self installKeyMonitors];
}

- (void)installTimer {
    self.lastTickTime = CACurrentMediaTime();
    self.timer = [NSTimer timerWithTimeInterval:1.0 / 60.0 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:self.timer forMode:NSRunLoopCommonModes];
}

- (void)installKeyMonitors {
    if (self.keyDownMonitor || self.keyUpMonitor) return;
    __weak BMRootViewController *ws = self;
    self.keyDownMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent * _Nullable(NSEvent *event) {
        BMRootViewController *s = ws; if (!s) return event;
        if (s.hostWindow && event.window && event.window != s.hostWindow) return event;
        return [s handleKeyDown:event];
    }];
    self.keyUpMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyUp handler:^NSEvent * _Nullable(NSEvent *event) {
        BMRootViewController *s = ws; if (!s) return event;
        if (event.keyCode == 49 && s.spaceHolding) {
            s.spaceHolding = NO;
            [s.engine endBondHold];
            return nil;
        }
        return event;
    }];
}

- (BOOL)freeformInputActive {
    return (self.focusMode || self.selectedTab == 1) && [self.microscope isFreeformActive];
}

- (void)setFreeformTool:(BMFreeformTool)tool {
    if (self.microscope.freeformTool != tool) self.microscope.freeformTool = tool;
    if (self.focusMicroscope.freeformTool != tool) self.focusMicroscope.freeformTool = tool;
}

- (void)resetFreeformTools {
    self.microscope.freeformTool = BMFreeformToolSelect;
    self.focusMicroscope.freeformTool = BMFreeformToolSelect;
}

- (void)wireFreeformCallbacksForMicroscope:(BMMicroscopeView *)microscope {
    __weak BMRootViewController *ws = self;
    microscope.onFreeformMessage = ^(NSString *message) {
        [ws showToast:message];
    };
    microscope.onFreeformToolChange = ^(BMFreeformTool tool) {
        BMRootViewController *s = ws; if (!s) return;
        if (s.microscope.freeformTool != tool) s.microscope.freeformTool = tool;
        if (s.focusMicroscope.freeformTool != tool) s.focusMicroscope.freeformTool = tool;
    };
}

- (void)removeSelectedFreeformContact {
    BMSimulationEngine *e = self.engine;
    BMSample *sample = e.session.sample;
    if (!sample.freeform) return;
    if (e.bonding) { [self showToast:@"Bond sequence in progress"]; return; }
    NSArray<BMNet *> *nets = sample.nets;
    NSInteger idx = e.selectedNetIndex;
    if (idx < 0 || idx >= (NSInteger)nets.count) {
        [self showToast:@"No contact selected"];
        return;
    }
    NSString *label = nets[(NSUInteger)idx].label;
    if ([e removeFreeformContactAtIndex:idx]) {
        [self showToast:[NSString stringWithFormat:@"%@ removed · switch to Place (P) to add another", label]];
    }
}

- (NSEvent *)handleKeyDown:(NSEvent *)event {
    NSEventModifierFlags mods = event.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask;
    if (mods & (NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagControl)) return event;
    id fr = self.view.window.firstResponder;
    if ([fr isKindOfClass:NSClassFromString(@"NSTextView")]) return event;
    if (event.keyCode == 49) { // Space
        if ([fr isKindOfClass:[BMKnob class]] || [fr isKindOfClass:[BMToggleSwitch class]] || [fr isKindOfClass:[BMRotarySwitch class]]) return event;
        if (event.isARepeat || self.spaceHolding) return nil;
        if (self.focusMode || self.selectedTab == 1) {
            if (self.engine.bonding) return nil;
            if ([self.engine beginBond]) {
                self.spaceHolding = YES;
            } else {
                [self showToast:[self.engine interlockReason]];
            }
        }
        return nil;
    }
    if ([self freeformInputActive]) {
        if (event.keyCode == 35) { [self setFreeformTool:BMFreeformToolPlace]; return nil; }   // P
        if (event.keyCode == 15) { [self setFreeformTool:BMFreeformToolRemove]; return nil; }  // R
        if (event.keyCode == 9) { [self setFreeformTool:BMFreeformToolSelect]; return nil; }   // V
        if (event.keyCode == 51 || event.keyCode == 117) { // Delete / Forward delete
            [self removeSelectedFreeformContact];
            return nil;
        }
    }
    if (event.keyCode == 53) { // Esc
        if (self.selectedTab == 0 && !self.focusMode && self.machineVC.selectedPartIndex >= 0) {
            [self.machineVC clearSelectedPart];
            return nil;
        }
        if ([self freeformInputActive] && self.microscope.freeformTool != BMFreeformToolSelect) {
            [self setFreeformTool:BMFreeformToolSelect];
            return nil;
        }
        if (self.focusMode) { [self toggleFocusMode]; return nil; }
        if (self.engine.bonding) { [self.engine abortBond]; return nil; }
        return event;
    }
    if (event.keyCode == 3) { // F
        if (self.selectedTab == 1 || self.focusMode) { [self toggleFocusMode]; return nil; }
    }
    return event;
}

#pragma mark - Layout

- (void)viewDidLayout {
    [super viewDidLayout];
    [self layoutContent];
}

- (void)layoutContent {
    NSRect b = self.view.bounds;
    CGFloat W = NSWidth(b), H = NSHeight(b);
    self.topBar.frame = NSMakeRect(0, 0, W, BMContentTop);
    self.statusStrip.frame = NSMakeRect(0, H - BMStatusH, W, BMStatusH);

    CGFloat contentY = BMContentTop;
    CGFloat contentH = MAX(120.0, H - BMContentTop - BMStatusH);
    self.sidebarScroll.frame = NSMakeRect(0, contentY, BMSidebarW, contentH);
    self.consoleScroll.frame = NSMakeRect(W - BMConsoleW, contentY, BMConsoleW, contentH);
    NSRect center = NSMakeRect(BMSidebarW, contentY, MAX(200.0, W - BMSidebarW - BMConsoleW), contentH);
    self.centerContainer.frame = center;
    self.workspaceScroll.frame = center;
    self.workspaceContainer.frame = NSMakeRect(0, 0, BMWorkspaceW, BMWorkspaceH);

    CGFloat cw = NSWidth(center), ch = NSHeight(center);
    if (self.logVisible) {
        self.runLog.hidden = NO;
        self.runLog.frame = NSMakeRect(12, ch - 12 - BMRunLogH, cw - 24, BMRunLogH);
        CGFloat cardH = MAX(160.0, ch - 12 - BMRunLogH - 8 - 12);
        self.microscopeCard.frame = NSMakeRect(12, 12, cw - 24, cardH);
    } else {
        self.runLog.hidden = YES;
        self.microscopeCard.frame = NSMakeRect(12, 12, cw - 24, MAX(160.0, ch - 24));
    }
    self.microscope.frame = self.microscopeCard.bounds;

    NSRect focus = NSMakeRect(0, BMContentTop, W, MAX(120.0, H - BMContentTop));
    self.focusContainer.frame = focus;
    self.focusMicroscope.frame = self.focusContainer.bounds;
    NSInteger netCount = self.engine.session.sample ? (NSInteger)self.engine.session.sample.nets.count : 12;
    CGFloat fsW = MAX(184.0, 46.0 * netCount + 20.0);
    CGFloat fsH = 56.0;
    self.filmstrip.frame = NSMakeRect(floor((NSWidth(focus) - fsW) / 2.0), NSHeight(focus) - 12.0 - fsH, fsW, fsH);

    if (self.toastWidth > 0 && !self.toast.hidden) {
        CGFloat ty = (self.focusMode ? H - 12.0 - 42.0 : H - BMStatusH - 10.0 - 36.0);
        self.toast.frame = NSMakeRect(floor((W - self.toastWidth) / 2.0), ty, self.toastWidth, 36);
    }
}

- (void)applyVisibility {
    BOOL focus = self.focusMode;
    self.focusContainer.hidden = !focus;
    self.statusStrip.hidden = focus;
    self.sidebarScroll.hidden = focus;
    self.consoleScroll.hidden = focus;
    if (focus) {
        self.centerContainer.hidden = YES;
        self.workspaceScroll.hidden = YES;
    } else if (self.selectedTab == 1) {
        self.centerContainer.hidden = NO;
        self.workspaceScroll.hidden = YES;
    } else {
        self.centerContainer.hidden = YES;
        self.workspaceScroll.hidden = NO;
    }
    // The workspace tabs share one container. Show only the selected
    // workspace; every other workspace stays hidden, so the selected view does
    // not need to be re-ordered on each relayout. Re-adding an already hosted
    // workspace used to move the live SceneKit layer around inside the layer
    // tree on every tab change and window relayout.
    NSView *selectedWorkspace = nil;
    if (self.selectedTab == 0) selectedWorkspace = self.machineVC.view;
    else if (self.selectedTab == 2) selectedWorkspace = self.inspectionVC.view;
    else if (self.selectedTab == 3) selectedWorkspace = self.cryostatVC.view;
    else if (self.selectedTab == 4) selectedWorkspace = self.recipesVC.view;
    for (NSView *sub in self.workspaceContainer.subviews) {
        if (selectedWorkspace != nil && sub != selectedWorkspace) sub.hidden = YES;
        else if (selectedWorkspace != nil) sub.hidden = NO;
    }
    if (selectedWorkspace && selectedWorkspace.superview != self.workspaceContainer) {
        [self.workspaceContainer addSubview:selectedWorkspace positioned:NSWindowAbove relativeTo:nil];
    }
    [self.machineVC setActive:(!focus && self.selectedTab == 0)];
    [self layoutContent];
}

- (void)relayout {
    [self applyVisibility];
    [self.view setNeedsLayout:YES];
    [self.view layoutSubtreeIfNeeded];
    [self layoutContent];
}

#pragma mark - Session lifecycle

- (void)resetWorkspaceStateForNewSample {
    self.lastChromeSignature = nil;
    if (self.inspectionVC) [self.inspectionVC resetSelection];
    if (self.cryostatVC) [self.cryostatVC resetForNewSession];
    if (self.recipesVC) [self.recipesVC refresh];
    if (self.machineVC) [self.machineVC refresh];
}

- (void)loadSampleFromSidebar:(BMSample *)sample {
    if ([self.engine loadSample:sample]) {
        [self resetFreeformTools];
        [self resetWorkspaceStateForNewSample];
        [self refreshAll];
        BMSample *loaded = self.engine.session.sample;
        if (loaded.freeform) {
            [self showToast:[NSString stringWithFormat:@"%@ loaded · press P or pick PLACE to add contacts", loaded.identifier]];
        } else {
            [self showToast:[NSString stringWithFormat:@"%@ loaded · heating to %.0f °C", sample.identifier, self.engine.stageTempSet]];
        }
    } else {
        [self showToast:[self.engine interlockReason]];
    }
}

- (void)loadDemoLot {
    if (self.engine.bonding) { [self showToast:@"Bond sequence in progress"]; return; }
    self.focusMode = NO;
    self.engine.focusMode = NO;
    [self.engine loadSession:[BMSampleLibrary demoSession]];
    [self resetFreeformTools];
    [self resetWorkspaceStateForNewSample];
    self.selectedTab = 1;
    [self relayout];
    [self refreshAll];
    if (!self.screenshotMode && self.hostWindow.isVisible) [self showToast:@"Demo lot loaded · SQ-01 · 9 of 12 nets closed"];
}

- (void)startNewSession {
    if (self.engine.bonding) { [self showToast:@"Bond sequence in progress"]; return; }
    BMSession *session = [BMSampleLibrary newSessionWithSample:[BMSampleLibrary demoSample] recipe:[BMRecipeLibrary defaultRecipe]];
    self.focusMode = NO;
    self.engine.focusMode = NO;
    [self.engine loadSession:session];
    [self resetFreeformTools];
    [self resetWorkspaceStateForNewSample];
    [self setSelectedTab:1 animated:NO];
    [self refreshAll];
    if (!self.screenshotMode) [self showToast:@"New session · power on, then load a sample"];
}

- (void)replaceSessionForScreenshot:(BMSession *)session {
    self.engine.screenshotMode = YES;
    [self.engine loadSession:session];
    [self resetFreeformTools];
    [self resetWorkspaceStateForNewSample];
    [self refreshAll];
    [self relayout];
}

- (void)setSelectedTab:(NSInteger)tab animated:(BOOL)animated {
    if (tab < 0 || tab > 4) return;
    if (tab != 1 && self.focusMode) {
        self.focusMode = NO;
        self.engine.focusMode = NO;
    }
    self.selectedTab = tab;
    if (tab != 1) [self workspaceForTab:tab];
    [self relayout];
    [self refreshAll];
    if (self.hostWindow) [self.hostWindow makeFirstResponder:self.view];
    // Cross-fade only the plain AppKit workspaces. The Machine workspace hosts
    // a live SceneKit view, and fading an ancestor's alphaValue implicitly
    // layer-backs the subtree and animates the SceneKit Metal backing layer
    // while SceneKit is starting to render, which can crash the 3D tab.
    if (animated && !self.screenshotMode && tab != 1 && tab != 0) {
        NSViewController *vc = [self workspaceForTab:tab];
        NSView *v = vc.view;
        v.alphaValue = 0.0;
        [NSAnimationContext runAnimationGroup:^(NSAnimationContext *ctx) { ctx.duration = 0.14; v.animator.alphaValue = 1.0; } completionHandler:nil];
    }
}

- (void)toggleFocusMode {
    if (self.selectedTab != 1) {
        self.selectedTab = 1;
        [self relayout];
    }
    self.focusMode = !self.focusMode;
    self.engine.focusMode = self.focusMode;
    if (self.focusMode) {
        self.focusMicroscope.zoom = 90.0;
        [self.focusMicroscope setNeedsDisplay:YES];
        [self.filmstrip setNeedsDisplay:YES];
    }
    [self relayout];
    [self refreshAll];
    if (self.hostWindow) [self.hostWindow makeFirstResponder:self.view];
}

- (void)tick:(NSTimer *)timer {
    NSTimeInterval now = CACurrentMediaTime();
    NSTimeInterval dt = now - self.lastTickTime;
    self.lastTickTime = now;
    if (dt < 0) dt = 0;
    if (dt > 0.1) dt = 0.1;
    if (!self.screenshotMode) [self.engine advanceBy:dt];
    [self refreshAll];
    [self.microscope tick:dt];
    [self.focusMicroscope tick:dt];
    if (self.machineVC && self.selectedTab == 0 && !self.focusMode) [self.machineVC tick:dt];
    if (self.inspectionVC && self.selectedTab == 2 && !self.focusMode) [self.inspectionVC tick:dt];
    if (self.cryostatVC && self.selectedTab == 3 && !self.focusMode) [self.cryostatVC tick:dt];
    [self.console tick];
}

#pragma mark - Refresh

- (NSString *)chromeSignature {
    BMSimulationEngine *e = self.engine;
    BMSession *s = e.session;
    BMRecipe *r = s.recipe;
    NSMutableString *sig = [NSMutableString stringWithCapacity:512];
    [sig appendFormat:@"tab=%ld focus=%d log=%d|", (long)self.selectedTab, self.focusMode, self.logVisible];
    [sig appendFormat:@"sess=%p loaded=%d demo=%d state=%ld power=%d vac=%d heat=%d lamp=%d pll=%d estop=%d faults=%ld|",
     (__bridge void *)s, e.sampleLoaded, s.demo, (long)e.state, e.powerOn, e.vacuumOn, e.heaterOn, e.lampOn, e.pllLocked, e.estop, (long)e.faults];
    [sig appendFormat:@"sel=%ld ord=%ld bonding=%d last=%p|", (long)e.selectedNetIndex, (long)e.currentOrdinal, e.bonding, (__bridge void *)e.lastBond];
    [sig appendFormat:@"bonds=%ld log=%ld closed=%ld temp=%.0f set=%.0f vac=%.1f|", (long)s.bonds.count, (long)s.log.count, (long)s.closedNetCount, round(e.stageTempActual), e.stageTempSet, round(e.vacuumInHg * 10.0) / 10.0];
    [sig appendFormat:@"nets=%ld|", (long)s.sample.nets.count];
    if (s.sample.freeform) {
        for (BMNet *net in s.sample.nets) {
            CGPoint pt = net.chipPad.stagePoint;
            [sig appendFormat:@"ff=%@:%.3f,%.3f,%d;", net.label, pt.x, pt.y, net.closed];
        }
        [sig appendFormat:@"|"];
    }
    [sig appendFormat:@"spool=%.1f tool=%.3f tail=%.1f assist=%d|", e.spoolRemainingPct, e.toolLifePct, e.wireTailMil, e.assistedStaging];
    if (r) {
        [sig appendFormat:@"r=%@|%@|%.0f|%.2f|%.0f|%.0f|%.2f|%.0f|%.0f|%.0f|%.1f|%.1f|%.1f|%.0f|%d|%.0f|%d|%@|%d|%d",
         r.identifier, r.name, r.wireDiameterUM, r.power1, r.time1, r.force1, r.power2, r.time2, r.force2, r.stageTempC,
         r.loopHeightMil, r.tailMil, r.pullbackPct, r.rampMS, r.rampEnabled, r.rampMS, r.highPower, r.stitchMode, r.stitchEnabled, r.builtIn];
    }
    [sig appendFormat:@"|exp=%d %.0f %.3f %ld %ld %ld %d|", e.cryostatRunning, e.cryostatProgress, e.cryostatTemperatureK, (long)e.cryostatRTemperatures.count, (long)e.experimentX.count, (long)e.experimentY.count, e.experimentComplete];
    return sig;
}

- (void)refreshAll {
    BMSimulationEngine *e = self.engine;
    NSString *clock = self.screenshotMode ? @"14:32:08" : BMFormatClock([NSDate date]);
    self.topBar.clockText = clock;
    self.topBar.operatorName = e.session.operatorName.length ? e.session.operatorName : @"LAB-OP";
    self.topBar.selectedTab = self.selectedTab;
    self.topBar.focusMode = self.focusMode;
    self.topBar.screenshotMode = self.screenshotMode;
    [self.topBar setNeedsDisplay:YES];
    self.statusStrip.engine = e;
    self.statusStrip.clockText = clock;
    self.statusStrip.guidedHints = [BMStore shared].guidedHints;
    [self.statusStrip setNeedsDisplay:YES];
    self.console.engine = e;
    [self.console setNeedsDisplay:YES];

    NSString *sig = [self chromeSignature];
    if (self.lastChromeSignature == nil || ![sig isEqualToString:self.lastChromeSignature]) {
        self.lastChromeSignature = sig;
        [self.sidebar refresh];
        [self.console refresh];
        [self.runLog refresh];
        if (self.inspectionVC) [self.inspectionVC refresh];
        if (self.recipesVC) [self.recipesVC refresh];
        if (self.machineVC && self.selectedTab == 0) [self.machineVC refresh];
        if (self.cryostatVC && self.selectedTab == 3) [self.cryostatVC refresh];
        [self.filmstrip setNeedsDisplay:YES];
        [self layoutContent];
    }
}

- (void)engineDidUpdate:(BMSimulationEngine *)engine {
    [self refreshAll];
}

- (void)showToast:(NSString *)message {
    if (message.length == 0) return;
    NSDictionary *attrs = @{NSFontAttributeName: [BMTheme textFont:11.5 weight:NSFontWeightMedium]};
    CGFloat tw = [message sizeWithAttributes:attrs].width + 56.0;
    self.toastWidth = [BMMachineLimits clamp:tw min:180.0 max:640.0];
    NSRect b = self.view.bounds;
    CGFloat H = NSHeight(b);
    CGFloat ty = (self.focusMode ? H - 12.0 - 42.0 : H - BMStatusH - 10.0 - 36.0);
    self.toast.frame = NSMakeRect(floor((NSWidth(b) - self.toastWidth) / 2.0), ty, self.toastWidth, 36);
    [self.toast showMessage:message duration:2.4];
    [self.view addSubview:self.toast positioned:NSWindowAbove relativeTo:nil];
}

#pragma mark - Workspaces

- (NSViewController *)workspaceForTab:(NSInteger)tab {
    __weak BMRootViewController *ws = self;
    if (tab == 0) {
        if (!self.machineVC) {
            self.machineVC = [[BMMachineViewController alloc] init];
            self.machineVC.engine = self.engine;
            self.machineVC.onToast = ^(NSString *m) { [ws showToast:m]; };
            [self addChildViewController:self.machineVC];
            self.machineVC.view.frame = NSMakeRect(0, 0, BMWorkspaceW, BMWorkspaceH);
            // Layer-back the SceneKit host up front so its layer hierarchy is
            // built now rather than lazily during the first tab transition.
            self.machineVC.view.wantsLayer = YES;
            [self.workspaceContainer addSubview:self.machineVC.view];
        }
        return self.machineVC;
    }
    if (tab == 2) {
        if (!self.inspectionVC) {
            self.inspectionVC = [[BMInspectionViewController alloc] init];
            self.inspectionVC.engine = self.engine;
            self.inspectionVC.onToast = ^(NSString *m) { [ws showToast:m]; };
            self.inspectionVC.onExportCSV = ^{ [ws exportBondLog:nil]; };
            [self addChildViewController:self.inspectionVC];
            self.inspectionVC.view.frame = NSMakeRect(0, 0, BMWorkspaceW, BMWorkspaceH);
            [self.workspaceContainer addSubview:self.inspectionVC.view];
        }
        return self.inspectionVC;
    }
    if (tab == 3) {
        if (!self.cryostatVC) {
            self.cryostatVC = [[BMCryostatViewController alloc] init];
            self.cryostatVC.engine = self.engine;
            self.cryostatVC.onToast = ^(NSString *m) { [ws showToast:m]; };
            self.cryostatVC.onReturnToBonder = ^{ [ws setSelectedTab:1 animated:YES]; };
            [self addChildViewController:self.cryostatVC];
            self.cryostatVC.view.frame = NSMakeRect(0, 0, BMWorkspaceW, BMWorkspaceH);
            [self.workspaceContainer addSubview:self.cryostatVC.view];
        }
        return self.cryostatVC;
    }
    if (tab == 4) {
        if (!self.recipesVC) {
            self.recipesVC = [[BMRecipesViewController alloc] init];
            self.recipesVC.engine = self.engine;
            self.recipesVC.onToast = ^(NSString *m) { [ws showToast:m]; };
            [self addChildViewController:self.recipesVC];
            self.recipesVC.view.frame = NSMakeRect(0, 0, BMWorkspaceW, BMWorkspaceH);
            [self.workspaceContainer addSubview:self.recipesVC.view];
        }
        return self.recipesVC;
    }
    return nil;
}

- (void)prepareMachineSnapshotForExport {
    [self workspaceForTab:0];
    self.machineVC.engine = self.engine;
    [self.machineVC setActive:YES];
    [self.machineVC refresh];
    [self.machineVC.view layoutSubtreeIfNeeded];
    [self.machineVC prepareSnapshotForExport];
}

- (void)inspectionSelectBondAtIndex:(NSInteger)index {
    [self workspaceForTab:2];
    self.inspectionVC.engine = self.engine;
    [self.inspectionVC refresh];
    [self.inspectionVC selectBondAtIndex:index];
}

- (void)recipesSelectRecipeWithIdentifier:(NSString *)identifier {
    [self workspaceForTab:4];
    self.recipesVC.engine = self.engine;
    [self.recipesVC refresh];
    [self.recipesVC selectRecipeWithIdentifier:identifier];
}

#pragma mark - Dialogs

- (void)confirmTitle:(NSString *)title message:(NSString *)message actionTitle:(NSString *)actionTitle block:(void (^)(void))block {
    if (self.screenshotMode) { if (block) block(); return; }
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = title;
    alert.informativeText = message;
    [alert addButtonWithTitle:actionTitle];
    [alert addButtonWithTitle:@"Cancel"];
    if (self.hostWindow) {
        [alert beginSheetModalForWindow:self.hostWindow completionHandler:^(NSModalResponse response) {
            if (response == NSAlertFirstButtonReturn && block) block();
        }];
    } else if ([alert runModal] == NSAlertFirstButtonReturn && block) {
        block();
    }
}

- (void)showInfoTitle:(NSString *)title text:(NSString *)text {
    if (self.screenshotMode) return;
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = title;
    alert.informativeText = text;
    [alert addButtonWithTitle:@"OK"];
    if (self.hostWindow) [alert beginSheetModalForWindow:self.hostWindow completionHandler:nil];
    else [alert runModal];
}

- (void)showShortcuts:(id)sender {
    NSString *text =
        @"Space — Hold to bond (release during descent to abort)\n"
        @"Esc — Abort bond · exit Focus Mode · return freeform tool to Select\n"
        @"F — Toggle Focus Mode (Bonder tab)\n"
        @"⌘1…⌘5 — Machine, Bonder, Inspection, Cryostat, Recipes\n"
        @"⌘⇧F — Focus Mode · ⌘L — Toggle run log\n"
        @"⌘P — Power key · ⌘⇧V — Vacuum · ⌘⇧H — Stage heater\n"
        @"⌘U — Ultrasonic test · ⌘. — Emergency stop\n"
        @"⇧⌘K — Clear fault · ⌘E — Export bond log\n"
        @"⌘N — New session · ⌘⇧D — Load demo lot · ⌘? — Open Help\n"
        @"Freeform chip (FF-01): P — Place · R — Remove · V — Select · Delete — Remove selected contact\n"
        @"Microscope: drag to pan · scroll or pinch to zoom · double-click to reset · click a pad to select its net";
    [self showInfoTitle:@"Keyboard Shortcuts" text:text];
}

- (void)showSimulationGuide:(id)sender {
    NSString *text =
        @"Bonding Machine simulates a 62.5 kHz ultrasonic wedge bonder for aluminium and gold wire on superconducting, III–V, silicon, calibration and freeform practice dies.\n\n"
        @"1. Power on (⌘P) and switch the vacuum pump on. Wait for the chuck to pass 20 inHg.\n"
        @"2. Load a die from the left rail. The stage heats to the recipe setpoint; wait for READY.\n"
        @"3. Hold Space (or the HOLD TO BOND lever) to place the chip bond, release, then hold again over the line pad. Stitch patterns add intermediate bonds.\n"
        @"4. Watch the live microscope: wedge force, ultrasonic power, time and stage temperature all shift bond quality and damage. Inspect bonds in the Inspection tab, where pull tests and 4-wire resistance are destructive.\n"
        @"5. Once every net is closed with no active faults and yield ≥ 90%, cool a superconducting die in the Cryostat and run the light–matter experiment.\n"
        @"6. Pick FF-01 Freeform practice to place your own contacts anywhere on a blank die (P to place, R to remove), bond them with the same hold-to-bond sequence, and remove contacts to rework them.\n\n"
        @"Open Help (⌘? or the ? button in the top bar) for the full guide. All physics, samples and logs are generated locally for demonstration and teaching. No hardware is controlled.";
    [self showInfoTitle:@"Simulation Guide" text:text];
}

- (void)showHelp:(id)sender {
    if (self.screenshotMode) return;
    [BMHelpWindowController showHelpWindow];
}

#pragma mark - CSV export

- (NSString *)csvField:(NSString *)field {
    NSString *s = field ?: @"";
    if ([s rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@",\"\n\r"]].location != NSNotFound) {
        return [NSString stringWithFormat:@"\"%@\"", [s stringByReplacingOccurrencesOfString:@"\"" withString:@"\"\""]];
    }
    return s;
}

- (void)exportBondLog:(id)sender {
    BMSession *session = self.engine.session;
    if (!session) { [self showToast:@"No session to export"]; return; }
    if (self.screenshotMode) return;
    NSISO8601DateFormatter *iso = [[NSISO8601DateFormatter alloc] init];
    NSMutableString *csv = [NSMutableString stringWithString:@"timestamp,net,ordinal,power_w,time_ms,force_g,temp_c,quality_pct,grade,strength_gf,resistance_mohm,pulled,break_mode,defect,stitch\n"];
    for (BMBond *b in session.bonds) {
        NSInteger ni = b.netIndex;
        BMNet *net = (ni >= 0 && ni < (NSInteger)session.sample.nets.count) ? session.sample.nets[(NSUInteger)ni] : nil;
        NSArray<NSString *> *cols = @[
            [iso stringFromDate:b.timestamp] ?: @"",
            net.label ?: @"—", [NSString stringWithFormat:@"%ld", (long)(b.ordinal + 1)],
            [NSString stringWithFormat:@"%.3f", b.power], [NSString stringWithFormat:@"%.1f", b.timeMS],
            [NSString stringWithFormat:@"%.1f", b.forceG], [NSString stringWithFormat:@"%.1f", b.temperatureC],
            [NSString stringWithFormat:@"%.1f", b.quality], [b gradeText],
            [NSString stringWithFormat:@"%.2f", b.strengthGF], [NSString stringWithFormat:@"%.2f", b.resistanceMOhm],
            b.pulled ? @"yes" : @"no", b.pulled ? [b breakModeText] : @"", b.defect ?: @"", b.stitch ? @"yes" : @"no"
        ];
        NSMutableArray<NSString *> *escaped = [NSMutableArray arrayWithCapacity:cols.count];
        for (NSString *c in cols) [escaped addObject:[self csvField:c]];
        [csv appendFormat:@"%@\n", [escaped componentsJoinedByString:@","]];
    }
    NSSavePanel *panel = [NSSavePanel savePanel];
    panel.title = @"Export Bond Log";
    panel.nameFieldStringValue = [NSString stringWithFormat:@"%@-bond-log.csv", session.sample.identifier ?: @"bonding"];
    panel.allowedContentTypes = @[UTTypeCommaSeparatedText];
    __weak BMRootViewController *ws = self;
    void (^finish)(NSModalResponse) = ^(NSModalResponse response) {
        BMRootViewController *s = ws; if (!s) return;
        if (response != NSModalResponseOK || !panel.URL) return;
        NSError *err = nil;
        BOOL ok = [csv writeToURL:panel.URL atomically:YES encoding:NSUTF8StringEncoding error:&err];
        if (ok) [s showToast:[NSString stringWithFormat:@"Exported %ld bonds · %@", (long)session.bonds.count, panel.URL.lastPathComponent]];
        else [s showToast:[NSString stringWithFormat:@"Export failed · %@", err.localizedDescription ?: @"unknown error"]];
    };
    if (self.hostWindow) [panel beginSheetModalForWindow:self.hostWindow completionHandler:finish];
    else finish([panel runModal]);
}

#pragma mark - Menu actions

- (IBAction)newSession:(id)sender { [self startNewSession]; }
- (IBAction)loadDemoLot:(id)sender { [self loadDemoLot]; }

- (IBAction)showMachine:(id)sender { [self setSelectedTab:0 animated:YES]; }
- (IBAction)showBonder:(id)sender {
    if (self.focusMode) { [self toggleFocusMode]; return; }
    [self setSelectedTab:1 animated:YES];
}
- (IBAction)showInspection:(id)sender { [self setSelectedTab:2 animated:YES]; }
- (IBAction)showCryostat:(id)sender { [self setSelectedTab:3 animated:YES]; }
- (IBAction)showRecipes:(id)sender { [self setSelectedTab:4 animated:YES]; }
- (IBAction)toggleFocusMode:(id)sender { [self toggleFocusMode]; }
- (IBAction)toggleLog:(id)sender {
    if (self.focusMode) return;
    self.logVisible = !self.logVisible;
    [self relayout];
    [self refreshAll];
}

- (IBAction)powerKey:(id)sender { [self.engine powerKey]; }
- (IBAction)toggleVacuum:(id)sender { [self.engine toggleVacuum]; }
- (IBAction)toggleHeater:(id)sender { [self.engine toggleHeater]; }
- (IBAction)ultrasonicTest:(id)sender {
    BMSimulationEngine *e = self.engine;
    if (!e.powerOn) { [self showToast:@"Power is off"]; return; }
    if (e.estop) { [self showToast:@"Emergency stop engaged"]; return; }
    if (e.bonding) { [self showToast:@"Bond sequence in progress"]; return; }
    [e runUltrasonicTest];
    [self showToast:@"Ultrasonic test · 62.5 kHz · 100 ms"];
}
- (IBAction)abortBond:(id)sender {
    if (self.engine.bonding) [self.engine abortBond];
    else [self showToast:@"No bond in progress"];
}
- (IBAction)emergencyStop:(id)sender {
    if (!self.engine.estop) { [self.engine emergencyStop]; [self showToast:@"EMERGENCY STOP · outputs disabled"]; }
}
- (IBAction)resetEstop:(id)sender {
    if (self.engine.estop) { [self.engine resetEmergencyStop]; [self showToast:@"E-stop reset · power off"]; }
}
- (IBAction)clearFault:(id)sender {
    BMSimulationEngine *e = self.engine;
    if (e.estop) { [self showToast:@"Release the E-stop first"]; return; }
    if (e.faults == BMFaultCodeNone && e.state != BMMachineStateFault) { [self showToast:@"No active fault"]; return; }
    [e clearFault];
}
- (IBAction)showAbout:(id)sender { [BMAboutPanelController showAboutPanel]; }
- (IBAction)showPreferences:(id)sender { [BMPreferencesWindowController showPreferences]; }

- (BOOL)validateMenuItem:(NSMenuItem *)menuItem {
    SEL a = menuItem.action;
    BMSimulationEngine *e = self.engine;
    if (a == @selector(showMachine:)) { menuItem.state = (self.selectedTab == 0 && !self.focusMode) ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
    if (a == @selector(showBonder:)) { menuItem.state = (self.selectedTab == 1) ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
    if (a == @selector(showInspection:)) { menuItem.state = (self.selectedTab == 2 && !self.focusMode) ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
    if (a == @selector(showCryostat:)) { menuItem.state = (self.selectedTab == 3 && !self.focusMode) ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
    if (a == @selector(showRecipes:)) { menuItem.state = (self.selectedTab == 4 && !self.focusMode) ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
    if (a == @selector(toggleFocusMode:)) { menuItem.title = self.focusMode ? @"Exit Focus Mode" : @"Focus Mode"; menuItem.state = self.focusMode ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
    if (a == @selector(toggleLog:)) { menuItem.title = self.logVisible ? @"Hide Run Log" : @"Show Run Log"; menuItem.state = self.logVisible ? NSControlStateValueOn : NSControlStateValueOff; return !self.focusMode; }
    if (a == @selector(newSession:) || a == @selector(loadDemoLot:)) return !e.bonding;
    if (a == @selector(exportBondLog:)) return e.session != nil && !e.bonding;
    if (a == @selector(powerKey:)) return !e.estop && !e.bonding;
    if (a == @selector(toggleVacuum:) || a == @selector(toggleHeater:)) return e.powerOn && !e.estop && !e.bonding;
    if (a == @selector(ultrasonicTest:)) return e.powerOn && !e.estop && !e.bonding;
    if (a == @selector(abortBond:)) return e.bonding;
    if (a == @selector(emergencyStop:)) return !e.estop;
    if (a == @selector(resetEstop:)) return e.estop;
    if (a == @selector(showHelp:)) return YES;
    if (a == @selector(showShortcuts:) || a == @selector(showSimulationGuide:)) return YES;
    if (a == @selector(clearFault:)) return !e.estop && (e.faults != BMFaultCodeNone || e.state == BMMachineStateFault);
    return YES;
}

@end
