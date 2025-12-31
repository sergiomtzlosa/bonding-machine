#import "BMCryostatViewController.h"
#import "BMTheme.h"
#import "BMUIKit.h"
#import "BMControls.h"
#import "BMRootViewController.h"
#import "BMAccessibility.h"
#import <math.h>

static const CGFloat kCryoW = 820.0, kCryoH = 816.0;

static NSRect BMCRect(NSRect r, CGFloat x, CGFloat y, CGFloat w, CGFloat h) {
    return NSMakeRect(r.origin.x + x, r.origin.y + y, w, h);
}

static NSString *BMCryoFormatTemp(CGFloat t) {
    if (t < 0.995) {
        CGFloat mk = t * 1000.0;
        if (mk < 10.0) return [NSString stringWithFormat:@"%.1f mK", mk];
        return [NSString stringWithFormat:@"%.0f mK", mk];
    }
    if (t < 10.0) return [NSString stringWithFormat:@"%.2f K", t];
    if (t < 100.0) return [NSString stringWithFormat:@"%.1f K", t];
    return [NSString stringWithFormat:@"%.0f K", t];
}

static NSArray<NSNumber *> *BMCryoBaseTemps(void) {
    return @[@0.010, @0.100, @1.500, @4.000];
}

static NSArray<NSString *> *BMCryoBaseTitles(void) {
    return @[@"10 mK", @"100 mK", @"1.5 K", @"4 K"];
}

@interface BMCryostatViewController ()
@property (nonatomic, assign) CGFloat revealProgress;
@property (nonatomic, copy) NSString *lastExperimentSignature;
@property (nonatomic, assign) CGFloat opticalPowerNW;
@property (nonatomic, assign) CGFloat biasMicroA;
@property (nonatomic, assign) NSInteger integrationIndex;
@property (nonatomic, strong) BMPlotView *rtPlot;
@property (nonatomic, strong) BMPlotView *experimentPlot;
@property (nonatomic, strong) BMPushButton *fastCoolButton;
@property (nonatomic, strong) BMPushButton *stopButton;
@property (nonatomic, strong) BMPushButton *runButton;
@property (nonatomic, strong) BMPushButton *returnButton;
@property (nonatomic, strong) BMKnob *opticalKnob;
@property (nonatomic, strong) BMKnob *biasKnob;
@property (nonatomic, strong) BMRotarySwitch *integrationRotary;
@property (nonatomic, strong) BMLEDDisplay *opticalDisplay;
@property (nonatomic, strong) BMLEDDisplay *biasDisplay;
@property (nonatomic, strong) BMLamp *baseLamp;
@property (nonatomic, strong) BMLamp *illuminationLamp;
- (void)drawWorkspace;
- (void)handleClickAtPoint:(NSPoint)p;
- (void)layoutSubviews;
- (NSArray<NSValue *> *)baseChipRects;
- (void)selectBaseTemperatureAtIndex:(NSInteger)index;
- (BOOL)gateReleased;
- (BOOL)gateAllNetsClosed;
- (BOOL)gateNoFaults;
- (BOOL)gateYield;
- (BOOL)gateSuperconducting;
- (NSString *)gateBlockReason;
@end

@interface BMCryostatView : BMFlippedView
@property (nonatomic, weak, nullable) BMCryostatViewController *controller;
@end

@implementation BMCryostatView
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    BMFillGradient(self.bounds, @[[BMTheme colorWithHex:@"0D1014"], [BMTheme colorWithHex:@"090B0E"]], -90);
    [self.controller drawWorkspace];
}
- (void)mouseDown:(NSEvent *)event {
    [self.window makeFirstResponder:self];
    [self.controller handleClickAtPoint:[self convertPoint:event.locationInWindow fromView:nil]];
}

#pragma mark - Accessibility

- (BOOL)isAccessibilityElement { return NO; }

- (NSArray *)accessibilityChildren {
    BMCryostatViewController *c = self.controller;
    NSMutableArray *children = [NSMutableArray arrayWithArray:BMAccessibilityRealChildren(self)];
    BMSimulationEngine *e = c.engine;
    BMSession *s = e.session;
    if (!e || !s) { return BMAccessibilityCacheChildren(self, children); }
    BMSample *sample = s.sample;
    BOOL sc = sample.superconducting;
    BOOL atBase = e.cryostatAtBase;
    BOOL running = e.cryostatRunning;
    BOOL complete = e.experimentComplete;
    BOOL gate = [c gateReleased];

    // Header
    NSString *state = @"IDLE";
    if (running) state = [NSString stringWithFormat:@"COOLING %.0f%%", e.cryostatProgress * 100.0];
    else if (atBase) state = @"AT BASE";
    else if (complete) state = @"MEASURED";
    NSString *sub = [NSString stringWithFormat:@"%@ · %@ · BASE %@ · %@", sample.identifier, [sample.kindText uppercaseString], [sample baseTemperatureText], state];
    [children addObject:BMMakeAXStaticTextLabeled(@"Cryostat", sub, @"cryostat.header", BMScreenRectFromViewRect(self, NSMakeRect(16, 35, 540, 16)))];

    // Cooldown card (12, 416, 224, 176)
    CGFloat t = sc ? e.cryostatTemperatureK : 300.0;
    [children addObject:BMMakeAXStaticTextLabeled(@"Cryostat temperature", BMCryoFormatTemp(t), @"cryostat.temperature", BMScreenRectFromViewRect(self, NSMakeRect(12 + 14, 416 + 28, 196, 38)))];
    NSString *stateText = @"STANDBY · 300 K";
    if (!sc) stateText = @"NOT SUPERCONDUCTING";
    else if (running) stateText = [NSString stringWithFormat:@"COOLING · %.0f%%", e.cryostatProgress * 100.0];
    else if (atBase) stateText = [NSString stringWithFormat:@"AT BASE · %@", [sample baseTemperatureText]];
    [children addObject:BMMakeAXStaticTextLabeled(@"Cooldown state", stateText, @"cryostat.cooldownState", BMScreenRectFromViewRect(self, NSMakeRect(12 + 14, 416 + 68, 196, 12)))];
    CGFloat prog = sc ? (atBase ? 1.0 : (running ? e.cryostatProgress : 0.0)) : 0.0;
    [children addObject:BMMakeAXStaticTextLabeled(@"Cooldown progress", [NSString stringWithFormat:@"%.0f%%", prog * 100.0], @"cryostat.progress", BMScreenRectFromViewRect(self, NSMakeRect(12 + 14, 416 + 86, 196, 8)))];
    [children addObject:BMMakeAXStaticTextLabeled(@"Cooldown target", [NSString stringWithFormat:@"TARGET %@ · Tc %.2f K", sc ? [sample baseTemperatureText] : @"—", sc ? sample.tcKelvin : 0.0], @"cryostat.target", BMScreenRectFromViewRect(self, NSMakeRect(12 + 14, 416 + 112, 196, 26)))];

    // Interlock card (12, 600, 224, 204)
    [children addObject:BMMakeAXStaticTextLabeled(@"Cryostat interlock", gate ? @"INTERLOCK RELEASED" : @"INTERLOCK LOCKED", @"cryostat.interlock", BMScreenRectFromViewRect(self, NSMakeRect(12 + 14, 600 + 132, 196, 12)))];
    NSString *detail;
    if (!gate) detail = [c gateBlockReason] ?: @"Interlock conditions not met";
    else if (atBase) detail = @"At base temperature · light–matter experiment ready.";
    else if (running) detail = [NSString stringWithFormat:@"Cooling · %.0f %% complete.", e.cryostatProgress * 100.0];
    else detail = @"All conditions met. Start cooldown to cool from 300 K.";
    [children addObject:BMMakeAXStaticTextLabeled(@"Interlock detail", detail, @"cryostat.interlockDetail", BMScreenRectFromViewRect(self, NSMakeRect(12 + 14, 600 + 148, 196, 36)))];
    NSArray<NSString *> *gateIds = @[@"cryostat.gate.nets", @"cryostat.gate.faults", @"cryostat.gate.yield", @"cryostat.gate.superconducting"];
    NSArray<NSString *> *gateNames = @[@"All nets closed", @"No active faults", @"Yield ≥ 90 %", @"Superconducting die"];
    NSArray<NSString *> *gateValues = @[
        [NSString stringWithFormat:@"%ld/%ld", (long)s.closedNetCount, (long)sample.nets.count],
        [c gateNoFaults] ? @"CLEAR" : @"FAULT",
        s.bonds.count > 0 ? [NSString stringWithFormat:@"%.1f %%", s.yieldPercent] : @"—",
        [c gateSuperconducting] ? @"YES" : @"NO"
    ];
    for (NSInteger i = 0; i < 4; i++) {
        [children addObject:BMMakeAXStaticTextLabeled(gateNames[(NSUInteger)i], gateValues[(NSUInteger)i], gateIds[(NSUInteger)i], BMScreenRectFromViewRect(self, NSMakeRect(12 + 14, 600 + 32 + i * 22.0, 196, 16)))];
    }

    // Experiment log card (246, 656, 336, 148)
    NSMutableArray<NSString *> *events = [NSMutableArray array];
    for (BMLogEntry *le in s.log) if (le.kind == BMLogKindExperiment) [events addObject:le.message ?: @""];
    NSString *logText = events.count ? [events componentsJoinedByString:@" | "] : @"No cryogenic events yet.";
    [children addObject:BMMakeAXStaticTextLabeled(@"Experiment log", logText, @"cryostat.log", BMScreenRectFromViewRect(self, NSMakeRect(246 + 14, 656 + 32, 336 - 28, 100)))];

    // Result card (592, 564, 216, 148)
    NSString *resultValue;
    if (!complete) {
        resultValue = sc ? @"AWAITING RUN — Cool to base temperature, then run the experiment to populate the result." : @"AWAITING RUN — This die is not superconducting; cryogenic photoresponse is unavailable.";
    } else {
        NSString *big = @"—", *cap = @"";
        if ([sample.identifier isEqualToString:@"SQ-01"]) { big = @"1.24 × 10⁴"; cap = @"Q factor · f₀ 6.720 GHz"; }
        else if ([sample.identifier isEqualToString:@"MK-02"]) { big = @"−2.4 × 10⁻⁴"; cap = @"Δf/f at 12 nW"; }
        else if ([sample.identifier isEqualToString:@"SN-03"]) { big = @"820 kcps"; cap = @"Count rate plateau"; }
        resultValue = [NSString stringWithFormat:@"%@ · %@ · %@", big, cap, e.experimentResultText ?: @""];
    }
    [children addObject:BMMakeAXStaticTextLabeled(@"Result", resultValue, @"cryostat.result", BMScreenRectFromViewRect(self, NSMakeRect(592 + 14, 564 + 32, 216 - 28, 100)))];

    // Run status card (592, 720, 216, 84)
    NSString *status = running ? [NSString stringWithFormat:@"Cooling · %.0f %%", e.cryostatProgress * 100.0]
                     : (atBase ? (complete ? @"Acquisition complete" : @"At base · idle") : @"Idle · 300 K");
    NSString *line2 = e.experimentStatus.length ? e.experimentStatus : @"Illumination off";
    double r0 = e.cryostatRValues.count > 0 ? e.cryostatRValues.firstObject.doubleValue * 1e6 : 0.0;
    NSString *line3 = e.cryostatRValues.count > 0
        ? [NSString stringWithFormat:@"R(10 mK) %.2f µΩ · %ld pts", r0, (long)e.cryostatRValues.count]
        : [NSString stringWithFormat:@"Integration %@ · bias %.1f µA", @[@"1 s", @"10 s", @"60 s", @"300 s"][MIN(MAX(c.integrationIndex, 0), 3)], c.biasMicroA];
    [children addObject:BMMakeAXStaticTextLabeled(@"Run status", [NSString stringWithFormat:@"%@ · %@ · %@", status, line2, line3], @"cryostat.runStatus", BMScreenRectFromViewRect(self, NSMakeRect(592 + 14, 720 + 28, 216 - 28, 52)))];

    // Base temperature chips (592, 64, 216, 492)
    NSArray<NSValue *> *chips = [c baseChipRects];
    NSArray<NSString *> *baseTitles = @[@"10 mK", @"100 mK", @"1.5 K", @"4 K"];
    NSArray<NSNumber *> *baseTemps = @[@0.010, @0.100, @1.500, @4.000];
    BOOL chipEnabled = sc && !running && !e.bonding;
    for (NSInteger i = 0; i < 4; i++) {
        BOOL selected = sc && fabs(sample.baseTempK - baseTemps[(NSUInteger)i].doubleValue) < 0.0005;
        NSInteger captured = i;
        BMAccessibilityElement *el = BMMakeAXButton([NSString stringWithFormat:@"Base temperature %@", baseTitles[(NSUInteger)i]],
                                                     [NSString stringWithFormat:@"cryostat.base.%ld", (long)i],
                                                     BMScreenRectFromViewRect(self, chips[(NSUInteger)i].rectValue), ^BOOL{
            [c selectBaseTemperatureAtIndex:captured];
            return YES;
        });
        el.bmEnabled = chipEnabled;
        el.bmValue = selected ? @"Selected" : (chipEnabled ? @"Available" : @"Unavailable");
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

@implementation BMCryostatViewController

- (instancetype)init {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _revealProgress = 1.0;
        _lastExperimentSignature = @"";
        _opticalPowerNW = 12.0;
        _biasMicroA = 8.0;
        _integrationIndex = 1;
    }
    return self;
}

- (void)loadView {
    BMCryostatView *v = [[BMCryostatView alloc] initWithFrame:NSMakeRect(0, 0, kCryoW, kCryoH)];
    v.controller = self;
    v.autoresizingMask = NSViewNotSizable;
    self.view = v;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    __weak BMCryostatViewController *ws = self;

    self.rtPlot = [[BMPlotView alloc] initWithFrame:NSMakeRect(246, 64, 336, 286)];
    self.rtPlot.title = @"Resistance vs temperature";
    self.rtPlot.xLabel = @"Temperature (K)";
    self.rtPlot.yLabel = @"R (Ω)";
    self.rtPlot.legend1 = @"R(T)";
    self.rtPlot.legend2 = @"Rn";
    self.rtPlot.xLog = YES;
    self.rtPlot.yLog = YES;
    self.rtPlot.showFill = NO;
    self.rtPlot.color1 = [BMTheme cyan];
    self.rtPlot.color2 = [BMTheme amber];
    self.rtPlot.emptyText = @"Start cooldown to record R(T)";
    [self.view addSubview:self.rtPlot];

    self.experimentPlot = [[BMPlotView alloc] initWithFrame:NSMakeRect(246, 358, 336, 290)];
    self.experimentPlot.title = @"Light–matter experiment";
    self.experimentPlot.legend1 = @"";
    self.experimentPlot.legend2 = @"";
    self.experimentPlot.color1 = [BMTheme cyan];
    self.experimentPlot.color2 = [BMTheme amber];
    self.experimentPlot.showFill = NO;
    self.experimentPlot.emptyText = @"Cool to base and run the experiment";
    [self.view addSubview:self.experimentPlot];

    self.fastCoolButton = [[BMPushButton alloc] initWithTitle:@"FAST COOL" style:BMPushButtonStylePrimary];
    self.fastCoolButton.toolTip = @"Start the cooldown and skip directly to base temperature";
    self.fastCoolButton.onPress = ^{
        BMCryostatViewController *s = ws; if (!s) return;
        BMSimulationEngine *e = s.engine;
        if (!e) return;
        if (e.cryostatAtBase) { if (s.onToast) s.onToast(@"Cryostat already at base temperature"); return; }
        if (!e.cryostatRunning) {
            if (![e startCooldown]) {
                if (s.onToast) s.onToast([s gateBlockReason] ?: @"Cooldown interlock not satisfied");
                [s refresh];
                return;
            }
        }
        [e fastCool];
        if (s.onToast) s.onToast([NSString stringWithFormat:@"Cooldown complete · %@", [s.engine.session.sample baseTemperatureText]]);
        [s refresh];
    };
    [self.view addSubview:self.fastCoolButton];

    self.stopButton = [[BMPushButton alloc] initWithTitle:@"STOP COOLING" style:BMPushButtonStyleDark];
    self.stopButton.toolTip = @"Abort the cooldown and return the stage to READY";
    self.stopButton.onPress = ^{
        BMCryostatViewController *s = ws; if (!s) return;
        [s.engine stopCooldown];
        if (s.onToast) s.onToast(@"Cooldown aborted");
        [s refresh];
    };
    [self.view addSubview:self.stopButton];

    self.returnButton = [[BMPushButton alloc] initWithTitle:@"RETURN TO BONDER" style:BMPushButtonStyleDark];
    self.returnButton.toolTip = @"Go back to the Bonder workspace";
    self.returnButton.onPress = ^{
        BMCryostatViewController *s = ws; if (!s) return;
        if (s.onReturnToBonder) s.onReturnToBonder();
    };
    [self.view addSubview:self.returnButton];

    self.opticalKnob = [[BMKnob alloc] initWithFrame:NSMakeRect(604, 212, 48, 48)];
    self.opticalKnob.minValue = 1.0; self.opticalKnob.maxValue = 100.0; self.opticalKnob.step = 1.0;
    self.opticalKnob.defaultValue = 12.0; self.opticalKnob.value = 12.0;
    self.opticalKnob.accent = [BMTheme cyan];
    self.opticalKnob.toolTip = @"1550 nm optical excitation power (1–100 nW)";
    self.opticalKnob.onChange = ^(CGFloat value) {
        BMCryostatViewController *s = ws; if (!s) return;
        s.opticalPowerNW = value;
        [s refresh];
    };
    [self.view addSubview:self.opticalKnob];

    self.opticalDisplay = [[BMLEDDisplay alloc] initWithDigits:3 unit:@"nW" accent:[BMTheme cyan]];
    self.opticalDisplay.frame = NSMakeRect(660, 220, 104, 28);
    [self.view addSubview:self.opticalDisplay];

    self.biasKnob = [[BMKnob alloc] initWithFrame:NSMakeRect(604, 294, 48, 48)];
    self.biasKnob.minValue = 0.0; self.biasKnob.maxValue = 20.0; self.biasKnob.step = 0.1;
    self.biasKnob.defaultValue = 8.0; self.biasKnob.value = 8.0;
    self.biasKnob.accent = [BMTheme violet];
    self.biasKnob.toolTip = @"Detector bias current (0–20 µA)";
    self.biasKnob.onChange = ^(CGFloat value) {
        BMCryostatViewController *s = ws; if (!s) return;
        s.biasMicroA = value;
        [s refresh];
    };
    [self.view addSubview:self.biasKnob];

    self.biasDisplay = [[BMLEDDisplay alloc] initWithDigits:3 unit:@"µA" accent:[BMTheme violet]];
    self.biasDisplay.frame = NSMakeRect(660, 302, 104, 28);
    [self.view addSubview:self.biasDisplay];

    self.integrationRotary = [[BMRotarySwitch alloc] initWithPositions:@[@"1 s", @"10 s", @"60 s", @"300 s"]];
    self.integrationRotary.frame = NSMakeRect(604, 376, 192, 32);
    self.integrationRotary.selectedIndex = 1;
    self.integrationRotary.toolTip = @"Lock-in integration time per point";
    self.integrationRotary.onChange = ^(NSInteger index) {
        BMCryostatViewController *s = ws; if (!s) return;
        s.integrationIndex = index;
        [s refresh];
    };
    [self.view addSubview:self.integrationRotary];

    self.baseLamp = [[BMLamp alloc] initWithColor:[BMTheme cyan]];
    self.baseLamp.frame = NSMakeRect(606, 444, 14, 14);
    [self.view addSubview:self.baseLamp];
    self.illuminationLamp = [[BMLamp alloc] initWithColor:[BMTheme amber]];
    self.illuminationLamp.frame = NSMakeRect(606, 466, 14, 14);
    [self.view addSubview:self.illuminationLamp];

    self.runButton = [[BMPushButton alloc] initWithTitle:@"RUN EXPERIMENT" style:BMPushButtonStyleCyan];
    self.runButton.frame = NSMakeRect(604, 524, 192, 32);
    self.runButton.toolTip = @"Acquire a fresh light–matter data set at base temperature";
    self.runButton.accessibilityIdentifier = @"cryostat.run";
    self.runButton.onPress = ^{
        BMCryostatViewController *s = ws; if (!s) return;
        BMSimulationEngine *e = s.engine;
        if (!e || !e.session.sample) return;
        if (!e.session.sample.superconducting) { if (s.onToast) s.onToast(@"This die is not superconducting"); return; }
        if (!e.cryostatAtBase) { if (s.onToast) s.onToast(@"Cool the cryostat to base temperature first"); return; }
        [e runExperiment];
        if (s.onToast) s.onToast(@"Experiment complete · data set refreshed");
        [s refresh];
    };
    [self.view addSubview:self.runButton];

    self.fastCoolButton.accessibilityIdentifier = @"cryostat.fastCool";
    self.stopButton.accessibilityIdentifier = @"cryostat.stop";
    self.returnButton.accessibilityIdentifier = @"cryostat.return";
    self.opticalKnob.accessibilityIdentifier = @"cryostat.opticalKnob";
    self.opticalKnob.accessibilityLabel = @"Optical power";
    self.opticalDisplay.accessibilityIdentifier = @"cryostat.opticalDisplay";
    self.opticalDisplay.accessibilityLabel = @"Optical power";
    self.biasKnob.accessibilityIdentifier = @"cryostat.biasKnob";
    self.biasKnob.accessibilityLabel = @"Bias current";
    self.biasDisplay.accessibilityIdentifier = @"cryostat.biasDisplay";
    self.biasDisplay.accessibilityLabel = @"Bias current";
    self.integrationRotary.accessibilityIdentifier = @"cryostat.integration";
    self.integrationRotary.accessibilityLabel = @"Integration time";
    self.baseLamp.accessibilityIdentifier = @"cryostat.baseLamp";
    self.baseLamp.accessibilityLabel = @"At base temperature";
    self.illuminationLamp.accessibilityIdentifier = @"cryostat.illuminationLamp";
    self.illuminationLamp.accessibilityLabel = @"1550 nm illumination";
    self.rtPlot.accessibilityIdentifier = @"cryostat.rtPlot";
    self.experimentPlot.accessibilityIdentifier = @"cryostat.experimentPlot";

    [self layoutSubviews];
    [self refresh];
}

- (void)viewDidLayout {
    [super viewDidLayout];
    [self layoutSubviews];
}

- (void)layoutSubviews {
    self.rtPlot.frame = NSMakeRect(246, 64, 336, 286);
    self.experimentPlot.frame = NSMakeRect(246, 358, 336, 290);
    self.fastCoolButton.frame = NSMakeRect(574, 16, 108, 32);
    self.stopButton.frame = NSMakeRect(690, 16, 118, 32);
    self.returnButton.frame = NSMakeRect(24, 768, 200, 28);
    self.opticalKnob.frame = NSMakeRect(604, 212, 48, 48);
    self.opticalDisplay.frame = NSMakeRect(660, 220, 104, 28);
    self.biasKnob.frame = NSMakeRect(604, 294, 48, 48);
    self.biasDisplay.frame = NSMakeRect(660, 302, 104, 28);
    self.integrationRotary.frame = NSMakeRect(604, 376, 192, 32);
    self.baseLamp.frame = NSMakeRect(606, 444, 14, 14);
    self.illuminationLamp.frame = NSMakeRect(606, 466, 14, 14);
    self.runButton.frame = NSMakeRect(604, 524, 192, 32);
}

- (void)setEngine:(BMSimulationEngine *)engine {
    _engine = engine;
    [self refresh];
}

- (void)resetForNewSession {
    self.revealProgress = 1.0;
    self.lastExperimentSignature = @"";
    [self refresh];
}

#pragma mark - Interlock logic

- (BOOL)gateAllNetsClosed {
    BMSimulationEngine *e = self.engine;
    return e && e.session.sample && [e allNetsClosed];
}

- (BOOL)gateNoFaults {
    BMSimulationEngine *e = self.engine;
    return e && e.faults == BMFaultCodeNone && e.state != BMMachineStateFault && e.state != BMMachineStateEmergencyStop && !e.estop;
}

- (BOOL)gateYield {
    BMSession *s = self.engine.session;
    return s && s.bonds.count > 0 && s.yieldPercent >= 90.0;
}

- (BOOL)gateSuperconducting {
    BMSample *sample = self.engine.session.sample;
    return sample != nil && sample.superconducting;
}

- (BOOL)gateReleased {
    return [self gateAllNetsClosed] && [self gateNoFaults] && [self gateYield] && [self gateSuperconducting];
}

- (NSString *)openNetSummary {
    BMSession *s = self.engine.session;
    NSMutableArray<NSString *> *open = [NSMutableArray array];
    for (BMNet *net in s.sample.nets) if (!net.closed) [open addObject:net.label];
    if (open.count == 0) return @"";
    NSArray<NSString *> *shown = [open subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)4, open.count))];
    NSString *list = [shown componentsJoinedByString:@" "];
    if (open.count > 4) list = [list stringByAppendingString:[NSString stringWithFormat:@" +%ld", (long)(open.count - 4)]];
    return list;
}

- (NSString *)gateBlockReason {
    BMSimulationEngine *e = self.engine;
    BMSession *s = e.session;
    if (!s.sample) return @"No sample loaded";
    if (![self gateSuperconducting]) return @"Not a superconducting die";
    if (![self gateNoFaults]) return @"Active fault · clear the fault first";
    if (![self gateAllNetsClosed]) {
        return [NSString stringWithFormat:@"%ld of %ld nets closed · open: %@", (long)s.closedNetCount, (long)s.sample.nets.count, [self openNetSummary]];
    }
    if (![self gateYield]) return [NSString stringWithFormat:@"Yield %.1f %% is below 90 %%", s.yieldPercent];
    if (!e.powerOn) return @"Bonder power is off";
    if (e.bonding) return @"Bond sequence in progress";
    return nil;
}

#pragma mark - Data

- (void)refresh {
    BMSimulationEngine *e = self.engine;
    BMSession *s = e.session;
    if (!e || !s) {
        [self.view setNeedsDisplay:YES];
        self.opticalKnob.enabled = NO;
        self.biasKnob.enabled = NO;
        self.integrationRotary.enabled = NO;
        self.opticalDisplay.enabled = NO;
        self.biasDisplay.enabled = NO;
        self.fastCoolButton.enabled = NO;
        self.stopButton.enabled = NO;
        self.runButton.enabled = NO;
        self.baseLamp.on = NO;
        self.illuminationLamp.on = NO;
        self.rtPlot.xValues = @[];
        self.rtPlot.yValues = @[];
        self.rtPlot.y2Values = @[];
        self.experimentPlot.xValues = @[];
        self.experimentPlot.yValues = @[];
        self.experimentPlot.y2Values = @[];
        return;
    }

    self.opticalDisplay.text = [NSString stringWithFormat:@"%.0f", self.opticalPowerNW];
    self.opticalDisplay.enabled = s.sample.superconducting;
    self.biasDisplay.text = [NSString stringWithFormat:@"%.1f", self.biasMicroA];
    self.biasDisplay.enabled = s.sample.superconducting;
    self.opticalKnob.enabled = s.sample.superconducting;
    self.biasKnob.enabled = s.sample.superconducting;
    self.integrationRotary.enabled = s.sample.superconducting;

    BOOL atBase = e.cryostatAtBase;
    BOOL running = e.cryostatRunning;
    BOOL gate = [self gateReleased];

    self.fastCoolButton.enabled = gate && !atBase && !running && e.powerOn && !e.bonding;
    self.stopButton.enabled = running;
    self.runButton.enabled = atBase && s.sample.superconducting && !running && !e.bonding;

    self.baseLamp.on = atBase;
    self.illuminationLamp.on = atBase && s.sample.superconducting && e.experimentComplete;

    // R(T) plot
    self.rtPlot.xValues = e.cryostatRTemperatures;
    self.rtPlot.yValues = e.cryostatRValues;
    if (e.cryostatRValues.count > 0) {
        CGFloat maxR = 0;
        for (NSNumber *v in e.cryostatRValues) maxR = fmax(maxR, v.doubleValue);
        NSMutableArray<NSNumber *> *rn = [NSMutableArray arrayWithCapacity:e.cryostatRValues.count];
        for (NSUInteger i = 0; i < e.cryostatRValues.count; i++) [rn addObject:@(maxR)];
        self.rtPlot.y2Values = rn;
    } else {
        self.rtPlot.y2Values = @[];
    }

    // Experiment plot
    self.experimentPlot.xValues = e.experimentX;
    self.experimentPlot.yValues = e.experimentY;
    self.experimentPlot.y2Values = e.experimentY2;
    BOOL isMK = [s.sample.identifier isEqualToString:@"MK-02"];
    BOOL isSQ = [s.sample.identifier isEqualToString:@"SQ-01"];
    BOOL isSN = [s.sample.identifier isEqualToString:@"SN-03"];
    self.experimentPlot.title = e.experimentTitle.length ? e.experimentTitle : @"Light–matter experiment";
    self.experimentPlot.xLabel = e.experimentXUnit.length ? [NSString stringWithFormat:@"%@ (log)", e.experimentXUnit] : @"";
    if (isMK || isSQ || isSN) {
        self.experimentPlot.xLabel = [NSString stringWithFormat:@"%@%@", e.experimentXUnit, isMK ? @" · log" : @""];
        self.experimentPlot.yLabel = e.experimentYUnit;
    }
    self.experimentPlot.xLog = isMK;
    self.experimentPlot.yLog = NO;
    self.experimentPlot.showFill = isSQ || isSN;
    if (isSQ) { self.experimentPlot.legend1 = @"laser on"; self.experimentPlot.legend2 = @"laser off"; }
    else if (isMK) { self.experimentPlot.legend1 = @"1550 nm on"; self.experimentPlot.legend2 = @"dark"; }
    else if (isSN) { self.experimentPlot.legend1 = @"count rate"; self.experimentPlot.legend2 = @""; }
    else { self.experimentPlot.legend1 = @""; self.experimentPlot.legend2 = @""; }
    if (e.experimentX.count == 0) {
        self.experimentPlot.emptyText = s.sample.superconducting ? @"Cool to base and run the experiment" : @"Not a superconducting device";
    }

    NSString *sig = [NSString stringWithFormat:@"%@|%.4f|%ld|%ld|%d", s.sample.identifier, s.sample.baseTempK,
                     (long)e.experimentX.count, (long)e.cryostatRValues.count, e.experimentComplete];
    if (![sig isEqualToString:self.lastExperimentSignature]) {
        self.lastExperimentSignature = sig;
        self.revealProgress = (e.screenshotMode || !e.experimentComplete) ? 1.0 : 0.0;
    }
    if (e.screenshotMode) self.revealProgress = 1.0;
    CGFloat vis = e.experimentComplete ? self.revealProgress : 1.0;
    self.rtPlot.visibleFraction = vis;
    self.experimentPlot.visibleFraction = vis;

    [self.view setNeedsDisplay:YES];
}

- (void)tick:(NSTimeInterval)dt {
    BMSimulationEngine *e = self.engine;
    if (!e) return;
    if (e.experimentComplete && self.revealProgress < 1.0) {
        self.revealProgress = MIN(1.0, self.revealProgress + (CGFloat)(dt / 0.9));
        self.rtPlot.visibleFraction = self.revealProgress;
        self.experimentPlot.visibleFraction = self.revealProgress;
    }
    if (e.cryostatRunning) [self.view setNeedsDisplay:YES];
}

#pragma mark - Input

- (NSArray<NSValue *> *)baseChipRects {
    NSMutableArray<NSValue *> *rects = [NSMutableArray array];
    for (NSInteger i = 0; i < 4; i++) {
        CGFloat x = 604 + (i % 2) * 100.0;
        CGFloat y = 110 + (i / 2) * 38.0;
        [rects addObject:[NSValue valueWithRect:NSMakeRect(x, y, 92, 30)]];
    }
    return rects;
}

- (void)selectBaseTemperatureAtIndex:(NSInteger)index {
    if (index < 0 || index > 3) return;
    BMSimulationEngine *e = self.engine;
    BMSession *s = e.session;
    if (!s.sample.superconducting) { if (self.onToast) self.onToast(@"Base temperature is unavailable for this die"); return; }
    if (e.cryostatRunning || e.bonding) { if (self.onToast) self.onToast(@"Cryostat is busy"); return; }
    CGFloat t = BMCryoBaseTemps()[(NSUInteger)index].doubleValue;
    s.sample.baseTempK = t;
    if (e.cryostatAtBase) {
        e.cryostatTemperatureK = t;
        [e generateCryostatData];
        [e generateExperimentData];
    }
    if (self.onToast) self.onToast([NSString stringWithFormat:@"Base temperature set to %@", BMCryoBaseTitles()[(NSUInteger)index]]);
    [self refresh];
}

- (void)handleClickAtPoint:(NSPoint)p {
    NSArray<NSValue *> *rects = [self baseChipRects];
    for (NSInteger i = 0; i < 4; i++) {
        if (!NSPointInRect(p, rects[(NSUInteger)i].rectValue)) continue;
        [self selectBaseTemperatureAtIndex:i];
        return;
    }
}

#pragma mark - Drawing

- (void)drawHeader {
    BMDrawTrackingText(@"CRYOSTAT", NSMakeRect(16, 10, 200, 22), [BMTheme displayFont:17 weight:NSFontWeightBold], [BMTheme text], 1.2, NSTextAlignmentLeft);
    BMSession *s = self.engine.session;
    BMSample *sample = s.sample;
    NSString *state = @"IDLE";
    NSColor *stateColor = [BMTheme textDim];
    if (self.engine.cryostatRunning) { state = [NSString stringWithFormat:@"COOLING %.0f%%", self.engine.cryostatProgress * 100.0]; stateColor = [BMTheme amber]; }
    else if (self.engine.cryostatAtBase) { state = @"AT BASE"; stateColor = [BMTheme cyan]; }
    else if (self.engine.experimentComplete) { state = @"MEASURED"; stateColor = [BMTheme green]; }
    NSString *sub = [NSString stringWithFormat:@"%@ · %@ · BASE %@ · %@", sample.identifier, [sample.kindText uppercaseString],
                     [sample baseTemperatureText], state];
    BMDrawText(sub, NSMakeRect(16, 35, 540, 16), [BMTheme monoFont:9.5 weight:NSFontWeightMedium], stateColor, NSTextAlignmentLeft);
    [[[BMTheme hairline] colorWithAlphaComponent:0.7] setFill];
    BMFillRect(NSMakeRect(12, 61, kCryoW - 24, 1));
}

- (void)drawDiagramCard:(NSRect)r {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"CRYOSTAT · CROSS-SECTION", BMCRect(r, 14, 10, r.size.width - 28, 12), [BMTheme textDim]);
    BMSimulationEngine *e = self.engine;
    BMSample *sample = e.session.sample;
    BOOL sc = sample.superconducting;
    CGFloat p = e.cryostatAtBase ? 1.0 : (e.cryostatRunning ? e.cryostatProgress : 0.0);
    CGFloat tPuck = e.cryostatTemperatureK;
    CGFloat tShield = p <= 0.0 ? 300.0 : (p < 0.20 ? 300.0 - 250.0 * (p / 0.20) : 45.0 - 5.0 * (p - 0.20) / 0.80);
    CGFloat tPlate = p <= 0.0 ? 300.0 : (p < 0.20 ? 300.0 - 223.0 * (p / 0.20) : (p < 0.45 ? 77.0 - 72.8 * ((p - 0.20) / 0.25) : (p < 0.70 ? 4.2 - 1.3 * ((p - 0.45) / 0.25) : 2.9 - 0.3 * ((p - 0.70) / 0.30))));
    CGFloat tStill = p <= 0.0 ? 300.0 : (p < 0.20 ? 300.0 - 223.0 * (p / 0.20) : (p < 0.45 ? 77.0 - 72.8 * ((p - 0.20) / 0.25) : (p < 0.70 ? 4.2 - 3.4 * ((p - 0.45) / 0.25) : 0.8 - 0.1 * ((p - 0.70) / 0.30))));
    CGFloat tMXC = p <= 0.0 ? 300.0 : (p < 0.20 ? 300.0 - 223.0 * (p / 0.20) : (p < 0.45 ? 77.0 - 72.8 * ((p - 0.20) / 0.25) : (p < 0.70 ? 4.2 - 4.15 * ((p - 0.45) / 0.25) : 0.05 + (sample.baseTempK - 0.05) * ((p - 0.70) / 0.30))));
    if (!sc) { tPuck = 300.0; tShield = 300.0; tPlate = 300.0; tStill = 300.0; tMXC = 300.0; }

    // Vacuum can
    CGFloat dx = r.origin.x + 14, dw = 112, top = r.origin.y + 42, dh = 228;
    NSRect can = NSMakeRect(dx, top, dw, dh);
    NSBezierPath *canPath = [NSBezierPath bezierPathWithRoundedRect:can xRadius:16 yRadius:16];
    NSGradient *cg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"39424D"], [BMTheme colorWithHex:@"1D232A"], [BMTheme colorWithHex:@"12161B"]]];
    [cg drawInBezierPath:canPath angle:-70];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.28] setStroke];
    canPath.lineWidth = 1.2;
    [canPath stroke];
    // Flanges
    NSGradient *flange = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"7D8894"], [BMTheme colorWithHex:@"3B434D"], [BMTheme colorWithHex:@"222830"]]];
    [flange drawInBezierPath:[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(dx - 7, top - 9, dw + 14, 13) xRadius:4 yRadius:4] angle:-90];
    [flange drawInBezierPath:[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(dx - 7, top + dh - 6, dw + 14, 14) xRadius:4 yRadius:4] angle:-90];
    [[[NSColor blackColor] colorWithAlphaComponent:0.35] setStroke];
    NSBezierPath *fp = [NSBezierPath bezierPathWithRoundedRect:NSMakeRect(dx - 7, top - 9, dw + 14, 13) xRadius:4 yRadius:4];
    fp.lineWidth = 0.8; [fp stroke];

    // 50 K shield
    NSRect shield = NSInsetRect(can, 9, 15);
    NSBezierPath *sp = [NSBezierPath bezierPathWithRoundedRect:shield xRadius:11 yRadius:11];
    [[[BMTheme orange] colorWithAlphaComponent:0.10] setFill]; [sp fill];
    [[[BMTheme orange] colorWithAlphaComponent:0.55] setStroke]; sp.lineWidth = 1.0; [sp stroke];

    // 4 K stage envelope
    NSRect fourK = NSInsetRect(can, 21, 31);
    NSBezierPath *kp = [NSBezierPath bezierPathWithRoundedRect:fourK xRadius:8 yRadius:8];
    [[[BMTheme cyan] colorWithAlphaComponent:0.07] setFill]; [kp fill];
    [[[BMTheme cyan] colorWithAlphaComponent:0.42] setStroke]; kp.lineWidth = 1.0; [kp stroke];

    CGFloat cx = NSMidX(can);
    // support rods
    for (NSNumber *off in @[@(-42), @(-33), @(33), @(42)]) {
        CGFloat rx = cx + off.doubleValue;
        NSBezierPath *rod = [NSBezierPath bezierPath];
        [rod moveToPoint:NSMakePoint(rx, top + 4)];
        [rod lineToPoint:NSMakePoint(rx, top + dh - 10)];
        [[[NSColor whiteColor] colorWithAlphaComponent:fabs(off.doubleValue) > 40 ? 0.16 : 0.10] setStroke];
        rod.lineWidth = 1.2; [rod stroke];
    }

    // Plates
    struct { CGFloat y; CGFloat inset; NSColor *color; NSString *label; } plates[4] = {
        { top + 46, 16, [BMTheme orange], @"50 K" },
        { top + 88, 25, [BMTheme cyan], @"4 K" },
        { top + 132, 36, [BMTheme violet], @"STILL" },
        { top + 174, 41, [BMTheme colorWithHex:@"B39CFF"], @"MXC" },
    };
    for (int i = 0; i < 4; i++) {
        NSRect bar = NSMakeRect(dx + plates[i].inset, plates[i].y, dw - plates[i].inset * 2, i == 3 ? 5 : 4);
        NSGradient *pg = [[NSGradient alloc] initWithColors:@[[[plates[i].color colorWithAlphaComponent:0.95] blendedColorWithFraction:0.35 ofColor:[NSColor whiteColor]], plates[i].color, [plates[i].color colorWithAlphaComponent:0.45]]];
        [pg drawInBezierPath:[NSBezierPath bezierPathWithRoundedRect:bar xRadius:2 yRadius:2] angle:-90];
        BMDrawTrackingText(plates[i].label, NSMakeRect(dx + 8, plates[i].y - 12, 54, 10), [BMTheme labelFont:6.5], [[NSColor whiteColor] colorWithAlphaComponent:0.62], 0.6, NSTextAlignmentLeft);
    }

    // Still / MXC vertical posts
    [[[NSColor whiteColor] colorWithAlphaComponent:0.16] setStroke];
    for (NSNumber *off in @[@(-14), @(14)]) {
        NSBezierPath *post = [NSBezierPath bezierPath];
        [post moveToPoint:NSMakePoint(cx + off.doubleValue, top + 92)];
        [post lineToPoint:NSMakePoint(cx + off.doubleValue, top + 174)];
        post.lineWidth = 1.4; [post stroke];
    }

    // Sample puck
    NSRect puck = NSMakeRect(cx - 24, top + 200, 48, 13);
    BOOL glowing = e.cryostatAtBase && sc;
    if (glowing) BMDrawGlow(NSMakePoint(cx, NSMidY(puck)), 34, [BMTheme cyan], 0.32);
    NSGradient *puckG = [[NSGradient alloc] initWithColors:glowing ? @[[BMTheme colorWithHex:@"D8F6FF"], [BMTheme cyan], [BMTheme colorWithHex:@"1F7FA0"]] : @[[BMTheme colorWithHex:@"6B7480"], [BMTheme colorWithHex:@"333B45"], [BMTheme colorWithHex:@"1E242B"]]];
    NSBezierPath *pp = [NSBezierPath bezierPathWithRoundedRect:puck xRadius:4 yRadius:4];
    [puckG drawInBezierPath:pp angle:-90];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.35] setStroke]; pp.lineWidth = 0.8; [pp stroke];
    BMDrawTrackingText(@"PUCK", NSMakeRect(cx - 30, top + 216, 60, 10), [BMTheme labelFont:6.5], [[NSColor whiteColor] colorWithAlphaComponent:0.6], 0.6, NSTextAlignmentCenter);

    // Fibre from top to puck
    NSBezierPath *fibre = [NSBezierPath bezierPath];
    [fibre moveToPoint:NSMakePoint(cx, top - 20)];
    [fibre lineToPoint:NSMakePoint(cx, top + 196)];
    [[[BMTheme cyan] colorWithAlphaComponent:glowing ? 0.9 : 0.35] setStroke];
    fibre.lineWidth = glowing ? 1.6 : 1.0;
    [fibre stroke];
    // fibre feedthrough
    NSRect feed = NSMakeRect(cx - 8, top - 24, 16, 9);
    BMFillRoundedRect(feed, 2, [BMTheme colorWithHex:@"2B323B"], [[NSColor whiteColor] colorWithAlphaComponent:0.25], 0.8);
    if (glowing) {
        BMDrawGlow(NSMakePoint(cx, top + 196), 14, [BMTheme amber], 0.75);
        [[BMTheme colorWithHex:@"FFF4D6"] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(cx - 2.2, top + 194, 4.4, 4.4)] fill];
    }

    // Wiring from puck to 4 K plate
    [[[NSColor whiteColor] colorWithAlphaComponent:0.32] setStroke];
    for (NSNumber *off in @[@(-18), @(18)]) {
        NSBezierPath *w = [NSBezierPath bezierPath];
        [w moveToPoint:NSMakePoint(cx + off.doubleValue, top + 200)];
        [w curveToPoint:NSMakePoint(cx + off.doubleValue * 0.75, top + 92) controlPoint1:NSMakePoint(cx + off.doubleValue * 1.15, top + 160) controlPoint2:NSMakePoint(cx + off.doubleValue * 0.6, top + 130)];
        w.lineWidth = 0.9;
        [w stroke];
    }

    // Live readouts column
    NSArray<NSString *> *names = @[@"300 K CAN", @"50 K SHIELD", @"4 K PLATE", @"STILL", @"MXC", @"SAMPLE PUCK"];
    NSArray<NSNumber *> *temps = @[@(sc && p > 0.0 ? 300.0 : 300.0), @(tShield), @(tPlate), @(tStill), @(tMXC), @(tPuck)];
    NSArray<NSColor *> *cols = @[[BMTheme textDim], [BMTheme orange], [BMTheme cyan], [BMTheme violet], [BMTheme colorWithHex:@"B39CFF"], [BMTheme amber]];
    CGFloat colX = r.origin.x + 140;
    for (NSInteger i = 0; i < 6; i++) {
        CGFloat y = r.origin.y + 46 + i * 38.0;
        NSColor *c = cols[(NSUInteger)i];
        [c setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(colX, y + 3, 5, 5)] fill];
        BMDrawTrackingText(names[(NSUInteger)i], NSMakeRect(colX + 9, y, 72, 10), [BMTheme labelFont:6.5], [BMTheme textDim], 0.5, NSTextAlignmentLeft);
        BMDrawText(BMCryoFormatTemp(temps[(NSUInteger)i].doubleValue), NSMakeRect(colX + 9, y + 11, 72, 15), [BMTheme monoFont:10 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
    }

    // Bottom status strip
    NSRect strip = BMCRect(r, 12, 288, r.size.width - 24, 44);
    BMFillRoundedRect(strip, 7, [[NSColor whiteColor] colorWithAlphaComponent:0.035], [[NSColor whiteColor] colorWithAlphaComponent:0.07], 0.8);
    BOOL illum = e.cryostatAtBase && sc && e.experimentComplete;
    [illum ? [BMTheme amber] : [[BMTheme textDim] colorWithAlphaComponent:0.5] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(strip.origin.x + 10, strip.origin.y + 11, 5, 5)] fill];
    BMDrawText(@"1550 nm fibre", NSMakeRect(strip.origin.x + 21, strip.origin.y + 6, 100, 13), [BMTheme textFont:8.5 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
    BMDrawText(illum ? @"ON" : @"OFF", NSMakeRect(NSMaxX(strip) - 60, strip.origin.y + 6, 50, 13), [BMTheme monoFont:8 weight:NSFontWeightSemibold], illum ? [BMTheme amber] : [BMTheme textDim], NSTextAlignmentRight);
    [[[NSColor whiteColor] colorWithAlphaComponent:0.2] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(strip.origin.x + 10, strip.origin.y + 29, 5, 5)] fill];
    BMDrawText(@"4-wire R(T)", NSMakeRect(strip.origin.x + 21, strip.origin.y + 24, 100, 13), [BMTheme textFont:8.5 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
    NSString *rtText = e.cryostatRValues.count > 0 ? [NSString stringWithFormat:@"%ld pts", (long)e.cryostatRValues.count] : @"idle";
    BMDrawText(rtText, NSMakeRect(NSMaxX(strip) - 70, strip.origin.y + 24, 60, 13), [BMTheme monoFont:8 weight:NSFontWeightSemibold], e.cryostatRValues.count > 0 ? [BMTheme cyan] : [BMTheme textDim], NSTextAlignmentRight);
}

- (void)drawCooldownCard:(NSRect)r {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"COOLDOWN · 300 K → BASE", BMCRect(r, 14, 10, 180, 12), [BMTheme textDim]);
    BMSimulationEngine *e = self.engine;
    BMSample *sample = e.session.sample;
    BOOL sc = sample.superconducting;
    CGFloat t = sc ? e.cryostatTemperatureK : 300.0;
    NSColor *tc = t < 1.0 ? [BMTheme cyan] : (t < 50.0 ? [BMTheme colorWithHex:@"8FD8FF"] : [BMTheme amber]);
    if (!sc) tc = [BMTheme textDim];

    BMDrawText(BMCryoFormatTemp(t), BMCRect(r, 14, 28, r.size.width - 28, 38), [BMTheme monoFont:27 weight:NSFontWeightBold], tc, NSTextAlignmentLeft);
    NSString *stateText = @"STANDBY · 300 K";
    NSColor *sc2 = [BMTheme textDim];
    if (!sc) { stateText = @"NOT SUPERCONDUCTING"; }
    else if (e.cryostatRunning) { stateText = [NSString stringWithFormat:@"COOLING · %.0f%%", e.cryostatProgress * 100.0]; sc2 = [BMTheme amber]; }
    else if (e.cryostatAtBase) { stateText = [NSString stringWithFormat:@"AT BASE · %@", [sample baseTemperatureText]]; sc2 = [BMTheme cyan]; }
    BMDrawTrackingText(stateText, BMCRect(r, 14, 68, r.size.width - 28, 10), [BMTheme labelFont:7.5], sc2, 0.9, NSTextAlignmentLeft);

    NSRect track = BMCRect(r, 14, 86, r.size.width - 28, 5);
    BMFillRoundedRect(track, 2.5, [[NSColor whiteColor] colorWithAlphaComponent:0.07], nil, 0);
    CGFloat prog = sc ? (e.cryostatAtBase ? 1.0 : (e.cryostatRunning ? e.cryostatProgress : 0.0)) : 0.0;
    if (prog > 0.004) {
        BMFillRoundedRect(NSMakeRect(track.origin.x, track.origin.y, MAX(5.0, track.size.width * prog), 5), 2.5, e.cryostatAtBase ? [BMTheme cyan] : [BMTheme amber], nil, 0);
    }

    // 3 mini stats
    [[[BMTheme hairline] colorWithAlphaComponent:0.5] setFill];
    BMFillRect(BMCRect(r, 14, 102, r.size.width - 28, 1));
    NSArray<NSString *> *labels = @[@"TARGET", @"Tc", @"R AT BASE"];
    NSString *rBase = @"—";
    if (e.cryostatRValues.count > 0) {
        double r0 = e.cryostatRValues.firstObject.doubleValue * 1e6;
        if (r0 >= 1.0e6) rBase = [NSString stringWithFormat:@"%.2f Ω", r0 / 1.0e6];
        else if (r0 >= 1000.0) rBase = [NSString stringWithFormat:@"%.1f mΩ", r0 / 1000.0];
        else if (r0 < 10.0) rBase = [NSString stringWithFormat:@"%.2f µΩ", r0];
        else rBase = [NSString stringWithFormat:@"%.1f µΩ", r0];
    }
    NSArray<NSString *> *vals = @[sc ? [sample baseTemperatureText] : @"—", sc && sample.tcKelvin > 0 ? [NSString stringWithFormat:@"%.2f K", sample.tcKelvin] : @"—", rBase];
    CGFloat cw = (r.size.width - 28) / 3.0;
    for (NSInteger i = 0; i < 3; i++) {
        CGFloat x = r.origin.x + 14 + i * cw;
        BMDrawTrackingText(labels[(NSUInteger)i], NSMakeRect(x, r.origin.y + 112, cw - 4, 10), [BMTheme labelFont:6.5], [BMTheme textDim], 0.6, NSTextAlignmentLeft);
        BMDrawText(vals[(NSUInteger)i], NSMakeRect(x, r.origin.y + 124, cw - 4, 16), [BMTheme monoFont:10.5 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
    }
    NSString *note = sc ? @"Fast cool runs the dilution unit straight to base. Stop returns to READY." : @"Cryostat is disabled for non-superconducting dies.";
    BMDrawWrappedText(note, BMCRect(r, 14, 146, r.size.width - 28, 24), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 1.5);
}

- (void)drawGateCard:(NSRect)r {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"CRYOSTAT INTERLOCK", BMCRect(r, 14, 10, 160, 12), [BMTheme textDim]);
    BMSession *s = self.engine.session;
    BMSample *sample = s.sample;
    BOOL g1 = [self gateAllNetsClosed], g2 = [self gateNoFaults], g3 = [self gateYield], g4 = [self gateSuperconducting];
    NSArray<NSString *> *names = @[@"All nets closed", @"No active faults", @"Yield ≥ 90 %", @"Superconducting die"];
    NSArray<NSString *> *values = @[
        [NSString stringWithFormat:@"%ld/%ld", (long)s.closedNetCount, (long)sample.nets.count],
        g2 ? @"CLEAR" : @"FAULT",
        s.bonds.count > 0 ? [NSString stringWithFormat:@"%.1f %%", s.yieldPercent] : @"—",
        g4 ? @"YES" : @"NO"
    ];
    BOOL states[4] = {g1, g2, g3, g4};
    for (NSInteger i = 0; i < 4; i++) {
        CGFloat y = r.origin.y + 32 + i * 22.0;
        BOOL ok = states[i];
        NSColor *c = ok ? [BMTheme green] : [BMTheme red];
        [c setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(r.origin.x + 14, y + 4, 6, 6)] fill];
        BMDrawText(names[(NSUInteger)i], NSMakeRect(r.origin.x + 27, y, 120, 14), [BMTheme textFont:9.5 weight:NSFontWeightMedium], ok ? [BMTheme text] : [BMTheme textDim], NSTextAlignmentLeft);
        BMDrawText(values[(NSUInteger)i], NSMakeRect(r.origin.x + 138, y, 72, 14), [BMTheme monoFont:8.5 weight:NSFontWeightSemibold], c, NSTextAlignmentRight);
    }
    [[[BMTheme hairline] colorWithAlphaComponent:0.5] setFill];
    BMFillRect(BMCRect(r, 14, 124, r.size.width - 28, 1));

    BOOL released = g1 && g2 && g3 && g4;
    NSString *block = [self gateBlockReason];
    NSString *title = released ? @"INTERLOCK RELEASED" : @"INTERLOCK LOCKED";
    NSColor *tc = released ? [BMTheme green] : [BMTheme amber];
    BMDrawTrackingText(title, BMCRect(r, 14, 132, r.size.width - 28, 12), [BMTheme labelFont:8.5], tc, 1.0, NSTextAlignmentLeft);
    NSString *detail;
    if (!released) {
        detail = block ?: @"Interlock conditions not met";
    } else if (self.engine.cryostatAtBase) {
        detail = @"At base temperature · light–matter experiment ready.";
    } else if (self.engine.cryostatRunning) {
        detail = [NSString stringWithFormat:@"Cooling · %.0f %% complete.", self.engine.cryostatProgress * 100.0];
    } else {
        detail = @"All conditions met. Start cooldown to cool from 300 K.";
    }
    BMDrawWrappedText(detail, BMCRect(r, 14, 148, r.size.width - 28, 32), [BMTheme textFont:9 weight:NSFontWeightRegular], released ? [BMTheme textDim] : [BMTheme amber], NSTextAlignmentLeft, 1.5);
}

- (void)drawLogCard:(NSRect)r {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"EXPERIMENT LOG", BMCRect(r, 14, 10, 140, 12), [BMTheme textDim]);
    BMSession *s = self.engine.session;
    BMDrawText([NSString stringWithFormat:@"%@ · %@", s.sample.identifier, [s.sample baseTemperatureText]],
               BMCRect(r, r.size.width - 130, 10, 116, 12), [BMTheme monoFont:8 weight:NSFontWeightSemibold], [BMTheme textDim], NSTextAlignmentRight);

    NSMutableArray<BMLogEntry *> *events = [NSMutableArray array];
    for (BMLogEntry *e in s.log) if (e.kind == BMLogKindExperiment) [events addObject:e];
    if (events.count == 0) {
        BMDrawWrappedText(@"No cryogenic events yet. Release the interlock, cool to base temperature and run the light–matter experiment to record R(T) and photoresponse data.",
                         BMCRect(r, 14, 36, r.size.width - 28, 60), [BMTheme textFont:9.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 3);
        return;
    }
    NSInteger shown = MIN((NSInteger)events.count, 5);
    for (NSInteger i = 0; i < shown; i++) {
        BMLogEntry *e = events[(NSUInteger)(events.count - shown + i)];
        CGFloat y = r.origin.y + 32 + i * 22.0;
        [[BMTheme violet] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(r.origin.x + 14, y + 5, 5, 5)] fill];
        BMDrawText(e.message, NSMakeRect(r.origin.x + 26, y, r.size.width - 40, 15), [BMTheme textFont:9 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentLeft);
        if (i < shown - 1) {
            [[[BMTheme hairline] colorWithAlphaComponent:0.35] setFill];
            BMFillRect(NSMakeRect(r.origin.x + 26, y + 19, r.size.width - 40, 1));
        }
    }
}

- (void)drawControlsCard:(NSRect)r {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"CRYOSTAT CONTROLS", BMCRect(r, 14, 10, 160, 12), [BMTheme textDim]);
    BMSimulationEngine *e = self.engine;
    BMSample *sample = e.session.sample;
    BOOL sc = sample.superconducting;

    BMDrawTrackingText(@"BASE TEMPERATURE", BMCRect(r, 14, 32, 170, 10), [BMTheme labelFont:7.5], [BMTheme textDim], 0.9, NSTextAlignmentLeft);
    NSArray<NSValue *> *chipRects = [self baseChipRects];
    for (NSInteger i = 0; i < 4; i++) {
        NSRect cr = chipRects[(NSUInteger)i].rectValue;
        CGFloat target = BMCryoBaseTemps()[(NSUInteger)i].doubleValue;
        BOOL selected = sc && fabs(sample.baseTempK - target) < 0.0005;
        BOOL enabled = sc && !e.cryostatRunning && !e.bonding;
        NSColor *fill, *stroke, *text;
        if (selected) {
            fill = [[BMTheme cyan] colorWithAlphaComponent:0.18];
            stroke = [[BMTheme cyan] colorWithAlphaComponent:0.9];
            text = [BMTheme cyan];
        } else {
            fill = [[NSColor whiteColor] colorWithAlphaComponent:0.04];
            stroke = [[NSColor whiteColor] colorWithAlphaComponent:0.10];
            text = enabled ? [BMTheme text] : [[BMTheme textDim] colorWithAlphaComponent:0.55];
        }
        BMFillRoundedRect(cr, 7, fill, stroke, selected ? 1.2 : 0.8);
        BMDrawText(BMCryoBaseTitles()[(NSUInteger)i], cr, [BMTheme monoFont:10 weight:selected ? NSFontWeightBold : NSFontWeightMedium], text, NSTextAlignmentCenter);
    }
    [[[BMTheme hairline] colorWithAlphaComponent:0.5] setFill];
    BMFillRect(BMCRect(r, 14, 122, r.size.width - 28, 1));
    BMDrawTrackingText(@"OPTICAL POWER · 1550 nm", BMCRect(r, 14, 132, 180, 10), [BMTheme labelFont:7.5], [BMTheme textDim], 0.9, NSTextAlignmentLeft);
    BMDrawText(@"Fibre-coupled · CW", BMCRect(r, 80, 184, 124, 12), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft);
    BMDrawTrackingText(@"BIAS CURRENT", BMCRect(r, 14, 214, 180, 10), [BMTheme labelFont:7.5], [BMTheme textDim], 0.9, NSTextAlignmentLeft);
    BMDrawText(@"Detector bias", BMCRect(r, 80, 266, 124, 12), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft);
    [[[BMTheme hairline] colorWithAlphaComponent:0.5] setFill];
    BMFillRect(BMCRect(r, 14, 284, r.size.width - 28, 1));
    BMDrawTrackingText(@"INTEGRATION", BMCRect(r, 14, 294, 180, 10), [BMTheme labelFont:7.5], [BMTheme textDim], 0.9, NSTextAlignmentLeft);
    [[[BMTheme hairline] colorWithAlphaComponent:0.5] setFill];
    BMFillRect(BMCRect(r, 14, 354, r.size.width - 28, 1));

    BMDrawText(@"At base temperature", BMCRect(r, 34, 382, 170, 14), [BMTheme textFont:9 weight:NSFontWeightMedium], e.cryostatAtBase ? [BMTheme text] : [BMTheme textDim], NSTextAlignmentLeft);
    BMDrawText(@"1550 nm illumination", BMCRect(r, 34, 404, 170, 14), [BMTheme textFont:9 weight:NSFontWeightMedium], self.illuminationLamp.on ? [BMTheme text] : [BMTheme textDim], NSTextAlignmentLeft);
    BMDrawWrappedText(@"Cooldown requires all nets closed, no active faults and yield ≥ 90 %.", BMCRect(r, 14, 428, r.size.width - 28, 26), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 1.5);
}

- (void)drawResultCard:(NSRect)r {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"RESULT", BMCRect(r, 14, 10, 80, 12), [BMTheme textDim]);
    BMSimulationEngine *e = self.engine;
    BMSample *sample = e.session.sample;
    BMDrawText(e.experimentComplete ? @"1550 nm · 12 nW" : @"AWAITING RUN",
               BMCRect(r, r.size.width - 126, 10, 112, 12), [BMTheme labelFont:7.5],
               e.experimentComplete ? [BMTheme cyan] : [BMTheme textDim], NSTextAlignmentRight);

    if (!e.experimentComplete) {
        BMDrawText(@"—", BMCRect(r, 14, 34, r.size.width - 28, 36), [BMTheme monoFont:25 weight:NSFontWeightBold], [BMTheme textDim], NSTextAlignmentLeft);
        NSString *hint = sample.superconducting ? @"Cool to base temperature, then run the experiment to populate the result." : @"This die is not superconducting; cryogenic photoresponse is unavailable.";
        BMDrawWrappedText(hint, BMCRect(r, 14, 80, r.size.width - 28, 56), [BMTheme textFont:9.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 2.5);
        return;
    }

    NSString *big = @"—", *cap = @"";
    if ([sample.identifier isEqualToString:@"SQ-01"]) { big = @"1.24 × 10⁴"; cap = @"Q factor · f₀ 6.720 GHz"; }
    else if ([sample.identifier isEqualToString:@"MK-02"]) { big = @"−2.4 × 10⁻⁴"; cap = @"Δf/f at 12 nW"; }
    else if ([sample.identifier isEqualToString:@"SN-03"]) { big = @"820 kcps"; cap = @"Count rate plateau"; }
    BMDrawText(big, BMCRect(r, 14, 32, r.size.width - 28, 32), [BMTheme monoFont:21 weight:NSFontWeightBold], [BMTheme cyan], NSTextAlignmentLeft);
    BMDrawTrackingText(cap, BMCRect(r, 14, 68, r.size.width - 28, 10), [BMTheme labelFont:7.5], [BMTheme textDim], 0.8, NSTextAlignmentLeft);
    BMDrawWrappedText(e.experimentResultText, BMCRect(r, 14, 88, r.size.width - 28, 48), [BMTheme textFont:9.5 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentLeft, 2.5);
}

- (void)drawFooterCard:(NSRect)r {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"RUN STATUS", BMCRect(r, 14, 10, 100, 12), [BMTheme textDim]);
    BMSimulationEngine *e = self.engine;
    BOOL active = e.experimentComplete && e.cryostatAtBase;
    NSString *status = e.cryostatRunning ? [NSString stringWithFormat:@"Cooling · %.0f %%", e.cryostatProgress * 100.0]
                     : (e.cryostatAtBase ? (e.experimentComplete ? @"Acquisition complete" : @"At base · idle") : @"Idle · 300 K");
    NSColor *dot = active ? [BMTheme green] : (e.cryostatRunning ? [BMTheme amber] : [BMTheme textDim]);
    [dot setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(r.origin.x + 14, r.origin.y + 35, 6, 6)] fill];
    BMDrawText(status, BMCRect(r, 26, 30, r.size.width - 40, 15), [BMTheme textFont:9.5 weight:NSFontWeightSemibold], active ? [BMTheme text] : [BMTheme textDim], NSTextAlignmentLeft);
    NSString *line2 = e.experimentStatus.length ? e.experimentStatus : @"Illumination off";
    BMDrawText(line2, BMCRect(r, 14, 48, r.size.width - 28, 13), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft);
    double r0 = e.cryostatRValues.count > 0 ? e.cryostatRValues.firstObject.doubleValue * 1e6 : 0.0;
    NSString *line3 = e.cryostatRValues.count > 0
        ? [NSString stringWithFormat:@"R(10 mK) %.2f µΩ · %ld pts", r0, (long)e.cryostatRValues.count]
        : [NSString stringWithFormat:@"Integration %@ · bias %.1f µA", @[@"1 s", @"10 s", @"60 s", @"300 s"][MIN(MAX(self.integrationIndex, 0), 3)], self.biasMicroA];
    BMDrawText(line3, BMCRect(r, 14, 64, r.size.width - 28, 13), [BMTheme monoFont:8 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
}

- (void)drawWorkspace {
    BMSession *s = self.engine.session;
    if (!s) return;
    [self drawHeader];
    [self drawDiagramCard:NSMakeRect(12, 64, 224, 344)];
    [self drawCooldownCard:NSMakeRect(12, 416, 224, 176)];
    [self drawGateCard:NSMakeRect(12, 600, 224, 204)];
    [self drawLogCard:NSMakeRect(246, 656, 336, 148)];
    [self drawControlsCard:NSMakeRect(592, 64, 216, 492)];
    [self drawResultCard:NSMakeRect(592, 564, 216, 148)];
    [self drawFooterCard:NSMakeRect(592, 720, 216, 84)];
}

@end
