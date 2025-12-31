#import "BMConsoleView.h"
#import "BMTheme.h"
#import "BMUIKit.h"
#import "BMControls.h"
#import "BMAccessibility.h"
#import <QuartzCore/QuartzCore.h>
#import <math.h>

static const CGFloat kHeaderH = 48.0;
static const CGFloat kTransY = 48.0, kTransH = 54.0;
static const CGFloat kFirstY = 102.0, kBondH = 104.0;
static const CGFloat kSecondY = 206.0;
static const CGFloat kStageY = 310.0, kStageH = 132.0;
static const CGFloat kWireY = 442.0, kWireH = 142.0;
static const CGFloat kSeqY = 584.0, kSeqH = 138.0;
static const CGFloat kFaultY = 722.0, kFaultH = 60.0;

#pragma mark - E-stop mushroom

@interface BMMushroomButton : NSView
@property (nonatomic, assign) BOOL engaged;
@property (nonatomic, copy, nullable) void (^onPress)(void);
@end

@implementation BMMushroomButton
- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        self.toolTip = @"Emergency stop — click to engage, click again to release";
        [self setAccessibilityElement:YES];
        [self setAccessibilityRole:NSAccessibilityButtonRole];
        [self setAccessibilityLabel:@"Emergency stop"];
    }
    return self;
}
- (BOOL)isFlipped { return YES; }
- (NSString *)accessibilityRole { return NSAccessibilityButtonRole; }
- (NSString *)accessibilityLabel { return self.engaged ? @"Reset emergency stop" : @"Emergency stop"; }
- (BOOL)isAccessibilityEnabled { return YES; }
- (id)accessibilityValue { return self.engaged ? @"Engaged" : @"Ready"; }
- (BOOL)accessibilityPerformPress {
    if (self.onPress) { self.onPress(); return YES; }
    return NO;
}
- (void)setEngaged:(BOOL)engaged { _engaged = engaged; [self setNeedsDisplay:YES]; }
- (void)mouseDown:(NSEvent *)event { if (self.onPress) self.onPress(); }
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    NSPoint c = NSMakePoint(NSMidX(b), 16.0);
    // yellow collar
    NSRect collar = NSMakeRect(c.x - 16, c.y - 14, 32, 28);
    NSGradient *yg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"FFD34D"], [BMTheme colorWithHex:@"B8860B"]]];
    [yg drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:collar] relativeCenterPosition:NSMakePoint(-0.3, 0.4)];
    [[[NSColor blackColor] colorWithAlphaComponent:0.5] setStroke];
    NSBezierPath *ce = [NSBezierPath bezierPathWithOvalInRect:collar];
    ce.lineWidth = 1.0;
    [ce stroke];
    // red cap
    CGFloat cy = self.engaged ? c.y + 1.5 : c.y - 1.5;
    NSRect cap = NSMakeRect(c.x - 12.5, cy - 12.5, 25, 25);
    NSGradient *rg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"FF6A5E"], [BMTheme colorWithHex:@"C4201B"], [BMTheme colorWithHex:@"6E0F0C"]]];
    [rg drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:cap] relativeCenterPosition:NSMakePoint(-0.3, 0.4)];
    [[[NSColor blackColor] colorWithAlphaComponent:0.55] setStroke];
    NSBezierPath *re = [NSBezierPath bezierPathWithOvalInRect:cap];
    re.lineWidth = 1.1;
    [re stroke];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.42] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - 7.5, cy + 1.5, 11, 5)] fill];
    BMDrawTrackingText(self.engaged ? @"RESET" : @"E-STOP", NSMakeRect(NSMinX(b), NSHeight(b) - 14, NSWidth(b), 12), [BMTheme labelFont:8.5], self.engaged ? [BMTheme amber] : [BMTheme textDim], 0.8, NSTextAlignmentCenter);
}
@end

#pragma mark - Waveform

@interface BMWaveformView : NSView
@property (nonatomic, weak, nullable) BMSimulationEngine *engine;
@property (nonatomic, assign) BOOL active;
@end

@implementation BMWaveformView
- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        self.toolTip = @"Transducer drive waveform · 62.5 kHz";
        [self setAccessibilityElement:YES];
        [self setAccessibilityRole:NSAccessibilityImageRole];
        [self setAccessibilityLabel:@"Transducer waveform"];
    }
    return self;
}
- (NSString *)accessibilityRole { return NSAccessibilityImageRole; }
- (id)accessibilityValue { return self.active ? @"Drive active" : @"Standby"; }
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMFillRoundedRect(b, 5, [BMTheme colorWithHex:@"07090C"], [[NSColor whiteColor] colorWithAlphaComponent:0.08], 1.0);
    CGFloat labelH = 12.0;
    NSRect grid = NSMakeRect(NSMinX(b) + 4, NSMinY(b) + 4, NSWidth(b) - 8, NSHeight(b) - labelH - 5);
    for (NSInteger i = 1; i < 3; i++) {
        [[[BMTheme hairline] colorWithAlphaComponent:0.55] setFill];
        BMFillRect(NSMakeRect(NSMinX(grid), NSMinY(grid) + NSHeight(grid) * i / 3.0, NSWidth(grid), 1));
    }
    for (NSInteger i = 1; i < 8; i++) {
        [[[BMTheme hairline] colorWithAlphaComponent:0.35] setFill];
        BMFillRect(NSMakeRect(NSMinX(grid) + NSWidth(grid) * i / 8.0, NSMinY(grid), 1, NSHeight(grid)));
    }
    BMSimulationEngine *e = self.engine;
    BOOL on = self.active;
    CGFloat amp = 0.0;
    if (on) {
        CGFloat p = 0.6;
        if (e.session.recipe) {
            NSInteger set = [e currentParameterSet];
            p = (set == 2) ? e.session.recipe.power2 : e.session.recipe.power1;
        }
        if (e.ultrasonicTestProgress > 0) {
            amp = 0.85 * sin(M_PI * MIN(1.0, e.ultrasonicTestProgress));
        } else {
            amp = fmax(0.25, MIN(1.0, p / 1.2));
        }
    }
    if (amp > 0.01) {
        CGFloat t = (CGFloat)CACurrentMediaTime();
        NSBezierPath *p = [NSBezierPath bezierPath];
        CGFloat midY = NSMidY(grid), h = NSHeight(grid) * 0.46;
        NSInteger N = 56;
        for (NSInteger i = 0; i <= N; i++) {
            CGFloat u = (CGFloat)i / (CGFloat)N;
            CGFloat env = sin(M_PI * u);
            CGFloat y = midY + sin(u * 26.0 - t * 46.0) * env * amp * h;
            CGFloat x = NSMinX(grid) + u * NSWidth(grid);
            if (i == 0) [p moveToPoint:NSMakePoint(x, y)]; else [p lineToPoint:NSMakePoint(x, y)];
        }
        [[BMTheme amber] setStroke];
        p.lineWidth = 1.5;
        p.lineJoinStyle = NSLineJoinStyleRound;
        [p stroke];
        BMDrawGlow(NSMakePoint(NSMaxX(b) - 16, NSMaxY(b) - 7), 12, [BMTheme amber], 0.45);
    } else {
        NSBezierPath *line = [NSBezierPath bezierPath];
        [line moveToPoint:NSMakePoint(NSMinX(grid) + 2, NSMidY(grid))];
        [line lineToPoint:NSMakePoint(NSMaxX(grid) - 2, NSMidY(grid))];
        [[[BMTheme textDim] colorWithAlphaComponent:0.5] setStroke];
        line.lineWidth = 1.0;
        [line stroke];
    }
    NSColor *lc = on ? [BMTheme amber] : [[BMTheme textDim] colorWithAlphaComponent:0.85];
    BMDrawText(on ? @"62.5 kHz" : @"STANDBY", NSMakeRect(NSMinX(b) + 7, NSMaxY(b) - labelH - 1, 64, 10), [BMTheme monoFont:7.5 weight:NSFontWeightMedium], lc, NSTextAlignmentLeft);
    if (on) BMDrawText(@"DRIVE", NSMakeRect(NSMaxX(b) - 46, NSMaxY(b) - labelH - 1, 39, 10), [BMTheme monoFont:7 weight:NSFontWeightSemibold], [BMTheme amber], NSTextAlignmentRight);
}
@end

#pragma mark - Console

@interface BMConsoleView ()
@property (nonatomic, strong) BMPushButton *powerButton;
@property (nonatomic, strong) BMLamp *pllLamp;
@property (nonatomic, strong) BMMushroomButton *estopButton;
@property (nonatomic, strong) BMPushButton *usButton;
@property (nonatomic, strong) BMWaveformView *waveform;
@property (nonatomic, strong) BMRotarySwitch *rangeSwitch;

@property (nonatomic, strong) BMKnob *p1Knob, *t1Knob, *f1Knob;
@property (nonatomic, strong) BMLEDDisplay *p1LED, *t1LED, *f1LED;
@property (nonatomic, strong) BMKnob *p2Knob, *t2Knob, *f2Knob;
@property (nonatomic, strong) BMLEDDisplay *p2LED, *t2LED, *f2LED;
@property (nonatomic, strong) BMKnob *tempKnob;
@property (nonatomic, strong) BMLEDDisplay *tempLED;
@property (nonatomic, strong) BMToggleSwitch *heaterToggle, *vacuumToggle, *lampToggle;
@property (nonatomic, strong) BMAnalogMeter *vacuumGauge;
@property (nonatomic, strong) BMKnob *tailKnob, *loopKnob, *pullKnob;
@property (nonatomic, strong) BMLEDDisplay *tailLED, *loopLED, *pullLED;
@property (nonatomic, strong) BMPushButton *jogButton;
@property (nonatomic, strong) BMRotarySwitch *spoolSwitch;
@property (nonatomic, strong) BMRotarySwitch *stitchSwitch;
@property (nonatomic, strong) BMToggleSwitch *stitchToggle, *rampToggle, *assistToggle;
@property (nonatomic, strong) BMKnob *rampKnob;
@property (nonatomic, strong) BMLEDDisplay *rampLED;
@property (nonatomic, strong) BMPushButton *leverButton, *abortButton, *clearButton;
@property (nonatomic, strong) BMLamp *wireLamp, *bondLamp, *vacLamp, *tempLamp, *toolLamp, *estopLamp;
@property (nonatomic, copy) NSString *lastRecipeID;
@end

@implementation BMConsoleView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _lastRecipeID = @"";
        [self buildControls];
    }
    return self;
}

- (BOOL)isFlipped { return YES; }

- (BMLEDDisplay *)ledDigits:(NSInteger)digits unit:(NSString *)unit accent:(NSColor *)accent {
    return [[BMLEDDisplay alloc] initWithDigits:digits unit:unit accent:accent];
}

- (BMKnob *)knobMin:(CGFloat)mn max:(CGFloat)mx step:(CGFloat)step value:(CGFloat)value accent:(NSColor *)accent {
    BMKnob *k = [[BMKnob alloc] initWithFrame:NSZeroRect];
    k.minValue = mn; k.maxValue = mx; k.step = step; k.fineStep = step / 10.0; k.value = value; k.defaultValue = value;
    k.accent = accent;
    [self addSubview:k];
    return k;
}

- (void)buildControls {
    __weak BMConsoleView *ws = self;

    // Header
    _powerButton = [[BMPushButton alloc] initWithTitle:@"POWER" style:BMPushButtonStyleDark];
    _powerButton.toolTip = @"Main power key (⌘P)";
    _powerButton.onPress = ^{ BMSimulationEngine *e = ws.engine; if (e) [e powerKey]; };
    [self addSubview:_powerButton];
    _pllLamp = [[BMLamp alloc] initWithColor:[BMTheme green]];
    _pllLamp.toolTip = @"Ultrasonic generator PLL lock";
    [self addSubview:_pllLamp];
    _estopButton = [[BMMushroomButton alloc] initWithFrame:NSZeroRect];
    _estopButton.onPress = ^{
        BMSimulationEngine *e = ws.engine; if (!e) return;
        if (e.estop) { [e resetEmergencyStop]; if (ws.onToast) ws.onToast(@"E-stop reset · power off"); }
        else { [e emergencyStop]; if (ws.onToast) ws.onToast(@"EMERGENCY STOP · outputs disabled"); }
    };
    [self addSubview:_estopButton];

    // Transducer
    _usButton = [[BMPushButton alloc] initWithTitle:@"U/S TEST" style:BMPushButtonStyleDark];
    _usButton.toolTip = @"Fire a 100 ms ultrasonic burst in air";
    _usButton.onPress = ^{
        BMSimulationEngine *e = ws.engine; if (!e) return;
        if (!e.powerOn) { if (ws.onToast) ws.onToast(@"Power is off"); return; }
        if (e.estop) { if (ws.onToast) ws.onToast(@"Emergency stop engaged"); return; }
        if (e.bonding) { if (ws.onToast) ws.onToast(@"Bond sequence in progress"); return; }
        [e runUltrasonicTest];
        if (ws.onToast) ws.onToast(@"Ultrasonic test · 62.5 kHz · 100 ms");
    };
    [self addSubview:_usButton];
    _waveform = [[BMWaveformView alloc] initWithFrame:NSZeroRect];
    _waveform.engine = self.engine;
    [self addSubview:_waveform];
    _rangeSwitch = [[BMRotarySwitch alloc] initWithPositions:@[@"LOW 1 W", @"HIGH 2 W"]];
    _rangeSwitch.toolTip = @"Ultrasonic power range: LOW 0–1 W, HIGH 0–2 W";
    _rangeSwitch.onChange = ^(NSInteger index) {
        BMConsoleView *s = ws; BMSimulationEngine *e = s.engine; if (!e || !e.session.recipe) return;
        BMRecipe *r = e.session.recipe;
        r.highPower = (index == 1);
        CGFloat maxP = r.highPower ? BMMachineLimits.maxPowerHigh : BMMachineLimits.maxPowerLow;
        if (r.power1 > maxP) r.power1 = maxP;
        if (r.power2 > maxP) r.power2 = maxP;
        [s refresh];
        if (s.onRecipeChanged) s.onRecipeChanged();
    };
    [self addSubview:_rangeSwitch];

    // 1st bond
    _p1Knob = [self knobMin:0 max:1 step:0.01 value:0.55 accent:[BMTheme amber]];
    _t1Knob = [self knobMin:10 max:400 step:1 value:45 accent:[BMTheme amber]];
    _f1Knob = [self knobMin:15 max:150 step:1 value:45 accent:[BMTheme amber]];
    _p2Knob = [self knobMin:0 max:1 step:0.01 value:0.48 accent:[BMTheme cyan]];
    _t2Knob = [self knobMin:10 max:400 step:1 value:40 accent:[BMTheme cyan]];
    _f2Knob = [self knobMin:15 max:150 step:1 value:40 accent:[BMTheme cyan]];
    _p1LED = [self ledDigits:4 unit:@"W" accent:[BMTheme amber]];
    _t1LED = [self ledDigits:3 unit:@"ms" accent:[BMTheme amber]];
    _f1LED = [self ledDigits:3 unit:@"g" accent:[BMTheme amber]];
    _p2LED = [self ledDigits:4 unit:@"W" accent:[BMTheme cyan]];
    _t2LED = [self ledDigits:3 unit:@"ms" accent:[BMTheme cyan]];
    _f2LED = [self ledDigits:3 unit:@"g" accent:[BMTheme cyan]];
    for (BMLEDDisplay *d in @[_p1LED, _t1LED, _f1LED, _p2LED, _t2LED, _f2LED]) [self addSubview:d];

    _p1Knob.onChange = ^(CGFloat v) { BMRecipe *r = ws.engine.session.recipe; if (r) r.power1 = v; if (ws.onRecipeChanged) ws.onRecipeChanged(); };
    _t1Knob.onChange = ^(CGFloat v) { BMRecipe *r = ws.engine.session.recipe; if (r) r.time1 = v; if (ws.onRecipeChanged) ws.onRecipeChanged(); };
    _f1Knob.onChange = ^(CGFloat v) { BMRecipe *r = ws.engine.session.recipe; if (r) r.force1 = v; if (ws.onRecipeChanged) ws.onRecipeChanged(); };
    _p2Knob.onChange = ^(CGFloat v) { BMRecipe *r = ws.engine.session.recipe; if (r) r.power2 = v; if (ws.onRecipeChanged) ws.onRecipeChanged(); };
    _t2Knob.onChange = ^(CGFloat v) { BMRecipe *r = ws.engine.session.recipe; if (r) r.time2 = v; if (ws.onRecipeChanged) ws.onRecipeChanged(); };
    _f2Knob.onChange = ^(CGFloat v) { BMRecipe *r = ws.engine.session.recipe; if (r) r.force2 = v; if (ws.onRecipeChanged) ws.onRecipeChanged(); };

    // Stage
    _tempKnob = [self knobMin:22 max:250 step:5 value:120 accent:[BMTheme cyan]];
    _tempKnob.toolTip = @"Stage setpoint 22–250 °C";
    _tempLED = [self ledDigits:3 unit:@"°C" accent:[BMTheme cyan]];
    [self addSubview:_tempLED];
    _tempKnob.onChange = ^(CGFloat v) {
        BMConsoleView *s = ws; BMSimulationEngine *e = s.engine; if (!e || !e.session.recipe) return;
        e.session.recipe.stageTempC = v;
        e.stageTempSet = v;
        if (s.onRecipeChanged) s.onRecipeChanged();
    };
    _heaterToggle = [[BMToggleSwitch alloc] initWithFrame:NSZeroRect];
    _heaterToggle.accent = [BMTheme amber];
    _heaterToggle.toolTip = @"Stage heater on/off";
    _heaterToggle.onChange = ^(BOOL on) { BMSimulationEngine *e = ws.engine; if (e && on != e.heaterOn) [e toggleHeater]; };
    [self addSubview:_heaterToggle];
    _vacuumToggle = [[BMToggleSwitch alloc] initWithFrame:NSZeroRect];
    _vacuumToggle.accent = [BMTheme cyan];
    _vacuumToggle.toolTip = @"Vacuum chuck pump on/off (needs ≥ 20 inHg)";
    _vacuumToggle.onChange = ^(BOOL on) { BMSimulationEngine *e = ws.engine; if (e && on != e.vacuumOn) [e toggleVacuum]; };
    [self addSubview:_vacuumToggle];
    _lampToggle = [[BMToggleSwitch alloc] initWithFrame:NSZeroRect];
    _lampToggle.accent = [BMTheme amber];
    _lampToggle.toolTip = @"Ring illuminator on/off";
    _lampToggle.onChange = ^(BOOL on) { BMSimulationEngine *e = ws.engine; if (e && on != e.lampOn) [e toggleLamp]; };
    [self addSubview:_lampToggle];
    _vacuumGauge = [[BMAnalogMeter alloc] initWithFrame:NSZeroRect];
    _vacuumGauge.minValue = 0; _vacuumGauge.maxValue = 30; _vacuumGauge.unit = @"inHg"; _vacuumGauge.label = @""; _vacuumGauge.decimals = 1; _vacuumGauge.accent = [BMTheme red];
    [self addSubview:_vacuumGauge];

    // Wire
    _tailKnob = [self knobMin:2 max:12 step:0.5 value:6 accent:[BMTheme amber]];
    _loopKnob = [self knobMin:3 max:15 step:0.5 value:8 accent:[BMTheme amber]];
    _pullKnob = [self knobMin:0 max:100 step:1 value:35 accent:[BMTheme amber]];
    _tailKnob.toolTip = @"Wire tail length 2–12 mil";
    _loopKnob.toolTip = @"Loop height 3–15 mil";
    _pullKnob.toolTip = @"Clamp pull-back 0–100 % (≥ 15 % severs the wire)";
    _tailLED = [self ledDigits:3 unit:@"mil" accent:[BMTheme amber]];
    _loopLED = [self ledDigits:3 unit:@"mil" accent:[BMTheme amber]];
    _pullLED = [self ledDigits:3 unit:@"%" accent:[BMTheme amber]];
    for (BMLEDDisplay *d in @[_tailLED, _loopLED, _pullLED]) [self addSubview:d];
    _tailKnob.onChange = ^(CGFloat v) {
        BMSimulationEngine *e = ws.engine; if (!e || !e.session.recipe) return;
        e.session.recipe.tailMil = v; e.wireTailMil = v;
        if (ws.onRecipeChanged) ws.onRecipeChanged();
    };
    _loopKnob.onChange = ^(CGFloat v) { BMRecipe *r = ws.engine.session.recipe; if (r) r.loopHeightMil = v; if (ws.onRecipeChanged) ws.onRecipeChanged(); };
    _pullKnob.onChange = ^(CGFloat v) { BMRecipe *r = ws.engine.session.recipe; if (r) r.pullbackPct = v; if (ws.onRecipeChanged) ws.onRecipeChanged(); };
    _jogButton = [[BMPushButton alloc] initWithTitle:@"FEED JOG" style:BMPushButtonStyleDark];
    _jogButton.toolTip = @"Feed fresh wire and reset the tail";
    _jogButton.onPress = ^{
        BMSimulationEngine *e = ws.engine; if (!e || !e.session.recipe) return;
        if (!e.powerOn || e.estop) { if (ws.onToast) ws.onToast(e.estop ? @"Emergency stop engaged" : @"Power is off"); return; }
        e.wireTailMil = e.session.recipe.tailMil;
        if (ws.onToast) ws.onToast([NSString stringWithFormat:@"Wire fed · tail %.1f mil", e.wireTailMil]);
        if (ws.onRecipeChanged) ws.onRecipeChanged();
    };
    [self addSubview:_jogButton];
    _spoolSwitch = [[BMRotarySwitch alloc] initWithPositions:@[@"12.7 µm", @"25 µm", @"50 µm"]];
    _spoolSwitch.toolTip = @"Wire diameter 12.7 / 25 / 50 µm (12.7–50.8 µm range)";
    _spoolSwitch.onChange = ^(NSInteger index) {
        BMSimulationEngine *e = ws.engine; if (!e || !e.session.recipe) return;
        static const CGFloat diameters[3] = {12.7, 25.0, 50.0};
        e.session.recipe.wireDiameterUM = diameters[MAX(0, MIN(2, index))];
        if (ws.onRecipeChanged) ws.onRecipeChanged();
    };
    [self addSubview:_spoolSwitch];

    // Sequence
    _stitchSwitch = [[BMRotarySwitch alloc] initWithPositions:@[@"1-2-2", @"1-1-2", @"1-2-1"]];
    _stitchSwitch.toolTip = @"Stitch pattern: 1-2-2, 1-1-2 or 1-2-1";
    _stitchSwitch.onChange = ^(NSInteger index) {
        BMSimulationEngine *e = ws.engine; if (!e || !e.session.recipe) return;
        static NSArray<NSString *> *modes = nil;
        if (!modes) modes = @[@"1-2-2", @"1-1-2", @"1-2-1"];
        e.session.recipe.stitchMode = modes[MAX(0, MIN(2, index))];
        [e selectNetAtIndex:e.selectedNetIndex];
        if (ws.onRecipeChanged) ws.onRecipeChanged();
    };
    [self addSubview:_stitchSwitch];
    _stitchToggle = [[BMToggleSwitch alloc] initWithFrame:NSZeroRect];
    _stitchToggle.accent = [BMTheme amber];
    _stitchToggle.toolTip = @"Enable stitch bonding";
    _stitchToggle.onChange = ^(BOOL on) {
        BMSimulationEngine *e = ws.engine; if (!e || !e.session.recipe) return;
        e.session.recipe.stitchEnabled = on;
        [e selectNetAtIndex:e.selectedNetIndex];
        if (ws.onRecipeChanged) ws.onRecipeChanged();
    };
    [self addSubview:_stitchToggle];
    _rampToggle = [[BMToggleSwitch alloc] initWithFrame:NSZeroRect];
    _rampToggle.accent = [BMTheme cyan];
    _rampToggle.toolTip = @"Force ramp on/off";
    _rampToggle.onChange = ^(BOOL on) {
        BMRecipe *r = ws.engine.session.recipe; if (r) r.rampEnabled = on;
        if (ws.onRecipeChanged) ws.onRecipeChanged();
    };
    [self addSubview:_rampToggle];
    _rampKnob = [self knobMin:20 max:120 step:5 value:60 accent:[BMTheme cyan]];
    _rampKnob.toolTip = @"Force ramp rate 20–120 ms";
    _rampKnob.onChange = ^(CGFloat v) { BMRecipe *r = ws.engine.session.recipe; if (r) r.rampMS = v; if (ws.onRecipeChanged) ws.onRecipeChanged(); };
    _rampLED = [self ledDigits:3 unit:@"ms" accent:[BMTheme cyan]];
    [self addSubview:_rampLED];
    _assistToggle = [[BMToggleSwitch alloc] initWithFrame:NSZeroRect];
    _assistToggle.accent = [BMTheme amber];
    _assistToggle.toolTip = @"Assisted staging — stage moves to the next pad automatically";
    _assistToggle.onChange = ^(BOOL on) { BMSimulationEngine *e = ws.engine; if (e) e.assistedStaging = on; };
    [self addSubview:_assistToggle];

    _leverButton = [[BMPushButton alloc] initWithTitle:@"HOLD TO BOND" style:BMPushButtonStylePrimary];
    _leverButton.holdBehavior = YES;
    _leverButton.subtitle = @"SPACE · release early to abort";
    _leverButton.toolTip = @"Hold to run the bond cycle; release before contact to abort";
    _leverButton.onHoldBegan = ^{
        BMSimulationEngine *e = ws.engine; if (!e) return;
        if (![e beginBond]) { if (ws.onToast) ws.onToast([e interlockReason]); }
    };
    _leverButton.onHoldEnded = ^{ BMSimulationEngine *e = ws.engine; if (e) [e endBondHold]; };
    [self addSubview:_leverButton];
    _abortButton = [[BMPushButton alloc] initWithTitle:@"ABORT" style:BMPushButtonStyleDark];
    _abortButton.toolTip = @"Abort the bond sequence (Esc)";
    _abortButton.onPress = ^{
        BMSimulationEngine *e = ws.engine; if (!e) return;
        if (e.bonding) [e abortBond]; else if (ws.onToast) ws.onToast(@"No bond in progress");
    };
    [self addSubview:_abortButton];

    // Faults
    _wireLamp = [[BMLamp alloc] initWithColor:[BMTheme amber]];
    _bondLamp = [[BMLamp alloc] initWithColor:[BMTheme red]];
    _vacLamp = [[BMLamp alloc] initWithColor:[BMTheme cyan]];
    _tempLamp = [[BMLamp alloc] initWithColor:[BMTheme orange]];
    _toolLamp = [[BMLamp alloc] initWithColor:[BMTheme violet]];
    _estopLamp = [[BMLamp alloc] initWithColor:[BMTheme red]];
    for (BMLamp *l in @[_wireLamp, _bondLamp, _vacLamp, _tempLamp, _toolLamp, _estopLamp]) [self addSubview:l];
    _clearButton = [[BMPushButton alloc] initWithTitle:@"CLEAR FAULT" style:BMPushButtonStyleGhost];
    _clearButton.toolTip = @"Clear the active fault (⇧⌘K)";
    _clearButton.onPress = ^{
        BMSimulationEngine *e = ws.engine; if (!e) return;
        if (e.estop) { if (ws.onToast) ws.onToast(@"Release the E-stop first"); return; }
        if (e.faults == BMFaultCodeNone && e.state != BMMachineStateFault) { if (ws.onToast) ws.onToast(@"No active fault"); return; }
        [e clearFault];
    };
    [self addSubview:_clearButton];
    [self configureAccessibility];
}

- (void)configureAccessibility {
    _powerButton.accessibilityIdentifier = @"console.power";
    _pllLamp.accessibilityIdentifier = @"console.pll";
    _pllLamp.accessibilityLabel = @"PLL lock";
    _estopButton.accessibilityIdentifier = @"console.estop";
    _usButton.accessibilityIdentifier = @"console.usTest";
    _waveform.accessibilityIdentifier = @"console.waveform";
    _rangeSwitch.accessibilityIdentifier = @"console.range";
    _rangeSwitch.accessibilityLabel = @"Power range";
    _p1Knob.accessibilityIdentifier = @"console.bond1.power";
    _p1Knob.accessibilityLabel = @"1st bond power";
    _t1Knob.accessibilityIdentifier = @"console.bond1.time";
    _t1Knob.accessibilityLabel = @"1st bond time";
    _f1Knob.accessibilityIdentifier = @"console.bond1.force";
    _f1Knob.accessibilityLabel = @"1st bond force";
    _p1LED.accessibilityIdentifier = @"console.bond1.powerLED";
    _p1LED.accessibilityLabel = @"1st bond power";
    _t1LED.accessibilityIdentifier = @"console.bond1.timeLED";
    _t1LED.accessibilityLabel = @"1st bond time";
    _f1LED.accessibilityIdentifier = @"console.bond1.forceLED";
    _f1LED.accessibilityLabel = @"1st bond force";
    _p2Knob.accessibilityIdentifier = @"console.bond2.power";
    _p2Knob.accessibilityLabel = @"2nd bond power";
    _t2Knob.accessibilityIdentifier = @"console.bond2.time";
    _t2Knob.accessibilityLabel = @"2nd bond time";
    _f2Knob.accessibilityIdentifier = @"console.bond2.force";
    _f2Knob.accessibilityLabel = @"2nd bond force";
    _p2LED.accessibilityIdentifier = @"console.bond2.powerLED";
    _p2LED.accessibilityLabel = @"2nd bond power";
    _t2LED.accessibilityIdentifier = @"console.bond2.timeLED";
    _t2LED.accessibilityLabel = @"2nd bond time";
    _f2LED.accessibilityIdentifier = @"console.bond2.forceLED";
    _f2LED.accessibilityLabel = @"2nd bond force";
    _tempKnob.accessibilityIdentifier = @"console.tempKnob";
    _tempKnob.accessibilityLabel = @"Stage temperature";
    _tempLED.accessibilityIdentifier = @"console.tempLED";
    _tempLED.accessibilityLabel = @"Stage temperature";
    _heaterToggle.accessibilityIdentifier = @"console.heater";
    _heaterToggle.accessibilityLabel = @"Stage heater";
    _vacuumToggle.accessibilityIdentifier = @"console.vacuum";
    _vacuumToggle.accessibilityLabel = @"Vacuum pump";
    _lampToggle.accessibilityIdentifier = @"console.lamp";
    _lampToggle.accessibilityLabel = @"Ring illuminator";
    _vacuumGauge.accessibilityIdentifier = @"console.vacuumGauge";
    _vacuumGauge.accessibilityLabel = @"Vacuum gauge";
    _tailKnob.accessibilityIdentifier = @"console.wire.tail";
    _tailKnob.accessibilityLabel = @"Tail length";
    _loopKnob.accessibilityIdentifier = @"console.wire.loop";
    _loopKnob.accessibilityLabel = @"Loop height";
    _pullKnob.accessibilityIdentifier = @"console.wire.pull";
    _pullKnob.accessibilityLabel = @"Pull-back";
    _tailLED.accessibilityIdentifier = @"console.wire.tailLED";
    _tailLED.accessibilityLabel = @"Tail length";
    _loopLED.accessibilityIdentifier = @"console.wire.loopLED";
    _loopLED.accessibilityLabel = @"Loop height";
    _pullLED.accessibilityIdentifier = @"console.wire.pullLED";
    _pullLED.accessibilityLabel = @"Pull-back";
    _jogButton.accessibilityIdentifier = @"console.jog";
    _spoolSwitch.accessibilityIdentifier = @"console.spool";
    _spoolSwitch.accessibilityLabel = @"Wire diameter";
    _stitchSwitch.accessibilityIdentifier = @"console.stitchMode";
    _stitchSwitch.accessibilityLabel = @"Stitch pattern";
    _stitchToggle.accessibilityIdentifier = @"console.stitchToggle";
    _stitchToggle.accessibilityLabel = @"Stitch enabled";
    _rampToggle.accessibilityIdentifier = @"console.rampToggle";
    _rampToggle.accessibilityLabel = @"Force ramp";
    _rampKnob.accessibilityIdentifier = @"console.rampKnob";
    _rampKnob.accessibilityLabel = @"Ramp rate";
    _rampLED.accessibilityIdentifier = @"console.rampLED";
    _rampLED.accessibilityLabel = @"Ramp rate";
    _assistToggle.accessibilityIdentifier = @"console.assistToggle";
    _assistToggle.accessibilityLabel = @"Assisted staging";
    _leverButton.accessibilityIdentifier = @"console.lever";
    _abortButton.accessibilityIdentifier = @"console.abort";
    _clearButton.accessibilityIdentifier = @"console.clearFault";
    _wireLamp.accessibilityIdentifier = @"console.fault.wire";
    _wireLamp.accessibilityLabel = @"Wire fault";
    _bondLamp.accessibilityIdentifier = @"console.fault.bond";
    _bondLamp.accessibilityLabel = @"Bond fault";
    _vacLamp.accessibilityIdentifier = @"console.fault.vacuum";
    _vacLamp.accessibilityLabel = @"Vacuum fault";
    _tempLamp.accessibilityIdentifier = @"console.fault.temp";
    _tempLamp.accessibilityLabel = @"Temperature fault";
    _toolLamp.accessibilityIdentifier = @"console.fault.tool";
    _toolLamp.accessibilityLabel = @"Tool fault";
    _estopLamp.accessibilityIdentifier = @"console.fault.estop";
    _estopLamp.accessibilityLabel = @"E-stop fault";
}

- (BOOL)isAccessibilityElement { return NO; }

- (NSArray *)accessibilityChildren {
    NSMutableArray *children = [NSMutableArray arrayWithArray:BMAccessibilityRealChildren(self)];
    BMSimulationEngine *e = self.engine;
    [children addObject:BMMakeAXStaticText(@"BOND CONSOLE", @"console.header", BMScreenRectFromViewRect(self, NSMakeRect(14, 9, 96, 16)))];
    [children addObject:BMMakeAXStaticText([NSString stringWithFormat:@"SET %.0f° · ACT %.0f°", e ? e.stageTempSet : 120.0, e ? e.stageTempActual : 22.0], @"console.stageTemp", BMScreenRectFromViewRect(self, NSMakeRect(14, kStageY + 100, 104, 12)))];
    [children addObject:BMMakeAXStaticText([NSString stringWithFormat:@"%.0f%% left", e ? e.spoolRemainingPct : 82.0], @"console.spoolLeft", BMScreenRectFromViewRect(self, NSMakeRect(246, kWireY + 124, 80, 11)))];
    return BMAccessibilityCacheChildren(self, children);
}

- (id)accessibilityHitTest:(NSPoint)point {
    id hit = BMAccessibilityVirtualHitTest(self, point);
    if (hit) return hit;
    return [super accessibilityHitTest:point];
}

- (void)setEngine:(BMSimulationEngine *)engine {
    _engine = engine;
    _waveform.engine = engine;
    [self refresh];
}

- (void)layout {
    [super layout];
    // Header
    self.powerButton.frame = NSMakeRect(112, 10, 84, 28);
    self.pllLamp.frame = NSMakeRect(204, 17, 14, 14);
    self.estopButton.frame = NSMakeRect(304, 2, 60, 44);
    // Transducer
    self.usButton.frame = NSMakeRect(12, kTransY + 10, 96, 32);
    self.waveform.frame = NSMakeRect(114, kTransY + 9, 140, 34);
    self.rangeSwitch.frame = NSMakeRect(260, kTransY + 11, 100, 30);
    // Bond sections
    NSArray<BMKnob *> *b1 = @[self.p1Knob, self.t1Knob, self.f1Knob];
    NSArray<BMLEDDisplay *> *d1 = @[self.p1LED, self.t1LED, self.f1LED];
    NSArray<BMKnob *> *b2 = @[self.p2Knob, self.t2Knob, self.f2Knob];
    NSArray<BMLEDDisplay *> *d2 = @[self.p2LED, self.t2LED, self.f2LED];
    for (NSInteger i = 0; i < 3; i++) {
        CGFloat x = 12 + i * 116;
        b1[i].frame = NSMakeRect(x + 64, kFirstY + 18, 44, 44);
        d1[i].frame = NSMakeRect(x + 4, kFirstY + 66, 104, 28);
        b2[i].frame = NSMakeRect(x + 64, kSecondY + 18, 44, 44);
        d2[i].frame = NSMakeRect(x + 4, kSecondY + 66, 104, 28);
    }
    // Stage
    self.tempKnob.frame = NSMakeRect(116, kStageY + 20, 44, 44);
    self.tempLED.frame = NSMakeRect(14, kStageY + 66, 100, 28);
    self.vacuumGauge.frame = NSMakeRect(122, kStageY + 58, 100, 62);
    self.heaterToggle.frame = NSMakeRect(304, kStageY + 20, 48, 26);
    self.vacuumToggle.frame = NSMakeRect(304, kStageY + 50, 48, 26);
    self.lampToggle.frame = NSMakeRect(304, kStageY + 80, 48, 26);
    // Wire
    NSArray<BMKnob *> *bw = @[self.tailKnob, self.loopKnob, self.pullKnob];
    NSArray<BMLEDDisplay *> *dw = @[self.tailLED, self.loopLED, self.pullLED];
    for (NSInteger i = 0; i < 3; i++) {
        CGFloat x = 12 + i * 116;
        bw[i].frame = NSMakeRect(x + 64, kWireY + 18, 44, 44);
        dw[i].frame = NSMakeRect(x + 4, kWireY + 66, 104, 28);
    }
    self.jogButton.frame = NSMakeRect(12, kWireY + 104, 92, 28);
    self.spoolSwitch.frame = NSMakeRect(112, kWireY + 103, 124, 30);
    // Sequence
    self.stitchSwitch.frame = NSMakeRect(56, kSeqY + 22, 104, 30);
    self.stitchToggle.frame = NSMakeRect(216, kSeqY + 24, 44, 24);
    self.rampToggle.frame = NSMakeRect(312, kSeqY + 24, 44, 24);
    self.rampKnob.frame = NSMakeRect(78, kSeqY + 56, 38, 38);
    self.rampLED.frame = NSMakeRect(122, kSeqY + 60, 88, 28);
    self.assistToggle.frame = NSMakeRect(310, kSeqY + 58, 44, 24);
    self.leverButton.frame = NSMakeRect(12, kSeqY + 96, 236, 38);
    self.abortButton.frame = NSMakeRect(256, kSeqY + 98, 100, 34);
    // Faults
    self.clearButton.frame = NSMakeRect(274, kFaultY + 5, 86, 20);
    NSArray<BMLamp *> *lamps = @[self.wireLamp, self.bondLamp, self.vacLamp, self.tempLamp, self.toolLamp, self.estopLamp];
    for (NSInteger i = 0; i < (NSInteger)lamps.count; i++) {
        CGFloat cx = 14 + 28 + i * 56;
        lamps[i].frame = NSMakeRect(cx - 9, kFaultY + 25, 18, 18);
    }
}

- (void)setKnob:(BMKnob *)knob value:(CGFloat)value max:(CGFloat)max {
    knob.maxValue = max;
    if (!knob.tracking) [knob setValue:value notify:NO];
    [knob setNeedsDisplay:YES];
}

- (void)refresh {
    BMSimulationEngine *e = self.engine;
    BMSession *session = e.session;
    BMRecipe *r = session.recipe;
    BOOL on = e.powerOn && !e.estop;
    BOOL idle = on && !e.bonding;
    if (!r) return;

    // defaults follow built-in recipe
    if (![self.lastRecipeID isEqualToString:r.identifier]) {
        self.lastRecipeID = r.identifier ?: @"";
        BMRecipe *lib = [BMRecipeLibrary recipeWithIdentifier:r.identifier];
        if (lib) {
            self.p1Knob.defaultValue = lib.power1; self.t1Knob.defaultValue = lib.time1; self.f1Knob.defaultValue = lib.force1;
            self.p2Knob.defaultValue = lib.power2; self.t2Knob.defaultValue = lib.time2; self.f2Knob.defaultValue = lib.force2;
            self.tempKnob.defaultValue = lib.stageTempC; self.tailKnob.defaultValue = lib.tailMil; self.loopKnob.defaultValue = lib.loopHeightMil;
            self.pullKnob.defaultValue = lib.pullbackPct; self.rampKnob.defaultValue = lib.rampMS;
        }
    }

    CGFloat maxP = r.highPower ? BMMachineLimits.maxPowerHigh : BMMachineLimits.maxPowerLow;
    [self setKnob:self.p1Knob value:r.power1 max:maxP];
    [self setKnob:self.t1Knob value:r.time1 max:400];
    [self setKnob:self.f1Knob value:r.force1 max:150];
    [self setKnob:self.p2Knob value:r.power2 max:maxP];
    [self setKnob:self.t2Knob value:r.time2 max:400];
    [self setKnob:self.f2Knob value:r.force2 max:150];
    [self setKnob:self.tempKnob value:r.stageTempC max:250];
    [self setKnob:self.tailKnob value:r.tailMil max:12];
    [self setKnob:self.loopKnob value:r.loopHeightMil max:15];
    [self setKnob:self.pullKnob value:r.pullbackPct max:100];
    [self setKnob:self.rampKnob value:r.rampMS max:120];

    self.p1LED.text = [NSString stringWithFormat:@"%.2f", r.power1];
    self.t1LED.text = [NSString stringWithFormat:@"%.0f", r.time1];
    self.f1LED.text = [NSString stringWithFormat:@"%.0f", r.force1];
    self.p2LED.text = [NSString stringWithFormat:@"%.2f", r.power2];
    self.t2LED.text = [NSString stringWithFormat:@"%.0f", r.time2];
    self.f2LED.text = [NSString stringWithFormat:@"%.0f", r.force2];
    self.tempLED.text = [NSString stringWithFormat:@"%.0f", r.stageTempC];
    self.tailLED.text = [NSString stringWithFormat:@"%.1f", r.tailMil];
    self.loopLED.text = [NSString stringWithFormat:@"%.1f", r.loopHeightMil];
    self.pullLED.text = [NSString stringWithFormat:@"%.0f", r.pullbackPct];
    self.rampLED.text = [NSString stringWithFormat:@"%.0f", r.rampMS];
    for (BMLEDDisplay *d in @[self.p1LED, self.t1LED, self.f1LED, self.p2LED, self.t2LED, self.f2LED, self.tempLED, self.tailLED, self.loopLED, self.pullLED, self.rampLED]) {
        d.enabled = on;
    }

    self.powerButton.style = e.powerOn ? BMPushButtonStyleDark : BMPushButtonStylePrimary;
    self.powerButton.title = e.powerOn ? @"POWER ON" : @"POWER";
    self.pllLamp.on = e.pllLocked;
    self.estopButton.engaged = e.estop;

    // knobs enabled states
    BOOL canEdit = on && !e.bonding;
    for (BMKnob *k in @[self.p1Knob, self.t1Knob, self.f1Knob, self.p2Knob, self.t2Knob, self.f2Knob, self.tempKnob, self.tailKnob, self.loopKnob, self.pullKnob, self.rampKnob]) {
        k.enabled = canEdit;
    }
    self.rangeSwitch.enabled = canEdit;
    self.rangeSwitch.selectedIndex = r.highPower ? 1 : 0;
    self.spoolSwitch.enabled = canEdit;
    NSInteger spoolIdx = 1;
    if (r.wireDiameterUM < 18.0) spoolIdx = 0; else if (r.wireDiameterUM > 37.0) spoolIdx = 2;
    self.spoolSwitch.selectedIndex = spoolIdx;
    self.stitchSwitch.enabled = canEdit;
    self.stitchSwitch.selectedIndex = [@[@"1-2-2", @"1-1-2", @"1-2-1"] indexOfObject:r.stitchMode] == NSNotFound ? 0 : [@[@"1-2-2", @"1-1-2", @"1-2-1"] indexOfObject:r.stitchMode];
    [self.stitchSwitch setNeedsDisplay:YES];

    self.usButton.enabled = idle;
    self.jogButton.enabled = idle;
    self.stitchToggle.enabled = canEdit;
    [self.stitchToggle setOn:r.stitchEnabled notify:NO];
    self.rampToggle.enabled = canEdit;
    [self.rampToggle setOn:r.rampEnabled notify:NO];
    self.rampKnob.enabled = canEdit && r.rampEnabled;
    self.assistToggle.enabled = canEdit;
    [self.assistToggle setOn:e.assistedStaging notify:NO];
    self.leverButton.enabled = on && !e.estop;
    self.abortButton.enabled = on && e.bonding;
    self.heaterToggle.enabled = idle;
    [self.heaterToggle setOn:e.heaterOn notify:NO];
    self.vacuumToggle.enabled = idle;
    [self.vacuumToggle setOn:e.vacuumOn notify:NO];
    self.lampToggle.enabled = idle;
    [self.lampToggle setOn:e.lampOn notify:NO];
    self.vacuumGauge.value = [BMMachineLimits clamp:e.vacuumInHg / 30.0 min:0 max:1];
    self.clearButton.enabled = !e.estop && (e.faults != BMFaultCodeNone || e.state == BMMachineStateFault);

    self.wireLamp.on = (e.faults & BMFaultCodeWire) != 0;
    self.bondLamp.on = (e.faults & BMFaultCodeBond) != 0;
    self.vacLamp.on = (e.faults & BMFaultCodeVacuum) != 0 || (e.sampleLoaded && e.powerOn && (!e.vacuumOn || e.vacuumInHg < 20.0));
    self.tempLamp.on = (e.faults & BMFaultCodeTemperature) != 0;
    self.toolLamp.on = (e.faults & BMFaultCodeTool) != 0 || (e.faults & BMFaultCodeSpool) != 0;
    self.estopLamp.on = e.estop || (e.faults & BMFaultCodeEmergency) != 0;
    self.waveform.engine = e;
    self.waveform.active = (e.ultrasonicTestProgress > 0.0) || e.ultrasonicOn;
    [self.waveform setNeedsDisplay:YES];
    [self setNeedsDisplay:YES];
}

- (void)tick {
    BMSimulationEngine *e = self.engine;
    BOOL active = e && ((e.ultrasonicTestProgress > 0.0) || e.ultrasonicOn);
    if (active || self.waveform.active) {
        self.waveform.active = active;
        [self.waveform setNeedsDisplay:YES];
    }
}

#pragma mark - Drawing

- (void)drawSectionAtY:(CGFloat)y height:(CGFloat)h title:(NSString *)title right:(NSString *)right {
    NSRect r = NSMakeRect(8, y + 4, NSWidth(self.bounds) - 16, h - 8);
    BMFillRoundedRect(r, 8, [[BMTheme colorWithHex:@"141920"] colorWithAlphaComponent:0.92], [[NSColor whiteColor] colorWithAlphaComponent:0.06], 1.0);
    if (title.length) BMDrawTrackingText(title, NSMakeRect(18, y + 11, 200, 13), [BMTheme labelFont:9.5], [BMTheme text], 1.4, NSTextAlignmentLeft);
    if (right.length) BMDrawText(right, NSMakeRect(NSWidth(self.bounds) - 180, y + 10, 164, 13), [BMTheme monoFont:8 weight:NSFontWeightMedium], [[BMTheme textDim] colorWithAlphaComponent:0.8], NSTextAlignmentRight);
    if (!title.length && !right.length) return;
    if (![title isEqualToString:@"FAULTS"]) {
        [[[BMTheme hairline] colorWithAlphaComponent:0.55] setFill];
        BMFillRect(NSMakeRect(18, y + 25, NSWidth(self.bounds) - 36, 1));
    } else {
        [[[BMTheme hairline] colorWithAlphaComponent:0.55] setFill];
        BMFillRect(NSMakeRect(18, y + 25, 240, 1));
    }
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMFillGradient(b, @[[BMTheme colorWithHex:@"12161B"], [BMTheme colorWithHex:@"0C0F13"]], -90);
    // subtle vertical brushed texture
    for (NSInteger x = 0; x < (NSInteger)NSWidth(b); x += 3) {
        [[[NSColor whiteColor] colorWithAlphaComponent:0.012] setFill];
        BMFillRect(NSMakeRect(x, 0, 1, NSHeight(b)));
    }
    [[[BMTheme hairline] colorWithAlphaComponent:0.9] setFill];
    BMFillRect(NSMakeRect(0, 0, 1, NSHeight(b)));

    BMSimulationEngine *e = self.engine;

    // Header
    BMDrawTrackingText(@"BOND CONSOLE", NSMakeRect(14, 9, 96, 16), [BMTheme displayFont:10.5 weight:NSFontWeightBold], [BMTheme text], 0.6, NSTextAlignmentLeft);
    BMDrawTrackingText(@"BM-01", NSMakeRect(14, 26, 100, 11), [BMTheme labelFont:7.5], [BMTheme textDim], 1.2, NSTextAlignmentLeft);
    BMDrawTrackingText(@"PLL", NSMakeRect(222, 18, 34, 12), [BMTheme labelFont:8.5], (e && e.pllLocked) ? [BMTheme green] : [BMTheme textDim], 1.0, NSTextAlignmentLeft);
    [[[BMTheme hairline] colorWithAlphaComponent:0.8] setFill];
    BMFillRect(NSMakeRect(10, kHeaderH - 1, NSWidth(b) - 20, 1));

    // Transducer
    [self drawSectionAtY:kTransY height:kTransH title:@"" right:@""];
    // 1st bond
    [self drawSectionAtY:kFirstY height:kBondH title:@"1ST BOND" right:@"CHIP PAD"];
    NSArray<NSString *> *labels = @[@"POWER", @"TIME", @"FORCE"];
    NSArray<NSString *> *subs = @[@"0–1 W", @"10–400 ms", @"15–150 g"];
    for (NSInteger i = 0; i < 3; i++) {
        CGFloat x = 12 + i * 116;
        BMDrawTrackingText(labels[i], NSMakeRect(x + 4, kFirstY + 29, 62, 12), [BMTheme labelFont:8.5], [BMTheme textDim], 1.0, NSTextAlignmentLeft);
        BMDrawText(subs[i], NSMakeRect(x + 4, kFirstY + 43, 62, 11), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [[BMTheme textDim] colorWithAlphaComponent:0.65], NSTextAlignmentLeft);
    }
    // 2nd bond
    [self drawSectionAtY:kSecondY height:kBondH title:@"2ND BOND" right:@"LINE PAD"];
    NSArray<NSString *> *subs2 = @[@"0–1 W", @"10–400 ms", @"15–150 g"];
    for (NSInteger i = 0; i < 3; i++) {
        CGFloat x = 12 + i * 116;
        BMDrawTrackingText(labels[i], NSMakeRect(x + 4, kSecondY + 29, 62, 12), [BMTheme labelFont:8.5], [BMTheme textDim], 1.0, NSTextAlignmentLeft);
        BMDrawText(subs2[i], NSMakeRect(x + 4, kSecondY + 43, 62, 11), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [[BMTheme textDim] colorWithAlphaComponent:0.65], NSTextAlignmentLeft);
    }
    // Stage
    [self drawSectionAtY:kStageY height:kStageH title:@"STAGE" right:@"VACUUM CHUCK · HEATER"];
    BMDrawTrackingText(@"TEMPERATURE", NSMakeRect(16, kStageY + 31, 96, 12), [BMTheme labelFont:8.5], [BMTheme textDim], 1.0, NSTextAlignmentLeft);
    BMDrawText(@"22–250 °C", NSMakeRect(16, kStageY + 45, 90, 11), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [[BMTheme textDim] colorWithAlphaComponent:0.65], NSTextAlignmentLeft);
    BMDrawText([NSString stringWithFormat:@"SET %.0f° · ACT %.0f°", e ? e.stageTempSet : 120.0, e ? e.stageTempActual : 22.0], NSMakeRect(14, kStageY + 100, 104, 12), [BMTheme monoFont:7.8 weight:NSFontWeightMedium], (e && e.heaterOn) ? [BMTheme amber] : [BMTheme textDim], NSTextAlignmentLeft);
    BMDrawTrackingText(@"HEATER", NSMakeRect(232, kStageY + 27, 70, 12), [BMTheme labelFont:8.5], [BMTheme textDim], 0.9, NSTextAlignmentLeft);
    BMDrawTrackingText(@"VACUUM", NSMakeRect(232, kStageY + 57, 70, 12), [BMTheme labelFont:8.5], [BMTheme textDim], 0.9, NSTextAlignmentLeft);
    BMDrawTrackingText(@"LAMP", NSMakeRect(232, kStageY + 87, 70, 12), [BMTheme labelFont:8.5], [BMTheme textDim], 0.9, NSTextAlignmentLeft);

    // Wire
    [self drawSectionAtY:kWireY height:kWireH title:@"WIRE · LOOP" right:@"ALUMINIUM SPOOL"];
    NSArray<NSString *> *wLabels = @[@"TAIL LENGTH", @"LOOP HEIGHT", @"PULL-BACK"];
    NSArray<NSString *> *wSubs = @[@"2–12 mil", @"3–15 mil", @"≥ 15 % severs"];
    for (NSInteger i = 0; i < 3; i++) {
        CGFloat x = 12 + i * 116;
        BMDrawTrackingText(wLabels[i], NSMakeRect(x + 4, kWireY + 29, 66, 12), [BMTheme labelFont:7.8], [BMTheme textDim], 0.3, NSTextAlignmentLeft);
        BMDrawText(wSubs[i], NSMakeRect(x + 4, kWireY + 43, 62, 11), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [[BMTheme textDim] colorWithAlphaComponent:0.65], NSTextAlignmentLeft);
    }
    BMDrawTrackingText(@"SPOOL Ø", NSMakeRect(246, kWireY + 111, 56, 12), [BMTheme labelFont:8], [BMTheme textDim], 0.8, NSTextAlignmentLeft);
    BMDrawText([NSString stringWithFormat:@"%.0f%% left", e ? e.spoolRemainingPct : 82.0], NSMakeRect(246, kWireY + 124, 80, 11), [BMTheme monoFont:8 weight:NSFontWeightMedium], (e && e.spoolRemainingPct < 12.0) ? [BMTheme red] : [BMTheme green], NSTextAlignmentLeft);

    // Sequence
    [self drawSectionAtY:kSeqY height:kSeqH title:@"SEQUENCE" right:@"STITCH · RAMP · LEVER"];
    BMDrawTrackingText(@"STITCH", NSMakeRect(16, kSeqY + 31, 42, 12), [BMTheme labelFont:8], [BMTheme textDim], 0.8, NSTextAlignmentLeft);
    BMDrawTrackingText(@"ENABLE", NSMakeRect(166, kSeqY + 31, 46, 12), [BMTheme labelFont:8], [BMTheme textDim], 0.8, NSTextAlignmentLeft);
    BMDrawTrackingText(@"RAMP", NSMakeRect(270, kSeqY + 31, 38, 12), [BMTheme labelFont:8], [BMTheme textDim], 0.8, NSTextAlignmentLeft);
    BMDrawTrackingText(@"RAMP RATE", NSMakeRect(16, kSeqY + 67, 60, 12), [BMTheme labelFont:8], [BMTheme textDim], 0.8, NSTextAlignmentLeft);
    BMDrawText(@"20–120 ms", NSMakeRect(16, kSeqY + 79, 60, 11), [BMTheme textFont:8 weight:NSFontWeightRegular], [[BMTheme textDim] colorWithAlphaComponent:0.65], NSTextAlignmentLeft);
    BMDrawTrackingText(@"ASSIST", NSMakeRect(222, kSeqY + 67, 56, 12), [BMTheme labelFont:8], [BMTheme textDim], 0.8, NSTextAlignmentLeft);

    // Faults
    [self drawSectionAtY:kFaultY height:kFaultH title:@"FAULTS" right:@""];
    NSArray<NSString *> *fNames = @[@"WIRE", @"BOND", @"VACUUM", @"TEMP", @"TOOL", @"E-STOP"];
    for (NSInteger i = 0; i < (NSInteger)fNames.count; i++) {
        CGFloat cx = 14 + 28 + i * 56;
        BMDrawTrackingText(fNames[i], NSMakeRect(cx - 26, kFaultY + 43, 52, 11), [BMTheme labelFont:7.5], [BMTheme textDim], 0.6, NSTextAlignmentCenter);
    }
    // bottom edge
    [[[BMTheme hairline] colorWithAlphaComponent:0.7] setFill];
    BMFillRect(NSMakeRect(12, NSHeight(b) - 4, NSWidth(b) - 24, 1));
}

@end
