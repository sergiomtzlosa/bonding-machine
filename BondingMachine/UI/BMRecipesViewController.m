#import "BMRecipesViewController.h"
#import "BMTheme.h"
#import "BMUIKit.h"
#import "BMControls.h"
#import "BMBondPhysics.h"
#import "BMStore.h"
#import "BMAccessibility.h"
#import <math.h>

static const CGFloat kRecW = 820.0, kRecH = 816.0;
static const NSInteger kRecVisibleRows = 8;

static NSRect BMRR(NSRect r, CGFloat x, CGFloat y, CGFloat w, CGFloat h) {
    return NSMakeRect(r.origin.x + x, r.origin.y + y, w, h);
}

static NSString *BMAppliedIdentifier(BMSimulationEngine *engine) {
    return engine.session.recipe.identifier ?: @"";
}

@interface BMRecipesViewController ()
@property (nonatomic, copy) NSString *selectedIdentifier;
@property (nonatomic, strong, nullable) BMRecipe *editingRecipe;
@property (nonatomic, assign) BOOL editable;
@property (nonatomic, assign) NSInteger listScroll;
@property (nonatomic, assign) NSTimeInterval lastReadOnlyToast;
@property (nonatomic, assign) BOOL syncing;

@property (nonatomic, strong) BMKnob *p1Knob, *t1Knob, *f1Knob, *p2Knob, *t2Knob, *f2Knob;
@property (nonatomic, strong) BMKnob *stageKnob, *rampKnob, *loopKnob, *tailKnob, *pullbackKnob;
@property (nonatomic, strong) BMToggleSwitch *rampToggle, *highPowerToggle, *stitchToggle;
@property (nonatomic, strong) BMRotarySwitch *diameterRotary, *materialRotary, *stitchRotary;
@property (nonatomic, strong) BMDonutView *donut;
@property (nonatomic, strong) BMPushButton *applyButton, *duplicateButton, *saveButton, *revertButton;
- (void)drawWorkspace;
- (void)handleClickAtPoint:(NSPoint)p;
- (void)handleScroll:(NSEvent *)event atPoint:(NSPoint)p;
- (NSArray<BMRecipe *> *)allRecipes;
- (NSRect)listRowRectForRow:(NSInteger)row;
- (CGFloat)predictedQualityForRecipe:(BMRecipe *)recipe sample:(BMSample *)sample;
- (BMSample *)previewSample;
- (BOOL)isApplied;
- (BOOL)isDirty;
@end

@interface BMRecipesView : BMFlippedView
@property (nonatomic, weak, nullable) BMRecipesViewController *controller;
@end

@implementation BMRecipesView
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    BMFillGradient(self.bounds, @[[BMTheme colorWithHex:@"0D1014"], [BMTheme colorWithHex:@"090B0E"]], -90);
    [self.controller drawWorkspace];
}
- (void)mouseDown:(NSEvent *)event {
    [self.window makeFirstResponder:self];
    [self.controller handleClickAtPoint:[self convertPoint:event.locationInWindow fromView:nil]];
}
- (void)scrollWheel:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    if (NSPointInRect(p, NSMakeRect(12, 64, 204, 680))) {
        [self.controller handleScroll:event atPoint:p];
    } else {
        [super scrollWheel:event];
    }
}

#pragma mark - Accessibility

- (BOOL)isAccessibilityElement { return NO; }

- (NSArray *)accessibilityChildren {
    BMRecipesViewController *c = self.controller;
    NSMutableArray *children = [NSMutableArray arrayWithArray:BMAccessibilityRealChildren(self)];
    BMSimulationEngine *e = c.engine;
    BMSession *s = e.session;
    if (!e || !s) { return BMAccessibilityCacheChildren(self, children); }
    BMRecipe *rec = c.editingRecipe;
    if (!rec) { return BMAccessibilityCacheChildren(self, children); }

    // Header
    NSString *diam = rec.wireDiameterUM == 12.7 ? @"12.7 µm" : [NSString stringWithFormat:@"%.0f µm", rec.wireDiameterUM];
    NSString *sub = [NSString stringWithFormat:@"%@ · %@ %@ · %@", rec.identifier, rec.wireMaterial, diam,
                     [c isApplied] ? [NSString stringWithFormat:@"APPLIED TO %@", s.sample.identifier] : @"NOT APPLIED"];
    [children addObject:BMMakeAXStaticTextLabeled(@"Recipe", sub, @"recipes.header", BMScreenRectFromViewRect(self, NSMakeRect(16, 35, 460, 16)))];

    // Library rows
    NSArray<BMRecipe *> *all = [c allRecipes];
    for (NSInteger row = 0; row < kRecVisibleRows; row++) {
        NSInteger idx = c.listScroll + row;
        if (idx >= (NSInteger)all.count) break;
        BMRecipe *r = all[(NSUInteger)idx];
        NSRect rr = [c listRowRectForRow:idx];
        BOOL selected = [r.identifier isEqualToString:c.selectedIdentifier];
        BOOL applied = [r.identifier isEqualToString:(e.session.recipe.identifier ?: @"")];
        NSString *ident = r.identifier;
        NSString *label = [NSString stringWithFormat:@"%@ · %@", r.name, ident];
        BMAccessibilityElement *el = BMMakeAXButton(label, [NSString stringWithFormat:@"recipes.row.%ld", (long)idx], BMScreenRectFromViewRect(self, rr), ^BOOL{
            [c selectRecipeWithIdentifier:ident];
            return YES;
        });
        NSMutableArray<NSString *> *parts = [NSMutableArray array];
        [parts addObject:r.builtIn ? @"BUILT-IN" : @"USER"];
        if (applied) [parts addObject:@"APPLIED"];
        if (selected) [parts addObject:@"Selected"];
        NSString *rd = r.wireDiameterUM == 12.7 ? @"12.7 µm" : [NSString stringWithFormat:@"%.0f µm", r.wireDiameterUM];
        [parts addObject:[NSString stringWithFormat:@"%@ %@", r.wireMaterial, rd]];
        el.bmValue = [parts componentsJoinedByString:@" · "];
        [children addObject:el];
    }

    // Editor state
    NSString *state = [NSString stringWithFormat:@"%@%@%@", c.editable ? @"USER · EDITABLE" : @"READ-ONLY",
                       [c isApplied] ? @" · APPLIED" : @"", [c isDirty] ? @" · EDITED" : @""];
    [children addObject:BMMakeAXStaticTextLabeled(@"Editor state", [NSString stringWithFormat:@"%@ · %@", rec.name, state], @"recipes.editorState", BMScreenRectFromViewRect(self, NSMakeRect(226 + 14, 64 + 66, 240, 18)))];
    [children addObject:BMMakeAXStaticTextLabeled(@"Recipe summary", rec.summary ?: @"", @"recipes.summary", BMScreenRectFromViewRect(self, NSMakeRect(226 + 14, 64 + 34, 312, 28)))];

    // Warnings card (576, 278, 232, 142)
    NSMutableArray<NSString *> *warnings = [NSMutableArray arrayWithArray:[rec validationWarnings]];
    BMSample *preview = [c previewSample];
    if (rec.stageTempC > preview.maxStageTempC) {
        [warnings insertObject:[NSString stringWithFormat:@"Stage %.0f °C exceeds the %@ limit of %.0f °C.", rec.stageTempC, preview.identifier, preview.maxStageTempC] atIndex:0];
    }
    CGFloat qAll = [c predictedQualityForRecipe:rec sample:preview];
    if (qAll < 80.0) [warnings addObject:[NSString stringWithFormat:@"Predicted quality on %@ is only %.0f%%.", preview.identifier, qAll]];
    NSString *warnValue = warnings.count == 0 ? @"CLEAR · No warnings — within process window." : [NSString stringWithFormat:@"%ld ACTIVE · %@", (long)warnings.count, [warnings componentsJoinedByString:@" | "]];
    [children addObject:BMMakeAXStaticTextLabeled(@"Warnings", warnValue, @"recipes.warnings", BMScreenRectFromViewRect(self, NSMakeRect(576 + 14, 278 + 30, 232 - 28, 104)))];

    // Predicted quality card (576, 64, 232, 206)
    BMSample *sample = [c previewSample];
    CGFloat q1 = [BMBondPhysics qualityForSample:sample recipe:rec ordinal:0 power:rec.power1 time:rec.time1 force:rec.force1 temperature:rec.stageTempC toolWear:0.09 noise:0.0];
    CGFloat q2 = [BMBondPhysics qualityForSample:sample recipe:rec ordinal:1 power:rec.power2 time:rec.time2 force:rec.force2 temperature:rec.stageTempC toolWear:0.09 noise:0.0];
    CGFloat q = 0.5 * (q1 + q2);
    BMBondGrade g = [BMBondPhysics gradeForQuality:q];
    NSString *predValue = [NSString stringWithFormat:@"%@ · %.0f%% · GRADE %@ · 1ST %.1f%% · 2ND %.1f%% · AVG %.1f%%",
                           sample.identifier, q, [BMBondPhysics gradeTextForGrade:g], q1, q2, q];
    [children addObject:BMMakeAXStaticTextLabeled(@"Predicted quality", predValue, @"recipes.predicted", BMScreenRectFromViewRect(self, NSMakeRect(576 + 14, 64 + 100, 232 - 28, 60)))];

    // Compatibility matrix (576, 428, 232, 376)
    NSArray<BMSample *> *samples = [BMSampleLibrary allSamples];
    for (NSInteger i = 0; i < (NSInteger)samples.count; i++) {
        BMSample *sample2 = samples[(NSUInteger)i];
        CGFloat qi = [c predictedQualityForRecipe:rec sample:sample2];
        BMBondGrade gi = [BMBondPhysics gradeForQuality:qi];
        NSString *val = [NSString stringWithFormat:@"%.0f%% · GRADE %@", qi, [BMBondPhysics gradeTextForGrade:gi]];
        [children addObject:BMMakeAXStaticTextLabeled(sample2.identifier, val, [NSString stringWithFormat:@"recipes.compat.%@", sample2.identifier], BMScreenRectFromViewRect(self, NSMakeRect(576 + 12, 428 + 46 + i * 41.0, 232 - 24, 36)))];
    }
    return BMAccessibilityCacheChildren(self, children);
}

- (id)accessibilityHitTest:(NSPoint)point {
    id hit = BMAccessibilityVirtualHitTest(self, point);
    if (hit) return hit;
    return [super accessibilityHitTest:point];
}
@end

@implementation BMRecipesViewController

- (instancetype)init {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _selectedIdentifier = @"";
        _listScroll = 0;
    }
    return self;
}

- (void)loadView {
    BMRecipesView *v = [[BMRecipesView alloc] initWithFrame:NSMakeRect(0, 0, kRecW, kRecH)];
    v.controller = self;
    v.autoresizingMask = NSViewNotSizable;
    self.view = v;
}

#pragma mark - Setup

- (BMKnob *)makeKnobAt:(NSRect)frame min:(CGFloat)min max:(CGFloat)max step:(CGFloat)step accent:(NSColor *)accent tip:(NSString *)tip key:(NSString *)key {
    BMKnob *k = [[BMKnob alloc] initWithFrame:frame];
    k.minValue = min; k.maxValue = max; k.step = step; k.defaultValue = 0; k.accent = accent;
    k.toolTip = tip;
    __weak BMRecipesViewController *ws = self;
    k.onChange = ^(CGFloat value) {
        BMRecipesViewController *s = ws; if (!s || s.syncing || !s.editingRecipe) return;
        [s.editingRecipe setValue:@(value) forKey:key];
        [s recipeControlChanged];
    };
    [self.view addSubview:k];
    return k;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    __weak BMRecipesViewController *ws = self;
    CGFloat x0 = 226.0;

    // 1st bond
    self.p1Knob = [self makeKnobAt:NSMakeRect(x0 + 38, 178, 48, 48) min:0 max:1.0 step:0.01 accent:[BMTheme amber] tip:@"1st bond ultrasonic power (0–1 W, 0–2 W in high-power mode)" key:@"power1"];
    self.t1Knob = [self makeKnobAt:NSMakeRect(x0 + 138, 178, 48, 48) min:10 max:400 step:1 accent:[BMTheme amber] tip:@"1st bond ultrasonic time (10–400 ms)" key:@"time1"];
    self.f1Knob = [self makeKnobAt:NSMakeRect(x0 + 238, 178, 48, 48) min:15 max:150 step:1 accent:[BMTheme amber] tip:@"1st bond wedge force (15–150 g)" key:@"force1"];
    // 2nd bond
    self.p2Knob = [self makeKnobAt:NSMakeRect(x0 + 38, 294, 48, 48) min:0 max:1.0 step:0.01 accent:[BMTheme amber] tip:@"2nd bond ultrasonic power (0–1 W, 0–2 W in high-power mode)" key:@"power2"];
    self.t2Knob = [self makeKnobAt:NSMakeRect(x0 + 138, 294, 48, 48) min:10 max:400 step:1 accent:[BMTheme amber] tip:@"2nd bond ultrasonic time (10–400 ms)" key:@"time2"];
    self.f2Knob = [self makeKnobAt:NSMakeRect(x0 + 238, 294, 48, 48) min:15 max:150 step:1 accent:[BMTheme amber] tip:@"2nd bond wedge force (15–150 g)" key:@"force2"];
    // Stage & sequence
    self.stageKnob = [self makeKnobAt:NSMakeRect(x0 + 38, 410, 48, 48) min:22 max:250 step:1 accent:[BMTheme orange] tip:@"Stage temperature setpoint (22–250 °C, ambient to 250 °C)" key:@"stageTempC"];
    self.rampKnob = [self makeKnobAt:NSMakeRect(x0 + 138, 410, 48, 48) min:20 max:120 step:1 accent:[BMTheme cyan] tip:@"Force ramp time (20–120 ms)" key:@"rampMS"];
    // Wire / loop / tail
    self.loopKnob = [self makeKnobAt:NSMakeRect(x0 + 38, 530, 48, 48) min:3 max:15 step:0.5 accent:[BMTheme cyan] tip:@"Loop height (3–15 mil)" key:@"loopHeightMil"];
    self.tailKnob = [self makeKnobAt:NSMakeRect(x0 + 138, 530, 48, 48) min:2 max:12 step:0.5 accent:[BMTheme cyan] tip:@"Wire tail length (2–12 mil)" key:@"tailMil"];
    self.pullbackKnob = [self makeKnobAt:NSMakeRect(x0 + 238, 530, 48, 48) min:0 max:100 step:1 accent:[BMTheme cyan] tip:@"Clamp pull-back (0–100 %); below 15 % the wire may not sever" key:@"pullbackPct"];

    self.rampToggle = [[BMToggleSwitch alloc] initWithFrame:NSMakeRect(508, 406, 44, 24)];
    self.rampToggle.accent = [BMTheme cyan];
    self.rampToggle.toolTip = @"Enable controlled force ramp at touchdown";
    self.rampToggle.onChange = ^(BOOL on) {
        BMRecipesViewController *s = ws; if (!s || s.syncing || !s.editingRecipe) return;
        s.editingRecipe.rampEnabled = on;
        [s recipeControlChanged];
    };
    [self.view addSubview:self.rampToggle];
    self.highPowerToggle = [[BMToggleSwitch alloc] initWithFrame:NSMakeRect(508, 438, 44, 24)];
    self.highPowerToggle.accent = [BMTheme red];
    self.highPowerToggle.toolTip = @"Extend ultrasonic power range from 0–1 W to 0–2 W";
    self.highPowerToggle.onChange = ^(BOOL on) {
        BMRecipesViewController *s = ws; if (!s || s.syncing || !s.editingRecipe) return;
        s.editingRecipe.highPower = on;
        [s recipeControlChanged];
    };
    [self.view addSubview:self.highPowerToggle];
    self.stitchToggle = [[BMToggleSwitch alloc] initWithFrame:NSMakeRect(508, 470, 44, 24)];
    self.stitchToggle.accent = [BMTheme amber];
    self.stitchToggle.toolTip = @"Enable stitch bonds between the chip and line pads";
    self.stitchToggle.onChange = ^(BOOL on) {
        BMRecipesViewController *s = ws; if (!s || s.syncing || !s.editingRecipe) return;
        s.editingRecipe.stitchEnabled = on;
        [s recipeControlChanged];
    };
    [self.view addSubview:self.stitchToggle];

    self.diameterRotary = [[BMRotarySwitch alloc] initWithPositions:@[@"12.7 µm", @"25 µm", @"50 µm"]];
    self.diameterRotary.frame = NSMakeRect(x0 + 12, 644, 150, 32);
    self.diameterRotary.toolTip = @"Wire diameter: 12.7 µm (0.5 mil), 25 µm (1 mil) or 50 µm (2 mil)";
    self.diameterRotary.onChange = ^(NSInteger index) {
        BMRecipesViewController *s = ws; if (!s || s.syncing || !s.editingRecipe) return;
        NSArray<NSNumber *> *d = @[@12.7, @25.0, @50.0];
        s.editingRecipe.wireDiameterUM = d[(NSUInteger)MAX(0, MIN(2, index))].doubleValue;
        [s recipeControlChanged];
    };
    [self.view addSubview:self.diameterRotary];
    self.materialRotary = [[BMRotarySwitch alloc] initWithPositions:@[@"Al", @"Au"]];
    self.materialRotary.frame = NSMakeRect(x0 + 172, 644, 150, 32);
    self.materialRotary.toolTip = @"Wire material: aluminium or gold";
    self.materialRotary.onChange = ^(NSInteger index) {
        BMRecipesViewController *s = ws; if (!s || s.syncing || !s.editingRecipe) return;
        s.editingRecipe.wireMaterial = index == 1 ? @"Au" : @"Al";
        [s recipeControlChanged];
    };
    [self.view addSubview:self.materialRotary];
    self.stitchRotary = [[BMRotarySwitch alloc] initWithPositions:@[@"1-1-2", @"1-2-2", @"1-2-1"]];
    self.stitchRotary.frame = NSMakeRect(x0 + 12, 700, 150, 32);
    self.stitchRotary.toolTip = @"Stitch pattern: number of bonds at chip pad, stitch pad and line pad";
    self.stitchRotary.onChange = ^(NSInteger index) {
        BMRecipesViewController *s = ws; if (!s || s.syncing || !s.editingRecipe) return;
        NSArray<NSString *> *m = @[@"1-1-2", @"1-2-2", @"1-2-1"];
        s.editingRecipe.stitchMode = m[(NSUInteger)MAX(0, MIN(2, index))];
        [s recipeControlChanged];
    };
    [self.view addSubview:self.stitchRotary];

    self.donut = [[BMDonutView alloc] initWithFrame:NSMakeRect(586, 96, 124, 124)];
    [self.view addSubview:self.donut];

    // Header buttons
    self.revertButton = [[BMPushButton alloc] initWithTitle:@"REVERT" style:BMPushButtonStyleGhost];
    self.revertButton.toolTip = @"Discard unsaved changes to this user recipe";
    self.revertButton.onPress = ^{
        BMRecipesViewController *s = ws; if (!s) return;
        [s loadRecipeWithIdentifier:s.selectedIdentifier];
        [s refresh];
        if (s.onToast) s.onToast(@"Changes reverted");
    };
    [self.view addSubview:self.revertButton];
    self.duplicateButton = [[BMPushButton alloc] initWithTitle:@"DUPLICATE" style:BMPushButtonStyleDark];
    self.duplicateButton.toolTip = @"Create an editable user copy of the selected recipe";
    self.duplicateButton.onPress = ^{ [ws duplicateRecipe]; };
    [self.view addSubview:self.duplicateButton];
    self.saveButton = [[BMPushButton alloc] initWithTitle:@"SAVE" style:BMPushButtonStyleDark];
    self.saveButton.toolTip = @"Save this user recipe to Application Support";
    self.saveButton.onPress = ^{ [ws saveRecipe]; };
    [self.view addSubview:self.saveButton];

    // Apply button inside predicted quality card
    self.applyButton = [[BMPushButton alloc] initWithTitle:@"APPLY RECIPE" style:BMPushButtonStylePrimary];
    self.applyButton.toolTip = @"Apply the selected recipe to the active session";
    self.applyButton.onPress = ^{ [ws applyRecipe]; };
    [self.view addSubview:self.applyButton];

    self.p1Knob.accessibilityIdentifier = @"recipes.p1"; self.p1Knob.accessibilityLabel = @"1st bond power";
    self.t1Knob.accessibilityIdentifier = @"recipes.t1"; self.t1Knob.accessibilityLabel = @"1st bond time";
    self.f1Knob.accessibilityIdentifier = @"recipes.f1"; self.f1Knob.accessibilityLabel = @"1st bond force";
    self.p2Knob.accessibilityIdentifier = @"recipes.p2"; self.p2Knob.accessibilityLabel = @"2nd bond power";
    self.t2Knob.accessibilityIdentifier = @"recipes.t2"; self.t2Knob.accessibilityLabel = @"2nd bond time";
    self.f2Knob.accessibilityIdentifier = @"recipes.f2"; self.f2Knob.accessibilityLabel = @"2nd bond force";
    self.stageKnob.accessibilityIdentifier = @"recipes.stage"; self.stageKnob.accessibilityLabel = @"Stage temperature";
    self.rampKnob.accessibilityIdentifier = @"recipes.ramp"; self.rampKnob.accessibilityLabel = @"Ramp time";
    self.loopKnob.accessibilityIdentifier = @"recipes.loop"; self.loopKnob.accessibilityLabel = @"Loop height";
    self.tailKnob.accessibilityIdentifier = @"recipes.tail"; self.tailKnob.accessibilityLabel = @"Tail length";
    self.pullbackKnob.accessibilityIdentifier = @"recipes.pullback"; self.pullbackKnob.accessibilityLabel = @"Pull-back";
    self.rampToggle.accessibilityIdentifier = @"recipes.rampToggle"; self.rampToggle.accessibilityLabel = @"Force ramp";
    self.highPowerToggle.accessibilityIdentifier = @"recipes.highPowerToggle"; self.highPowerToggle.accessibilityLabel = @"High power";
    self.stitchToggle.accessibilityIdentifier = @"recipes.stitchToggle"; self.stitchToggle.accessibilityLabel = @"Stitch bonds";
    self.diameterRotary.accessibilityIdentifier = @"recipes.diameter"; self.diameterRotary.accessibilityLabel = @"Wire diameter";
    self.materialRotary.accessibilityIdentifier = @"recipes.material"; self.materialRotary.accessibilityLabel = @"Wire material";
    self.stitchRotary.accessibilityIdentifier = @"recipes.stitch"; self.stitchRotary.accessibilityLabel = @"Stitch pattern";
    self.donut.accessibilityIdentifier = @"recipes.donut"; self.donut.accessibilityLabel = @"Predicted quality";
    self.revertButton.accessibilityIdentifier = @"recipes.revert";
    self.duplicateButton.accessibilityIdentifier = @"recipes.duplicate";
    self.saveButton.accessibilityIdentifier = @"recipes.save";
    self.applyButton.accessibilityIdentifier = @"recipes.apply";

    [self layoutSubviews];
    [self refresh];
}

- (void)viewDidLayout {
    [super viewDidLayout];
    [self layoutSubviews];
}

- (void)layoutSubviews {
    CGFloat x0 = 226.0;
    self.p1Knob.frame = NSMakeRect(x0 + 38, 178, 48, 48);
    self.t1Knob.frame = NSMakeRect(x0 + 138, 178, 48, 48);
    self.f1Knob.frame = NSMakeRect(x0 + 238, 178, 48, 48);
    self.p2Knob.frame = NSMakeRect(x0 + 38, 294, 48, 48);
    self.t2Knob.frame = NSMakeRect(x0 + 138, 294, 48, 48);
    self.f2Knob.frame = NSMakeRect(x0 + 238, 294, 48, 48);
    self.stageKnob.frame = NSMakeRect(x0 + 38, 410, 48, 48);
    self.rampKnob.frame = NSMakeRect(x0 + 138, 410, 48, 48);
    self.loopKnob.frame = NSMakeRect(x0 + 38, 530, 48, 48);
    self.tailKnob.frame = NSMakeRect(x0 + 138, 530, 48, 48);
    self.pullbackKnob.frame = NSMakeRect(x0 + 238, 530, 48, 48);
    self.rampToggle.frame = NSMakeRect(508, 406, 44, 24);
    self.highPowerToggle.frame = NSMakeRect(508, 438, 44, 24);
    self.stitchToggle.frame = NSMakeRect(508, 470, 44, 24);
    self.diameterRotary.frame = NSMakeRect(x0 + 12, 644, 150, 32);
    self.materialRotary.frame = NSMakeRect(x0 + 172, 644, 150, 32);
    self.stitchRotary.frame = NSMakeRect(x0 + 12, 700, 150, 32);
    self.donut.frame = NSMakeRect(586, 96, 124, 124);
    self.revertButton.frame = NSMakeRect(484, 16, 88, 32);
    self.duplicateButton.frame = NSMakeRect(580, 16, 104, 32);
    self.saveButton.frame = NSMakeRect(692, 16, 116, 32);
    self.applyButton.frame = NSMakeRect(588, 230, 208, 32);
}

- (void)setEngine:(BMSimulationEngine *)engine {
    _engine = engine;
    self.selectedIdentifier = @"";
    self.editingRecipe = nil;
    self.listScroll = 0;
    [self refresh];
}

#pragma mark - Recipe library helpers

- (NSArray<BMRecipe *> *)allRecipes {
    NSMutableArray<BMRecipe *> *arr = [NSMutableArray arrayWithArray:[BMRecipeLibrary builtInRecipes]];
    [arr addObjectsFromArray:[BMStore shared].userRecipes];
    return arr;
}

- (nullable BMRecipe *)sourceRecipeWithIdentifier:(NSString *)identifier {
    for (BMRecipe *r in [BMRecipeLibrary builtInRecipes]) {
        if ([r.identifier isEqualToString:identifier]) return r;
    }
    for (BMRecipe *r in [BMStore shared].userRecipes) {
        if ([r.identifier isEqualToString:identifier]) return r;
    }
    return nil;
}

- (void)loadRecipeWithIdentifier:(NSString *)identifier {
    BMRecipe *source = [self sourceRecipeWithIdentifier:identifier];
    if (!source) return;
    self.selectedIdentifier = identifier;
    self.editingRecipe = [source copy];
    self.editable = !source.builtIn;
}

- (void)selectRecipeWithIdentifier:(NSString *)identifier {
    BMRecipe *source = [self sourceRecipeWithIdentifier:identifier];
    if (!source) return;
    [self loadRecipeWithIdentifier:identifier];
    [self ensureSelectedVisible];
    [self refresh];
}

- (void)ensureSelectedVisible {
    NSArray<BMRecipe *> *all = [self allRecipes];
    NSInteger idx = NSNotFound;
    for (NSInteger i = 0; i < (NSInteger)all.count; i++) {
        if ([all[(NSUInteger)i].identifier isEqualToString:self.selectedIdentifier]) { idx = i; break; }
    }
    if (idx == NSNotFound) return;
    NSInteger maxScroll = MAX(0, (NSInteger)all.count - kRecVisibleRows);
    if (idx < self.listScroll) self.listScroll = idx;
    if (idx >= self.listScroll + kRecVisibleRows) self.listScroll = idx - kRecVisibleRows + 1;
    self.listScroll = MAX(0, MIN(maxScroll, self.listScroll));
}

- (NSString *)signatureForRecipe:(BMRecipe *)r {
    return [NSString stringWithFormat:@"%@|%.3f|%.2f|%.2f|%.3f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%d|%.2f|%d|%@|%d|%@|%.1f|%@|%@",
            r.identifier, r.power1, r.time1, r.force1, r.power2, r.time2, r.force2, r.stageTempC,
            r.loopHeightMil, r.tailMil, r.pullbackPct, r.rampEnabled, r.rampMS, r.highPower,
            r.stitchMode, r.stitchEnabled, r.wireMaterial, r.wireDiameterUM, r.name, r.summary];
}

- (BOOL)isDirty {
    if (!self.editable || !self.editingRecipe) return NO;
    BMRecipe *source = [self sourceRecipeWithIdentifier:self.selectedIdentifier];
    if (!source) return YES;
    return ![[self signatureForRecipe:source] isEqualToString:[self signatureForRecipe:self.editingRecipe]];
}

- (BOOL)isApplied {
    BMRecipe *applied = self.engine.session.recipe;
    return applied != nil && self.editingRecipe != nil && [applied.identifier isEqualToString:self.editingRecipe.identifier] && !self.isDirty;
}

- (BMSample *)previewSample {
    BMSimulationEngine *e = self.engine;
    if (e.sampleLoaded && e.session.sample) return e.session.sample;
    return [BMSampleLibrary demoSample];
}

- (CGFloat)predictedQualityForRecipe:(BMRecipe *)recipe sample:(BMSample *)sample {
    return [BMBondPhysics predictedQualityForRecipe:recipe sample:sample];
}

- (void)syncControlsFromRecipe {
    BMRecipe *r = self.editingRecipe;
    if (!r) return;
    self.syncing = YES;
    CGFloat maxP = r.highPower ? BMMachineLimits.maxPowerHigh : BMMachineLimits.maxPowerLow;
    if (r.power1 > maxP) r.power1 = maxP;
    if (r.power2 > maxP) r.power2 = maxP;
    self.p1Knob.maxValue = maxP; self.p2Knob.maxValue = maxP;
    if (!self.p1Knob.tracking) [self.p1Knob setValue:r.power1 notify:NO];
    if (!self.t1Knob.tracking) [self.t1Knob setValue:r.time1 notify:NO];
    if (!self.f1Knob.tracking) [self.f1Knob setValue:r.force1 notify:NO];
    if (!self.p2Knob.tracking) [self.p2Knob setValue:r.power2 notify:NO];
    if (!self.t2Knob.tracking) [self.t2Knob setValue:r.time2 notify:NO];
    if (!self.f2Knob.tracking) [self.f2Knob setValue:r.force2 notify:NO];
    if (!self.stageKnob.tracking) [self.stageKnob setValue:r.stageTempC notify:NO];
    if (!self.rampKnob.tracking) [self.rampKnob setValue:r.rampMS notify:NO];
    if (!self.loopKnob.tracking) [self.loopKnob setValue:r.loopHeightMil notify:NO];
    if (!self.tailKnob.tracking) [self.tailKnob setValue:r.tailMil notify:NO];
    if (!self.pullbackKnob.tracking) [self.pullbackKnob setValue:r.pullbackPct notify:NO];
    [self.rampToggle setOn:r.rampEnabled notify:NO];
    [self.highPowerToggle setOn:r.highPower notify:NO];
    [self.stitchToggle setOn:r.stitchEnabled notify:NO];
    NSInteger dIdx = 1;
    if (fabs(r.wireDiameterUM - 12.7) < 1.0) dIdx = 0;
    else if (fabs(r.wireDiameterUM - 50.0) < 1.0) dIdx = 2;
    self.diameterRotary.selectedIndex = dIdx;
    self.materialRotary.selectedIndex = [r.wireMaterial isEqualToString:@"Au"] ? 1 : 0;
    NSArray<NSString *> *stitches = @[@"1-1-2", @"1-2-2", @"1-2-1"];
    NSInteger sIdx = [stitches indexOfObject:r.stitchMode];
    self.stitchRotary.selectedIndex = (sIdx == NSNotFound) ? 1 : sIdx;
    self.syncing = NO;

    BMSample *sample = [self previewSample];
    CGFloat q = [self predictedQualityForRecipe:r sample:sample];
    BMBondGrade g = [BMBondPhysics gradeForQuality:q];
    self.donut.fraction = q / 100.0;
    self.donut.centerText = [NSString stringWithFormat:@"%.0f%%", q];
    self.donut.caption = @"PREDICTED";
    self.donut.color = [BMTheme colorForGrade:g];
}

- (void)refresh {
    if (!self.engine.session) {
        [self.view setNeedsDisplay:YES];
        self.applyButton.enabled = NO;
        self.duplicateButton.enabled = NO;
        self.saveButton.enabled = NO;
        self.revertButton.enabled = NO;
        return;
    }
    if (!self.editingRecipe) {
        NSString *ident = self.engine.session.recipe.identifier ?: @"AL-25-SC";
        if (![self sourceRecipeWithIdentifier:ident]) ident = @"AL-25-SC";
        [self loadRecipeWithIdentifier:ident];
    }
    [self syncControlsFromRecipe];
    BOOL dirty = [self isDirty];
    self.applyButton.enabled = self.editingRecipe != nil && !self.engine.bonding;
    self.duplicateButton.enabled = self.editingRecipe != nil;
    self.saveButton.enabled = self.editable && dirty;
    self.revertButton.enabled = self.editable && dirty;
    [self.view setNeedsDisplay:YES];
}

#pragma mark - Actions

- (void)recipeControlChanged {
    BMRecipe *r = self.editingRecipe;
    if (!r) return;
    if (!self.editable) {
        [self loadRecipeWithIdentifier:self.selectedIdentifier];
        [self refresh];
        NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
        if (now - self.lastReadOnlyToast > 1.5) {
            self.lastReadOnlyToast = now;
            if (self.onToast) self.onToast(@"Built-in recipe is read-only · duplicate it to edit");
        }
        return;
    }
    [r clampToLimits];
    [self refresh];
}

- (void)applyRecipe {
    BMRecipe *r = self.editingRecipe;
    if (!r) return;
    if (self.engine.bonding) { if (self.onToast) self.onToast(@"Bond sequence in progress"); return; }
    [r clampToLimits];
    [self.engine applyRecipe:r];
    if (self.editable && [self isDirty]) {
        [self saveRecipe];
        if (self.onToast) self.onToast([NSString stringWithFormat:@"Recipe %@ applied to %@ · saved", r.identifier, self.engine.session.sample.identifier]);
    } else if (self.onToast) {
        [self showToast:[NSString stringWithFormat:@"Recipe %@ applied to %@", r.identifier, self.engine.session.sample.identifier]];
    }
    [self refresh];
}

- (void)showToast:(NSString *)message {
    if (self.onToast) self.onToast(message);
}

- (void)saveRecipe {
    BMRecipe *r = self.editingRecipe;
    if (!r) return;
    if (!self.editable) { [self showToast:@"Built-in recipe is read-only · duplicate it to edit"]; return; }
    [r clampToLimits];
    BMRecipe *toSave = [r copy];
    toSave.builtIn = NO;
    [[BMStore shared] addUserRecipe:toSave];
    [self refresh];
    [self showToast:[NSString stringWithFormat:@"Recipe %@ saved to Application Support", toSave.identifier]];
}

- (void)duplicateRecipe {
    BMRecipe *r = self.editingRecipe;
    if (!r) return;
    BMRecipe *copy = [r copy];
    NSMutableSet<NSString *> *used = [NSMutableSet set];
    for (BMRecipe *x in [self allRecipes]) [used addObject:x.identifier];
    NSString *base = [r.identifier stringByAppendingString:@"-COPY"];
    NSString *ident = base;
    NSInteger n = 2;
    while ([used containsObject:ident]) {
        ident = [NSString stringWithFormat:@"%@%ld", base, (long)n++];
    }
    copy.identifier = ident;
    copy.name = [NSString stringWithFormat:@"%@ · Custom", r.name];
    copy.builtIn = NO;
    [[BMStore shared] addUserRecipe:copy];
    self.selectedIdentifier = ident;
    self.editingRecipe = [copy copy];
    self.editable = YES;
    [self ensureSelectedVisible];
    [self refresh];
    [self showToast:[NSString stringWithFormat:@"Duplicated as %@ · editable", ident]];
}

#pragma mark - Input

- (NSRect)listRowRectForRow:(NSInteger)row {
    NSRect r = NSMakeRect(12, 64, 204, 740);
    return NSMakeRect(r.origin.x + 10, r.origin.y + 36 + (row - self.listScroll) * 80.0, 184, 74);
}

- (void)handleClickAtPoint:(NSPoint)p {
    NSRect listArea = NSMakeRect(12, 64, 204, 680);
    if (NSPointInRect(p, listArea)) {
        NSArray<BMRecipe *> *all = [self allRecipes];
        for (NSInteger i = 0; i < (NSInteger)all.count; i++) {
            NSRect row = [self listRowRectForRow:i];
            if (NSPointInRect(p, row)) {
                BMRecipe *r = all[(NSUInteger)i];
                [self loadRecipeWithIdentifier:r.identifier];
                [self refresh];
                return;
            }
        }
    }
}

- (void)handleScroll:(NSEvent *)event atPoint:(NSPoint)p {
    if (NSPointInRect(p, NSMakeRect(12, 64, 204, 680))) {
        NSInteger total = (NSInteger)[self allRecipes].count;
        NSInteger maxScroll = MAX(0, total - kRecVisibleRows);
        if (maxScroll == 0) return;
        CGFloat dy = event.scrollingDeltaY;
        if (fabs(dy) < 0.01) return;
        NSInteger step = event.hasPreciseScrollingDeltas ? MAX(1, (NSInteger)round(fabs(dy) / 24.0)) : 1;
        NSInteger next = self.listScroll + (dy > 0 ? -step : step);
        next = MAX(0, MIN(maxScroll, next));
        if (next != self.listScroll) {
            self.listScroll = next;
            [self.view setNeedsDisplay:YES];
        }
        return;
    }
}

#pragma mark - Drawing

- (void)drawHeader {
    BMDrawTrackingText(@"RECIPES", NSMakeRect(16, 10, 200, 22), [BMTheme displayFont:17 weight:NSFontWeightBold], [BMTheme text], 1.2, NSTextAlignmentLeft);
    BMRecipe *r = self.editingRecipe;
    BMSession *s = self.engine.session;
    NSString *sub = [NSString stringWithFormat:@"%@ · %@ %@ · %@", r.identifier, r.wireMaterial,
                     r.wireDiameterUM == 12.7 ? @"12.7 µm" : [NSString stringWithFormat:@"%.0f µm", r.wireDiameterUM],
                     [self isApplied] ? [NSString stringWithFormat:@"APPLIED TO %@", s.sample.identifier] : @"NOT APPLIED"];
    BMDrawText(sub, NSMakeRect(16, 35, 460, 16), [BMTheme monoFont:9.5 weight:NSFontWeightMedium],
               [self isApplied] ? [BMTheme green] : [BMTheme textDim], NSTextAlignmentLeft);
    [[[BMTheme hairline] colorWithAlphaComponent:0.7] setFill];
    BMFillRect(NSMakeRect(12, 61, kRecW - 24, 1));
}

- (void)drawListCard {
    NSRect r = NSMakeRect(12, 64, 204, 740);
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"RECIPE LIBRARY", BMRR(r, 14, 10, 120, 12), [BMTheme textDim]);
    NSArray<BMRecipe *> *all = [self allRecipes];
    NSInteger total = (NSInteger)all.count;
    NSInteger maxScroll = MAX(0, total - kRecVisibleRows);
    if (self.listScroll > maxScroll) self.listScroll = maxScroll;
    if (self.listScroll < 0) self.listScroll = 0;
    NSString *countText = [NSString stringWithFormat:@"%ld", (long)total];
    BMDrawText(countText, BMRR(r, r.size.width - 54, 10, 40, 12), [BMTheme monoFont:8 weight:NSFontWeightSemibold], [BMTheme textDim], NSTextAlignmentRight);

    for (NSInteger row = 0; row < kRecVisibleRows; row++) {
        NSInteger idx = self.listScroll + row;
        if (idx >= total) break;
        BMRecipe *rec = all[(NSUInteger)idx];
        NSRect rr = [self listRowRectForRow:idx];
        BOOL selected = [rec.identifier isEqualToString:self.selectedIdentifier];
        BOOL applied = [BMAppliedIdentifier(self.engine) isEqualToString:rec.identifier];
        BOOL isUser = !rec.builtIn;
        NSArray<NSString *> *warnings = [rec validationWarnings];

        NSColor *fill = selected ? [[BMTheme amber] colorWithAlphaComponent:0.10] : [[NSColor whiteColor] colorWithAlphaComponent:0.032];
        NSColor *stroke = selected ? [[BMTheme amber] colorWithAlphaComponent:0.78] : [[NSColor whiteColor] colorWithAlphaComponent:0.07];
        BMFillRoundedRect(rr, 8, fill, stroke, selected ? 1.3 : 0.8);
        if (selected) {
            NSRect bar = NSMakeRect(rr.origin.x, rr.origin.y + 10, 3, rr.size.height - 20);
            BMFillRoundedRect(bar, 1.5, [BMTheme amber], nil, 0);
        }
        // validity dot
        NSColor *dot = warnings.count == 0 ? [BMTheme green] : (warnings.count == 1 ? [BMTheme amber] : [BMTheme red]);
        [dot setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(rr.origin.x + 12, rr.origin.y + 13, 6, 6)] fill];
        BMDrawText(rec.name, NSMakeRect(rr.origin.x + 24, rr.origin.y + 8, rr.size.width - 34, 16),
                   [BMTheme textFont:9.5 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
        BMDrawText(rec.identifier, NSMakeRect(rr.origin.x + 12, rr.origin.y + 26, rr.size.width - (applied ? 76 : 24), 12),
                   [BMTheme monoFont:7.5 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
        if (applied) {
            NSRect tag = NSMakeRect(NSMaxX(rr) - 58, rr.origin.y + 23, 48, 15);
            BMDrawPill(@"APPLIED", tag, [BMTheme green], [BMTheme monoFont:6.5 weight:NSFontWeightBold], NO);
        }
        // badges
        NSString *wireBadge = [NSString stringWithFormat:@"%@ %@", rec.wireMaterial,
                               rec.wireDiameterUM == 12.7 ? @"12.7 µm" : [NSString stringWithFormat:@"%.0f µm", rec.wireDiameterUM]];
        BMDrawPill(wireBadge, NSMakeRect(rr.origin.x + 12, rr.origin.y + 44, 62, 17), [BMTheme aluminium], [BMTheme monoFont:7.5 weight:NSFontWeightSemibold], NO);
        BMDrawPill(isUser ? @"USER" : @"BUILT-IN", NSMakeRect(rr.origin.x + 80, rr.origin.y + 44, 50, 17),
                   isUser ? [BMTheme cyan] : [BMTheme textDim], [BMTheme monoFont:7 weight:NSFontWeightBold], NO);
        // mini quality indicator dots? show stitch / ramp icons
        NSString *flags = [NSString stringWithFormat:@"%@%@", rec.rampEnabled ? @"R" : @"–", rec.stitchEnabled ? rec.stitchMode : @"S"];
        BMDrawText(flags, NSMakeRect(rr.origin.x + rr.size.width - 46, rr.origin.y + 45, 34, 14), [BMTheme monoFont:7 weight:NSFontWeightMedium],
                   [[BMTheme textDim] colorWithAlphaComponent:0.85], NSTextAlignmentRight);
    }
    if (total > kRecVisibleRows) {
        CGFloat trackX = NSMaxX(r) - 7;
        CGFloat trackY = r.origin.y + 36, trackH = 8 * 80.0 - 6;
        BMFillRoundedRect(NSMakeRect(trackX, trackY, 2, trackH), 1, [[NSColor whiteColor] colorWithAlphaComponent:0.06], nil, 0);
        CGFloat th = trackH * (CGFloat)kRecVisibleRows / (CGFloat)total;
        CGFloat ty = trackY + (trackH - th) * (CGFloat)self.listScroll / (CGFloat)maxScroll;
        BMFillRoundedRect(NSMakeRect(trackX, ty, 2, th), 1, [[NSColor whiteColor] colorWithAlphaComponent:0.3], nil, 0);
    }
    BMDrawWrappedText(@"Built-in recipes are read-only. Duplicate a recipe to edit it; user copies are saved to Application Support.",
                     NSMakeRect(r.origin.x + 14, r.origin.y + 690, r.size.width - 28, 40),
                     [BMTheme textFont:8.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 2);
}

- (void)drawKnobGroupInCard:(NSRect)card label:(NSString *)label y:(CGFloat)labelY values:(NSArray<NSString *> *)values ranges:(NSArray<NSString *> *)ranges count:(NSInteger)count {
    BMDrawTrackingText(label, BMRR(card, 14, labelY, 240, 11), [BMTheme labelFont:8.5], [BMTheme amber], 1.1, NSTextAlignmentLeft);
    for (NSInteger i = 0; i < count; i++) {
        CGFloat colX = card.origin.x + 12 + i * 100.0;
        BMDrawText(values[(NSUInteger)i], NSMakeRect(colX, card.origin.y + labelY + 70, 100, 20), [BMTheme monoFont:12.5 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentCenter);
        BMDrawText(ranges[(NSUInteger)i], NSMakeRect(colX, card.origin.y + labelY + 92, 100, 11), [BMTheme monoFont:7.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentCenter);
    }
}

- (void)drawEditorCard {
    NSRect r = NSMakeRect(226, 64, 340, 740);
    BMDrawGlassCard(r, 10);
    BMRecipe *rec = self.editingRecipe;
    if (!rec) return;
    BOOL applied = [self isApplied];
    BOOL dirty = [self isDirty];

    // Header
    BMDrawText(rec.name, BMRR(r, 14, 12, r.size.width - 28, 20), [BMTheme displayFont:13.5 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
    BMDrawWrappedText(rec.summary, BMRR(r, 14, 34, r.size.width - 28, 28), [BMTheme textFont:9.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 1.5);
    CGFloat bx = r.origin.x + 14;
    NSRect modePill = NSMakeRect(bx, r.origin.y + 66, self.editable ? 74 : 54, 18);
    BMDrawPill(self.editable ? @"USER · EDITABLE" : @"READ-ONLY", modePill, self.editable ? [BMTheme cyan] : [BMTheme textDim], [BMTheme monoFont:6.8 weight:NSFontWeightBold], NO);
    bx = NSMaxX(modePill) + 6;
    if (applied) {
        NSRect ap = NSMakeRect(bx, r.origin.y + 66, 52, 18);
        BMDrawPill(@"APPLIED", ap, [BMTheme green], [BMTheme monoFont:6.8 weight:NSFontWeightBold], NO);
        bx = NSMaxX(ap) + 6;
    }
    if (dirty) {
        NSRect dp = NSMakeRect(bx, r.origin.y + 66, 56, 18);
        BMDrawPill(@"EDITED", dp, [BMTheme amber], [BMTheme monoFont:6.8 weight:NSFontWeightBold], NO);
        bx = NSMaxX(dp) + 6;
    }
    NSString *valid = rec.validationWarnings.count == 0 ? @"VALID" : [NSString stringWithFormat:@"%ld WARNING%@", (long)rec.validationWarnings.count, rec.validationWarnings.count == 1 ? @"" : @"S"];
    BMDrawText(valid, NSMakeRect(r.origin.x + r.size.width - 104, r.origin.y + 68, 90, 14), [BMTheme monoFont:8 weight:NSFontWeightSemibold],
               rec.validationWarnings.count == 0 ? [BMTheme green] : [BMTheme amber], NSTextAlignmentRight);

    // Divider 1
    [[[BMTheme hairline] colorWithAlphaComponent:0.55] setFill];
    BMFillRect(BMRR(r, 12, 90, r.size.width - 24, 1));

    // 1st bond
    CGFloat maxP = rec.highPower ? BMMachineLimits.maxPowerHigh : BMMachineLimits.maxPowerLow;
    [self drawKnobGroupInCard:r label:@"1ST BOND · CHIP PAD" y:98
                       values:@[[NSString stringWithFormat:@"%.2f W", rec.power1], [NSString stringWithFormat:@"%.0f ms", rec.time1], [NSString stringWithFormat:@"%.0f g", rec.force1]]
                       ranges:@[[NSString stringWithFormat:@"0.00–%.2f W", maxP], @"10–400 ms", @"15–150 g"] count:3];
    [[[BMTheme hairline] colorWithAlphaComponent:0.35] setFill];
    BMFillRect(BMRR(r, 12, 206, r.size.width - 24, 1));

    // 2nd bond
    [self drawKnobGroupInCard:r label:@"2ND BOND · LINE PAD" y:214
                       values:@[[NSString stringWithFormat:@"%.2f W", rec.power2], [NSString stringWithFormat:@"%.0f ms", rec.time2], [NSString stringWithFormat:@"%.0f g", rec.force2]]
                       ranges:@[[NSString stringWithFormat:@"0.00–%.2f W", maxP], @"10–400 ms", @"15–150 g"] count:3];
    [[[BMTheme hairline] colorWithAlphaComponent:0.35] setFill];
    BMFillRect(BMRR(r, 12, 322, r.size.width - 24, 1));

    // Stage & sequence
    BMDrawTrackingText(@"STAGE & SEQUENCE", BMRR(r, 14, 330, 200, 11), [BMTheme labelFont:8.5], [BMTheme amber], 1.1, NSTextAlignmentLeft);
    NSArray<NSString *> *stageVals = @[[NSString stringWithFormat:@"%.0f °C", rec.stageTempC], [NSString stringWithFormat:@"%.0f ms", rec.rampMS]];
    NSArray<NSString *> *stageRanges = @[@"22–250 °C", @"20–120 ms"];
    for (NSInteger i = 0; i < 2; i++) {
        CGFloat colX = r.origin.x + 12 + i * 100.0;
        BMDrawText(stageVals[(NSUInteger)i], NSMakeRect(colX, r.origin.y + 400, 100, 20), [BMTheme monoFont:12.5 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentCenter);
        BMDrawText(stageRanges[(NSUInteger)i], NSMakeRect(colX, r.origin.y + 422, 100, 11), [BMTheme monoFont:7.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentCenter);
    }
    BMDrawText(@"Force ramp", NSMakeRect(r.origin.x + 172, r.origin.y + 348, 104, 14), [BMTheme textFont:9.5 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentRight);
    BMDrawText(@"High power · 0–2 W", NSMakeRect(r.origin.x + 172, r.origin.y + 380, 104, 14), [BMTheme textFont:9.5 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentRight);
    BMDrawText(@"Stitch bonds", NSMakeRect(r.origin.x + 172, r.origin.y + 412, 104, 14), [BMTheme textFont:9.5 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentRight);
    [[[BMTheme hairline] colorWithAlphaComponent:0.35] setFill];
    BMFillRect(BMRR(r, 12, 442, r.size.width - 24, 1));

    // Wire / loop / tail
    [self drawKnobGroupInCard:r label:@"WIRE · LOOP · TAIL" y:450
                       values:@[[NSString stringWithFormat:@"%.1f mil", rec.loopHeightMil], [NSString stringWithFormat:@"%.1f mil", rec.tailMil], [NSString stringWithFormat:@"%.0f %%", rec.pullbackPct]]
                       ranges:@[@"3–15 mil", @"2–12 mil", @"0–100 %"] count:3];
    [[[BMTheme hairline] colorWithAlphaComponent:0.35] setFill];
    BMFillRect(BMRR(r, 12, 560, r.size.width - 24, 1));

    // Rotaries
    BMDrawTrackingText(@"WIRE DIAMETER", BMRR(r, 14, 568, 140, 10), [BMTheme labelFont:7.5], [BMTheme textDim], 0.9, NSTextAlignmentLeft);
    BMDrawTrackingText(@"WIRE MATERIAL", BMRR(r, 174, 568, 140, 10), [BMTheme labelFont:7.5], [BMTheme textDim], 0.9, NSTextAlignmentLeft);
    BMDrawTrackingText(@"STITCH PATTERN", BMRR(r, 14, 624, 140, 10), [BMTheme labelFont:7.5], [BMTheme textDim], 0.9, NSTextAlignmentLeft);
    NSString *stitchNote = [NSString stringWithFormat:@"%@ = chip · stitch · line bonds. %@", rec.stitchMode,
                            rec.stitchEnabled ? @"Stitching is enabled for this recipe." : @"Stitching is off — enable it to use this pattern."];
    BMDrawWrappedText(stitchNote, NSMakeRect(r.origin.x + 172, r.origin.y + 630, 154, 44), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 1.5);

    // Info box
    NSRect info = BMRR(r, 12, 686, r.size.width - 24, 42);
    BMFillRoundedRect(info, 7, [[NSColor whiteColor] colorWithAlphaComponent:0.035], [[NSColor whiteColor] colorWithAlphaComponent:0.07], 0.8);
    NSString *tip;
    if (!self.editable) tip = @"Built-in recipe · read-only. Use DUPLICATE to create an editable copy; APPLY works on the original without changing it.";
    else if (dirty) tip = @"Unsaved changes · SAVE writes this recipe to Application Support. APPLY also saves pending edits before applying.";
    else tip = @"User recipe · saved. Drag knobs vertically (Shift for fine steps), scroll to nudge, double-click to reset to zero.";
    BMDrawWrappedText(tip, NSInsetRect(info, 9, 5), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 1.5);
}

- (void)drawPredictedCard {
    NSRect r = NSMakeRect(576, 64, 232, 206);
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"PREDICTED QUALITY", BMRR(r, 14, 10, 150, 12), [BMTheme textDim]);
    BMSample *sample = [self previewSample];
    BMDrawText(sample.identifier, BMRR(r, r.size.width - 64, 10, 50, 12), [BMTheme monoFont:8 weight:NSFontWeightSemibold], [BMTheme textDim], NSTextAlignmentRight);
    BMRecipe *rec = self.editingRecipe;
    if (!rec) return;
    CGFloat q1 = [BMBondPhysics qualityForSample:sample recipe:rec ordinal:0 power:rec.power1 time:rec.time1 force:rec.force1 temperature:rec.stageTempC toolWear:0.09 noise:0.0];
    CGFloat q2 = [BMBondPhysics qualityForSample:sample recipe:rec ordinal:1 power:rec.power2 time:rec.time2 force:rec.force2 temperature:rec.stageTempC toolWear:0.09 noise:0.0];
    CGFloat q = 0.5 * (q1 + q2);
    BMBondGrade g = [BMBondPhysics gradeForQuality:q];
    NSColor *gc = [BMTheme colorForGrade:g];
    // grade tile
    NSRect tile = NSMakeRect(r.origin.x + 142, r.origin.y + 44, 36, 36);
    BMFillRoundedRect(tile, 8, [gc colorWithAlphaComponent:0.16], [gc colorWithAlphaComponent:0.8], 1.2);
    BMDrawText([BMBondPhysics gradeTextForGrade:g], tile, [BMTheme displayFont:19 weight:NSFontWeightBold], gc, NSTextAlignmentCenter);
    BMDrawTrackingText(@"GRADE", BMRR(r, 142, 84, 76, 9), [BMTheme labelFont:6.8], [BMTheme textDim], 0.8, NSTextAlignmentCenter);
    NSArray<NSString *> *rows = @[[NSString stringWithFormat:@"1ST  %.1f%%", q1], [NSString stringWithFormat:@"2ND  %.1f%%", q2], [NSString stringWithFormat:@"AVG  %.1f%%", q]];
    for (NSInteger i = 0; i < 3; i++) {
        BMDrawText(rows[(NSUInteger)i], BMRR(r, 142, 100 + i * 15, 80, 12), [BMTheme monoFont:8 weight:i == 2 ? NSFontWeightBold : NSFontWeightMedium],
                   i == 2 ? [BMTheme text] : [BMTheme textDim], NSTextAlignmentLeft);
    }
    BMDrawText(@"Donut is model prediction, not measured yield.", BMRR(r, 12, 150, r.size.width - 24, 11), [BMTheme textFont:8 weight:NSFontWeightRegular], [[BMTheme textDim] colorWithAlphaComponent:0.8], NSTextAlignmentCenter);
}

- (void)drawWarningsCard {
    NSRect r = NSMakeRect(576, 278, 232, 142);
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"WARNINGS", BMRR(r, 14, 10, 100, 12), [BMTheme textDim]);
    BMRecipe *rec = self.editingRecipe;
    if (!rec) return;
    NSMutableArray<NSString *> *warnings = [NSMutableArray arrayWithArray:[rec validationWarnings]];
    BMSample *sample = [self previewSample];
    if (rec.stageTempC > sample.maxStageTempC) {
        [warnings insertObject:[NSString stringWithFormat:@"Stage %.0f °C exceeds the %@ limit of %.0f °C.", rec.stageTempC, sample.identifier, sample.maxStageTempC] atIndex:0];
    }
    CGFloat q = [self predictedQualityForRecipe:rec sample:sample];
    if (q < 80.0) {
        [warnings addObject:[NSString stringWithFormat:@"Predicted quality on %@ is only %.0f%%.", sample.identifier, q]];
    }
    BMDrawText(warnings.count == 0 ? @"CLEAR" : [NSString stringWithFormat:@"%ld ACTIVE", (long)warnings.count],
               BMRR(r, r.size.width - 86, 10, 72, 12), [BMTheme monoFont:8 weight:NSFontWeightSemibold],
               warnings.count == 0 ? [BMTheme green] : [BMTheme amber], NSTextAlignmentRight);
    if (warnings.count == 0) {
        [[BMTheme green] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(r.origin.x + 14, r.origin.y + 39, 6, 6)] fill];
        BMDrawText(@"No warnings — within process window.", NSMakeRect(r.origin.x + 26, r.origin.y + 34, r.size.width - 40, 14), [BMTheme textFont:9.5 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentLeft);
        NSString *line = [NSString stringWithFormat:@"Ramp %@ · pull-back %.0f %% · tail %.1f mil · loop %.1f mil", rec.rampEnabled ? @"on" : @"OFF", rec.pullbackPct, rec.tailMil, rec.loopHeightMil];
        BMDrawWrappedText(line, NSMakeRect(r.origin.x + 26, r.origin.y + 54, r.size.width - 40, 28), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 1.5);
        return;
    }
    NSInteger shown = MIN((NSInteger)warnings.count, 4);
    for (NSInteger i = 0; i < shown; i++) {
        CGFloat y = r.origin.y + 34 + i * 25.0;
        [[BMTheme amber] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(r.origin.x + 14, y + 4, 5, 5)] fill];
        BMDrawText(warnings[(NSUInteger)i], NSMakeRect(r.origin.x + 25, y, r.size.width - 38, 13), [BMTheme textFont:8.8 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentLeft);
        if (i < shown - 1) {
            [[[BMTheme hairline] colorWithAlphaComponent:0.35] setFill];
            BMFillRect(NSMakeRect(r.origin.x + 25, y + 20, r.size.width - 38, 1));
        }
    }
    if (warnings.count > 4) {
        BMDrawText([NSString stringWithFormat:@"+ %ld more", (long)(warnings.count - 4)], NSMakeRect(r.origin.x + 25, r.origin.y + 122, 120, 12), [BMTheme monoFont:8 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
    }
}

- (void)drawCompatibilityCard {
    NSRect r = NSMakeRect(576, 428, 232, 376);
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"COMPATIBILITY MATRIX", BMRR(r, 14, 10, 160, 12), [BMTheme textDim]);
    BMRecipe *rec = self.editingRecipe;
    if (!rec) return;
    BMDrawTrackingText(@"SAMPLE", BMRR(r, 12, 30, 60, 10), [BMTheme labelFont:7], [BMTheme textDim], 0.7, NSTextAlignmentLeft);
    BMDrawTrackingText(@"PREDICTED QUALITY", BMRR(r, 100, 30, 120, 10), [BMTheme labelFont:7], [BMTheme textDim], 0.7, NSTextAlignmentRight);

    NSArray<BMSample *> *samples = [BMSampleLibrary allSamples];
    BMSample *loaded = self.engine.sampleLoaded ? self.engine.session.sample : nil;
    for (NSInteger i = 0; i < (NSInteger)samples.count; i++) {
        BMSample *sample = samples[(NSUInteger)i];
        CGFloat y = r.origin.y + 46 + i * 41.0;
        BOOL isLoaded = loaded && [loaded.identifier isEqualToString:sample.identifier];
        if (isLoaded) {
            BMFillRoundedRect(NSMakeRect(r.origin.x + 6, y - 3, r.size.width - 12, 38), 6, [[BMTheme amber] colorWithAlphaComponent:0.09], [[BMTheme amber] colorWithAlphaComponent:0.35], 0.9);
        }
        CGFloat q = [self predictedQualityForRecipe:rec sample:sample];
        BMBondGrade g = [BMBondPhysics gradeForQuality:q];
        NSColor *gc = [BMTheme colorForGrade:g];
        BMDrawText(sample.identifier, NSMakeRect(r.origin.x + 13, y + 1, 46, 14), [BMTheme monoFont:9 weight:NSFontWeightSemibold], isLoaded ? [BMTheme amber] : [BMTheme text], NSTextAlignmentLeft);
        BMDrawText(sample.name, NSMakeRect(r.origin.x + 60, y + 1, r.size.width - 72, 14), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft);
        NSRect track = NSMakeRect(r.origin.x + 13, y + 21, 138, 5);
        BMFillRoundedRect(track, 2.5, [[NSColor whiteColor] colorWithAlphaComponent:0.07], nil, 0);
        CGFloat w = 138.0 * q / 100.0;
        if (w > 2) BMFillRoundedRect(NSMakeRect(track.origin.x, track.origin.y, w, 5), 2.5, gc, nil, 0);
        BMDrawText([NSString stringWithFormat:@"%.0f%%", q], NSMakeRect(r.origin.x + 156, y + 16, 34, 14), [BMTheme monoFont:8.5 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentRight);
        NSRect pill = NSMakeRect(r.origin.x + 196, y + 15, 22, 16);
        BMFillRoundedRect(pill, 4, [gc colorWithAlphaComponent:0.16], [gc colorWithAlphaComponent:0.55], 0.8);
        BMDrawText([BMBondPhysics gradeTextForGrade:g], pill, [BMTheme monoFont:8 weight:NSFontWeightBold], gc, NSTextAlignmentCenter);
    }
    [[[BMTheme hairline] colorWithAlphaComponent:0.5] setFill];
    BMFillRect(BMRR(r, 12, 345, r.size.width - 24, 1));
    NSString *note = [NSString stringWithFormat:@"Model prediction for %@ %@ on each die's pad metal.", rec.wireMaterial, rec.wireDiameterUM == 12.7 ? @"12.7 µm" : [NSString stringWithFormat:@"%.0f µm", rec.wireDiameterUM]];
    BMDrawWrappedText(note, BMRR(r, 14, 351, r.size.width - 28, 22), [BMTheme textFont:7.8 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 0.5);
}

- (void)drawWorkspace {
    if (!self.engine.session) return;
    [self drawHeader];
    [self drawListCard];
    [self drawEditorCard];
    [self drawPredictedCard];
    [self drawWarningsCard];
    [self drawCompatibilityCard];
}

@end
