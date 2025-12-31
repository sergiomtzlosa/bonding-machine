#import "BMSimulationEngine.h"
#import "BMBondPhysics.h"
#import <math.h>

static uint32_t BMEngineNext(uint32_t *state) {
    *state = (*state) * 1664525u + 1013904223u;
    return *state;
}

static CGFloat BMEngineUnit(uint32_t *state) {
    return (CGFloat)(BMEngineNext(state) & 0xFFFF) / 65535.0;
}

static CGFloat BMLerp(CGFloat a, CGFloat b, CGFloat t) {
    return a + (b - a) * t;
}

@interface BMSimulationEngine ()
@property (nonatomic, assign) NSTimeInterval bondElapsed;
@property (nonatomic, assign) BOOL holdActive;
@property (nonatomic, assign) uint32_t rngState;
@property (nonatomic, assign) BOOL loggedBase;
@property (nonatomic, assign) BOOL looping;
- (void)advanceBond:(NSTimeInterval)dt;
- (void)finishBond;
- (void)advanceCryostat:(NSTimeInterval)dt;
- (CGFloat)lowTemperatureResistance;
- (NSString *)faultDescription;
- (void)updateStatus;
- (void)refreshToolTarget;
- (NSInteger)firstOpenNetIndex;
- (void)reindexFreeformNets;
- (void)clearContactFaultsIfRecoverable;
- (BMSample *)preparedFreeformSampleForLoad:(BMSample *)sample;
- (void)notify;
- (void)appendLogKind:(BMLogKind)kind message:(NSString *)message net:(NSString *)net grade:(NSString *)grade;
- (void)adoptSession:(nullable BMSession *)session;
@end

@implementation BMSimulationEngine

- (instancetype)init {
    return [self initWithSession:nil];
}

- (instancetype)initWithSession:(BMSession *)session {
    self = [super init];
    if (self) {
        _toolLifeBonds = [BMMachineLimits toolLifeBonds];
        _rngState = 0xB0D1A001u;
        _assistedStaging = YES;
        _lampIntensity = 0.8;
        _cryostatTemperatureK = 300.0;
        _cryostatRTemperatures = @[];
        _cryostatRValues = @[];
        _experimentX = @[];
        _experimentY = @[];
        _experimentY2 = @[];
        _experimentTitle = @"";
        _experimentXUnit = @"";
        _experimentYUnit = @"";
        _experimentResultText = @"";
        _experimentStatus = @"";
        _statusMessage = @"POWER OFF";
        _hintMessage = @"Turn the power key to start";
        [self adoptSession:session];
    }
    return self;
}

- (void)adoptSession:(BMSession *)session {
    self.session = session;
    self.bonding = NO;
    self.holdActive = NO;
    self.bondElapsed = 0;
    self.bondProgress = 0;
    self.toolZ = 1.0;
    self.ultrasonicOn = NO;
    self.scrubPhase = 0;
    self.bootProgress = 0;
    self.ultrasonicTestProgress = 0;
    self.autoMoveProgress = 0;
    self.resistanceMeasureProgress = 0;
    self.faults = BMFaultCodeNone;
    self.estop = NO;
    self.lastBond = nil;
    self.looping = NO;
    self.loggedBase = NO;
    self.currentOrdinal = 0;
    self.cryostatRunning = NO;
    self.cryostatAtBase = NO;
    self.cryostatProgress = 0;
    self.cryostatTemperatureK = 300;
    self.cryostatRTemperatures = @[];
    self.cryostatRValues = @[];
    self.experimentX = @[];
    self.experimentY = @[];
    self.experimentY2 = @[];
    self.experimentComplete = NO;
    self.experimentStatus = @"";
    self.experimentResultText = @"";
    self.experimentTitle = @"";
    self.experimentXUnit = @"";
    self.experimentYUnit = @"";
    self.experimentResult = 0;
    self.toolBondCount = 0;
    self.toolLifePct = 1.0;
    self.spoolRemainingPct = 82.0;
    self.vacuumInHg = 0.0;
    self.vacuumOn = NO;
    self.heaterOn = NO;
    self.lampOn = NO;
    self.lampIntensity = 0.8;
    self.pllLocked = NO;
    self.stageTempSet = session.recipe.stageTempC;
    self.stageTempActual = [BMMachineLimits ambientC];
    self.wireTailMil = session.recipe.tailMil;
    self.toolTargetMM = CGPointZero;
    self.toolPointMM = CGPointZero;

    if (!session) {
        self.powerOn = NO;
        self.state = BMMachineStateOff;
        self.sampleLoaded = NO;
        [self updateStatus];
        return;
    }

    if (session.demo) {
        self.powerOn = YES;
        self.vacuumOn = YES;
        self.vacuumInHg = 26.4;
        self.heaterOn = YES;
        self.lampOn = YES;
        self.pllLocked = YES;
        self.sampleLoaded = YES;
        self.stageTempSet = session.recipe.stageTempC;
        self.stageTempActual = session.recipe.stageTempC;
        self.spoolRemainingPct = 82.0;
        self.toolBondCount = 4550;
        self.toolLifePct = 1.0 - (CGFloat)self.toolBondCount / (CGFloat)self.toolLifeBonds;
        self.wireTailMil = session.recipe.tailMil;
        self.state = BMMachineStateReady;
        NSInteger open = [self firstOpenNetIndex];
        if (open >= 0) {
            self.selectedNetIndex = open;
            self.currentOrdinal = (NSInteger)session.sample.nets[open].bonds.count;
        } else {
            self.selectedNetIndex = 0;
            self.currentOrdinal = 0;
        }
        BMPad *pad = [self currentTargetPad];
        self.toolTargetMM = pad ? pad.stagePoint : CGPointZero;
        self.toolPointMM = self.toolTargetMM;
    } else {
        self.powerOn = NO;
        self.sampleLoaded = NO;
        self.state = BMMachineStateOff;
        self.selectedNetIndex = 0;
    }
    [self updateStatus];
}

- (void)start {}
- (void)stop {}

#pragma mark - Helpers

- (void)notify {
    if ([self.delegate respondsToSelector:@selector(engineDidUpdate:)]) {
        [self.delegate engineDidUpdate:self];
    }
}

- (void)appendLogKind:(BMLogKind)kind message:(NSString *)message net:(NSString *)net grade:(NSString *)grade {
    if (!self.session) return;
    BMLogEntry *e = [[BMLogEntry alloc] init];
    e.kind = kind;
    e.message = message;
    e.netLabel = net ?: @"";
    e.gradeText = grade ?: @"";
    e.timestamp = [NSDate date];
    [self.session.log addObject:e];
    if (self.session.log.count > 200) [self.session.log removeObjectAtIndex:0];
    if ([self.delegate respondsToSelector:@selector(engine:didAppendLog:)]) {
        [self.delegate engine:self didAppendLog:e];
    }
}

- (NSInteger)firstOpenNetIndex {
    if (!self.session.sample) return -1;
    NSArray<BMNet *> *nets = self.session.sample.nets;
    for (NSInteger i = 0; i < (NSInteger)nets.count; i++) {
        if (!nets[i].closed) return i;
    }
    return -1;
}

- (NSArray<NSNumber *> *)currentPattern {
    if (!self.session.recipe) return @[@1, @2];
    if (!self.session.recipe.stitchEnabled) return @[@1, @2];
    NSArray<NSString *> *parts = [self.session.recipe.stitchMode componentsSeparatedByString:@"-"];
    NSMutableArray<NSNumber *> *pattern = [NSMutableArray array];
    for (NSString *p in parts) {
        NSInteger v = [p integerValue];
        if (v == 1 || v == 2) [pattern addObject:@(v)];
    }
    if (pattern.count < 2) return @[@1, @2];
    return pattern;
}

- (BMNet *)currentNet {
    if (!self.sampleLoaded || !self.session.sample) return nil;
    NSArray<BMNet *> *nets = self.session.sample.nets;
    if (self.selectedNetIndex < 0 || self.selectedNetIndex >= (NSInteger)nets.count) return nil;
    return nets[self.selectedNetIndex];
}

- (NSInteger)currentParameterSet {
    NSArray<NSNumber *> *pattern = [self currentPattern];
    NSInteger idx = MIN(MAX(self.currentOrdinal, 0), (NSInteger)pattern.count - 1);
    return pattern[idx].integerValue;
}

- (BOOL)isCurrentBondFinal {
    NSArray<NSNumber *> *pattern = [self currentPattern];
    return self.currentOrdinal >= (NSInteger)pattern.count - 1;
}

- (BMPad *)currentTargetPad {
    BMNet *net = [self currentNet];
    if (!net) return nil;
    NSArray<NSNumber *> *pattern = [self currentPattern];
    NSInteger idx = MIN(MAX(self.currentOrdinal, 0), (NSInteger)pattern.count - 1);
    if (idx == 0) return net.chipPad;
    if (idx == (NSInteger)pattern.count - 1) return net.linePad;
    return net.stitchPad;
}

- (BOOL)allNetsClosed {
    if (!self.sampleLoaded || !self.session.sample) return NO;
    if (self.session.sample.nets.count == 0) return NO;
    return [self firstOpenNetIndex] < 0;
}

- (CGFloat)predictedQuality {
    if (!self.session) return 0;
    return [BMBondPhysics predictedQualityForRecipe:self.session.recipe sample:self.session.sample];
}

- (NSString *)stateText {
    switch (self.state) {
        case BMMachineStateOff: return @"OFF";
        case BMMachineStateBoot: return @"SELF-TEST";
        case BMMachineStateIdle: return @"IDLE";
        case BMMachineStateStandby: return @"STANDBY";
        case BMMachineStateHeating: return @"HEATING";
        case BMMachineStateReady: return @"READY";
        case BMMachineStateFirstBond: return @"1ST BOND";
        case BMMachineStateLooping: return @"INDEXING";
        case BMMachineStateSecondBond: return @"2ND BOND";
        case BMMachineStateStitchBond: return @"STITCH";
        case BMMachineStateComplete: return @"COMPLETE";
        case BMMachineStateFault: return @"FAULT";
        case BMMachineStateEmergencyStop: return @"E-STOP";
        case BMMachineStateCooling: return @"COOLING";
        case BMMachineStateMeasuring: return @"MEASURING";
    }
    return @"—";
}

- (NSString *)faultDescription {
    if (self.faults & BMFaultCodeEmergency) return @"Emergency stop engaged";
    if (self.faults & BMFaultCodeVacuum) return @"Vacuum below 20 inHg";
    if (self.faults & BMFaultCodeTemperature) return @"Stage temperature above sample limit";
    if (self.faults & BMFaultCodeWire) return @"Wire not severed · adjust pull-back";
    if (self.faults & BMFaultCodeTool) return @"Wedge tool life exhausted";
    if (self.faults & BMFaultCodeSpool) return @"Wire spool empty";
    if (self.faults & BMFaultCodeBond) return @"Bond fault · inspect pad and retry";
    return @"No active fault";
}

- (void)updateStatus {
    BMNet *net = [self currentNet];
    BMRecipe *r = self.session.recipe;

    if (self.estop || self.state == BMMachineStateEmergencyStop) {
        self.statusMessage = @"EMERGENCY STOP";
        self.hintMessage = @"Release E-stop and reset the machine";
        return;
    }
    if (!self.powerOn || self.state == BMMachineStateOff) {
        self.statusMessage = @"POWER OFF";
        self.hintMessage = @"Turn the power key to start";
        return;
    }
    if (self.state == BMMachineStateBoot) {
        self.statusMessage = @"SELF-TEST";
        self.hintMessage = @"PLL lock and heater check";
        return;
    }
    if (self.bonding) {
        NSString *phase = @"DESCENDING";
        CGFloat scrub = (self.currentParameterSet == 2 ? r.time2 : r.time1) / 1000.0;
        if (self.bondElapsed >= 0.18 && self.bondElapsed < 0.18 + scrub) phase = @"ULTRASONIC";
        else if (self.bondElapsed >= 0.18 + scrub) phase = [self isCurrentBondFinal] ? @"PULL-BACK" : @"RETRACTING";
        self.statusMessage = [NSString stringWithFormat:@"BONDING · %@ · %@", net.label ?: @"—", phase];
        self.hintMessage = self.bondElapsed < 0.18 ? @"Release to abort before contact" : @"Ultrasonic energy on · hold steady";
        return;
    }
    if (self.state == BMMachineStateLooping) {
        self.statusMessage = @"INDEXING";
        self.hintMessage = [NSString stringWithFormat:@"Moving to %@", [self currentTargetPad].label ?: @"next pad"];
        return;
    }
    if (self.state == BMMachineStateFault) {
        self.statusMessage = @"FAULT";
        self.hintMessage = [self faultDescription];
        return;
    }
    if (self.state == BMMachineStateCooling) {
        self.statusMessage = @"COOLING";
        self.hintMessage = [NSString stringWithFormat:@"Cryostat ramping · %.2f K", self.cryostatTemperatureK];
        return;
    }
    if (self.state == BMMachineStateMeasuring) {
        self.statusMessage = @"BASE TEMPERATURE";
        self.hintMessage = self.experimentComplete ? @"Experiment complete · review results" : @"Run the low-temperature experiment";
        return;
    }
    if (!self.sampleLoaded) {
        if (self.state == BMMachineStateStandby || self.vacuumOn) {
            self.statusMessage = @"STANDBY";
        } else {
            self.statusMessage = @"IDLE";
        }
        self.hintMessage = @"Load a sample from the left rail";
        return;
    }
    if (self.state == BMMachineStateHeating || self.state == BMMachineStateIdle || self.state == BMMachineStateStandby) {
        if (!self.vacuumOn || self.vacuumInHg < 20.0) {
            self.statusMessage = @"VACUUM LOW";
            self.hintMessage = @"Vacuum must reach 20 inHg to hold the sample";
        } else if (!self.heaterOn) {
            self.statusMessage = @"STAGE OFF";
            self.hintMessage = @"Switch the stage heater on";
        } else {
            self.statusMessage = @"HEATING";
            self.hintMessage = [NSString stringWithFormat:@"Stage %.0f °C → %.0f °C", self.stageTempActual, self.stageTempSet];
        }
        return;
    }
    if (self.session.sample.freeform && self.session.sample.nets.count == 0) {
        self.statusMessage = @"FREEFORM · NO CONTACTS";
        self.hintMessage = @"Place a contact on the die (P), then hold Space to bond";
        return;
    }
    if (self.allNetsClosed) {
        if (self.session.sample.freeform) {
            self.statusMessage = @"ALL CONTACTS CLOSED";
            self.hintMessage = @"Place another contact (P) or remove one (R) to rework";
        } else {
            self.statusMessage = @"ALL NETS CLOSED";
            self.hintMessage = @"Open Cryostat to cool down and measure";
        }
        return;
    }
    if (net) {
        if (self.currentOrdinal == 0) {
            self.statusMessage = [NSString stringWithFormat:@"READY · 1ST BOND · %@", net.label];
            self.hintMessage = [NSString stringWithFormat:@"Hold the bond lever (Space) over %@", net.chipPad.label];
        } else if ([self isCurrentBondFinal]) {
            self.statusMessage = [NSString stringWithFormat:@"READY · 2ND BOND · %@", net.label];
            self.hintMessage = [NSString stringWithFormat:@"Hold the bond lever (Space) over %@", net.linePad.label];
        } else {
            self.statusMessage = [NSString stringWithFormat:@"READY · STITCH · %@", net.label];
            self.hintMessage = [NSString stringWithFormat:@"Hold the bond lever (Space) over %@", net.stitchPad.label];
        }
    }
}

- (void)refreshToolTarget {
    BMPad *pad = [self currentTargetPad];
    self.toolTargetMM = pad ? pad.stagePoint : CGPointZero;
}

#pragma mark - Actions

- (void)powerKey {
    if (self.estop) return;
    if (!self.powerOn) {
        self.powerOn = YES;
        self.state = BMMachineStateBoot;
        self.bootProgress = 0;
        self.pllLocked = NO;
        [self appendLogKind:BMLogKindInfo message:@"Power on · self-test" net:@"" grade:@""];
    } else if (!self.bonding) {
        self.powerOn = NO;
        self.vacuumOn = NO;
        self.heaterOn = NO;
        self.lampOn = NO;
        self.pllLocked = NO;
        self.state = BMMachineStateOff;
        [self appendLogKind:BMLogKindInfo message:@"Power off" net:@"" grade:@""];
    }
    [self updateStatus];
    [self notify];
}

- (void)toggleVacuum {
    if (!self.powerOn || self.estop) return;
    self.vacuumOn = !self.vacuumOn;
    if (self.vacuumOn) {
        if (!self.sampleLoaded && self.state == BMMachineStateIdle) self.state = BMMachineStateStandby;
        if (self.sampleLoaded && self.heaterOn && (self.state == BMMachineStateIdle || self.state == BMMachineStateStandby)) {
            self.state = BMMachineStateHeating;
        }
        [self appendLogKind:BMLogKindInfo message:@"Vacuum pump on" net:@"" grade:@""];
    } else {
        if (self.sampleLoaded) self.state = BMMachineStateIdle;
        else if (self.state == BMMachineStateStandby) self.state = BMMachineStateIdle;
        [self appendLogKind:BMLogKindInfo message:@"Vacuum released" net:@"" grade:@""];
    }
    [self updateStatus];
    [self notify];
}

- (void)toggleHeater {
    if (!self.powerOn || self.estop) return;
    self.heaterOn = !self.heaterOn;
    if (self.heaterOn && self.sampleLoaded && self.vacuumOn) self.state = BMMachineStateHeating;
    if (!self.heaterOn && self.sampleLoaded && self.state == BMMachineStateHeating) self.state = BMMachineStateIdle;
    [self appendLogKind:BMLogKindInfo message:self.heaterOn ? @"Stage heater on" : @"Stage heater off" net:@"" grade:@""];
    [self updateStatus];
    [self notify];
}

- (void)toggleLamp {
    if (!self.powerOn || self.estop) return;
    self.lampOn = !self.lampOn;
    self.lampIntensity = self.lampOn ? 0.85 : 0.18;
    [self notify];
}

- (BOOL)loadSample:(BMSample *)sample {
    if (!sample || !self.powerOn || self.estop || self.bonding) return NO;
    if (self.state == BMMachineStateBoot) return NO;
    sample = [self preparedFreeformSampleForLoad:sample];
    BMRecipe *recipe = [BMRecipeLibrary recipeForSample:sample];
    [recipe clampToLimits];
    self.session = [BMSampleLibrary newSessionWithSample:sample recipe:recipe];
    self.sampleLoaded = YES;
    // Loading a die clamps it automatically: vacuum pump on and stage heater on.
    self.vacuumOn = YES;
    self.heaterOn = YES;
    self.stageTempSet = recipe.stageTempC;
    self.stageTempActual = [BMMachineLimits ambientC];
    self.state = BMMachineStateHeating;
    self.selectedNetIndex = 0;
    self.currentOrdinal = 0;
    self.lastBond = nil;
    self.toolZ = 1;
    self.severPull = 0;
    self.severFlash = 0;
    self.severAge = 0;
    self.severedNet = nil;
    self.faults = BMFaultCodeNone;
    self.wireTailMil = recipe.tailMil;
    self.toolTargetMM = sample.nets.firstObject ? sample.nets.firstObject.chipPad.stagePoint : CGPointZero;
    self.toolPointMM = self.toolTargetMM;
    self.cryostatAtBase = NO;
    self.cryostatRunning = NO;
    self.cryostatProgress = 0;
    self.cryostatTemperatureK = 300;
    self.cryostatRTemperatures = @[];
    self.cryostatRValues = @[];
    self.experimentComplete = NO;
    self.experimentStatus = @"";
    self.experimentResultText = @"";
    self.experimentX = @[];
    self.experimentY = @[];
    self.experimentY2 = @[];
    [self appendLogKind:BMLogKindInfo message:[NSString stringWithFormat:@"Sample loaded · %@ · %@", sample.identifier, sample.lot] net:@"" grade:@""];
    [self appendLogKind:BMLogKindInfo message:[NSString stringWithFormat:@"Recipe %@ applied · %@", recipe.identifier, recipe.name] net:@"" grade:@""];
    [self updateStatus];
    [self notify];
    return YES;
}

- (void)unloadSample {
    if (self.bonding) return;
    self.sampleLoaded = NO;
    self.vacuumOn = NO;
    self.heaterOn = NO;
    self.state = BMMachineStateIdle;
    self.selectedNetIndex = 0;
    self.currentOrdinal = 0;
    self.faults = BMFaultCodeNone;
    // Park the wedge tool above the stage centre, fully retracted.
    self.toolZ = 1.0;
    self.severPull = 0;
    self.severFlash = 0;
    self.severAge = 0;
    self.severedNet = nil;
    self.toolTargetMM = CGPointZero;
    self.toolPointMM = CGPointZero;
    [self appendLogKind:BMLogKindInfo message:@"Sample unloaded · vacuum released" net:@"" grade:@""];
    [self updateStatus];
    [self notify];
}

- (void)applyRecipe:(BMRecipe *)recipe {
    if (!recipe || self.bonding) return;
    BMRecipe *copy = [recipe copy];
    [copy clampToLimits];
    self.session.recipe = copy;
    self.stageTempSet = copy.stageTempC;
    self.wireTailMil = copy.tailMil;
    if (self.sampleLoaded) {
        self.heaterOn = YES;
        if (fabs(self.stageTempActual - self.stageTempSet) > 5.0) self.state = BMMachineStateHeating;
    }
    [self appendLogKind:BMLogKindInfo message:[NSString stringWithFormat:@"Recipe applied · %@ · %@", copy.identifier, copy.wireDescription] net:@"" grade:@""];
    [self updateStatus];
    [self notify];
}

- (void)loadSession:(BMSession *)session {
    [self adoptSession:session];
    [self notify];
}

- (void)selectNetAtIndex:(NSInteger)index {
    if (!self.sampleLoaded || self.bonding) return;
    NSArray<BMNet *> *nets = self.session.sample.nets;
    if (index < 0 || index >= (NSInteger)nets.count) return;
    self.selectedNetIndex = index;
    BMNet *net = nets[index];
    if (net.closed) self.currentOrdinal = 0;
    else self.currentOrdinal = MIN((NSInteger)net.bonds.count, (NSInteger)[self currentPattern].count - 1);
    [self refreshToolTarget];
    [self updateStatus];
    [self notify];
}

- (BOOL)selectPad:(BMPad *)pad {
    if (!pad || !self.sampleLoaded || self.bonding) return NO;
    [self selectNetAtIndex:pad.netIndex];
    return YES;
}

#pragma mark - Freeform contacts

- (BOOL)isFreeformSample {
    return self.session.sample != nil && self.session.sample.freeform;
}

- (NSString *)nextFreeformLabel {
    if (!self.session.sample) return @"P1";
    NSMutableSet<NSString *> *used = [NSMutableSet set];
    for (BMNet *net in self.session.sample.nets) if (net.label) [used addObject:net.label];
    for (NSInteger n = 1; n <= 999; n++) {
        NSString *candidate = [NSString stringWithFormat:@"P%ld", (long)n];
        if (![used containsObject:candidate]) return candidate;
    }
    return @"P?";
}

- (NSString *)freeformPlacementIssueAtPointMM:(CGPoint)mm {
    if (!self.session.sample) return @"No sample loaded";
    BMSample *sample = self.session.sample;
    if (!sample.freeform) return @"This die does not accept freeform contacts";
    if (self.bonding) return @"Bond sequence in progress";
    if ((NSInteger)sample.nets.count >= [BMMachineLimits maxFreeformContacts]) {
        return [NSString stringWithFormat:@"Contact limit reached (%ld max)", (long)[BMMachineLimits maxFreeformContacts]];
    }
    if (isnan(mm.x) || isnan(mm.y) || isinf(mm.x) || isinf(mm.y)) return @"Invalid contact position";
    CGFloat inset = [BMMachineLimits freeformDieInsetMM];
    CGFloat halfW = sample.dieWidthMM / 2.0 - inset;
    CGFloat halfH = sample.dieHeightMM / 2.0 - inset;
    if (fabs(mm.x) > halfW + 1e-6 || fabs(mm.y) > halfH + 1e-6) return @"Place contacts inside the die";
    CGFloat minD = [BMMachineLimits freeformMinSpacingMM];
    for (BMNet *net in sample.nets) {
        CGFloat dx = net.chipPad.stagePoint.x - mm.x;
        CGFloat dy = net.chipPad.stagePoint.y - mm.y;
        if (sqrt(dx * dx + dy * dy) < minD - 1e-6) {
            return [NSString stringWithFormat:@"Too close to %@ · keep %.2f mm spacing", net.label, minD];
        }
    }
    return @"";
}

- (BOOL)canAddFreeformContactAtPointMM:(CGPoint)mm {
    return self.session.sample != nil && [[self freeformPlacementIssueAtPointMM:mm] length] == 0;
}

- (void)reindexFreeformNets {
    NSArray<BMNet *> *nets = self.session.sample.nets;
    for (NSInteger i = 0; i < (NSInteger)nets.count; i++) {
        BMNet *net = nets[i];
        net.index = i;
        net.identifier = [NSString stringWithFormat:@"N%02ld", (long)(i + 1)];
        net.chipPad.netIndex = i;
        net.stitchPad.netIndex = i;
        net.linePad.netIndex = i;
    }
}

- (void)clearContactFaultsIfRecoverable {
    if (self.state != BMMachineStateFault) return;
    BMFaultCode contactBits = BMFaultCodeBond | BMFaultCodeWire;
    if ((self.faults & ~contactBits) != 0) return;
    self.faults &= ~contactBits;
    self.state = BMMachineStateReady;
}

- (BMSample *)preparedFreeformSampleForLoad:(BMSample *)sample {
    if (!sample.freeform) return sample;
    BMSample *source = sample;
    BMSample *current = self.session.sample;
    if (current.freeform && [current.identifier isEqualToString:sample.identifier]) source = current;
    NSMutableArray<BMNet *> *nets = [NSMutableArray arrayWithCapacity:source.nets.count];
    for (BMNet *old in source.nets) {
        CGPoint p = old.chipPad.stagePoint;
        BMNet *net = [BMSampleLibrary freeformNetWithLabel:old.label index:(NSInteger)nets.count
                                                         x:p.x y:p.y dieWidth:sample.dieWidthMM metal:sample.padMetal];
        [nets addObject:net];
    }
    sample.nets = nets;
    return sample;
}

- (BOOL)addFreeformContactAtPointMM:(CGPoint)mm {
    NSString *issue = [self freeformPlacementIssueAtPointMM:mm];
    if (issue.length > 0) {
        [self appendLogKind:BMLogKindInfo message:[NSString stringWithFormat:@"Contact not placed · %@", issue] net:@"" grade:@""];
        [self updateStatus];
        [self notify];
        return NO;
    }
    BMSample *sample = self.session.sample;
    NSString *label = [self nextFreeformLabel];
    NSInteger newIndex = (NSInteger)sample.nets.count;
    BMNet *net = [BMSampleLibrary freeformNetWithLabel:label index:newIndex x:mm.x y:mm.y
                                             dieWidth:sample.dieWidthMM metal:sample.padMetal];
    NSMutableArray<BMNet *> *nets = [sample.nets mutableCopy];
    [nets addObject:net];
    sample.nets = nets;
    [self reindexFreeformNets];
    [self clearContactFaultsIfRecoverable];
    if (self.sampleLoaded) {
        BMNet *current = [self currentNet];
        if (!current || current.closed || self.currentOrdinal == 0) {
            self.selectedNetIndex = newIndex;
            self.currentOrdinal = 0;
            [self refreshToolTarget];
        }
    }
    [self appendLogKind:BMLogKindInfo message:[NSString stringWithFormat:@"Contact %@ placed · X %+.2f · Y %+.2f mm", label, mm.x, mm.y] net:label grade:@""];
    [self updateStatus];
    [self notify];
    return YES;
}

- (BOOL)removeFreeformContactAtIndex:(NSInteger)index {
    if (!self.session.sample || !self.session.sample.freeform || self.bonding) return NO;
    BMSample *sample = self.session.sample;
    NSArray<BMNet *> *nets = sample.nets;
    if (index < 0 || index >= (NSInteger)nets.count) return NO;
    BMNet *removed = nets[(NSUInteger)index];
    NSInteger discarded = (NSInteger)removed.bonds.count;

    BOOL lastWasRemoved = (self.lastBond != nil && self.lastBond.netIndex == index);
    NSMutableArray<BMBond *> *kept = [NSMutableArray arrayWithCapacity:self.session.bonds.count];
    for (BMBond *bond in self.session.bonds) {
        if (bond.netIndex == index) continue;
        if (bond.netIndex > index) bond.netIndex -= 1;
        [kept addObject:bond];
    }
    self.session.bonds = kept;
    if (lastWasRemoved) self.lastBond = nil;

    NSMutableArray<BMNet *> *remaining = [nets mutableCopy];
    [remaining removeObjectAtIndex:(NSUInteger)index];
    sample.nets = remaining;
    [self reindexFreeformNets];

    if (self.sampleLoaded) {
        NSInteger count = (NSInteger)sample.nets.count;
        if (count == 0) {
            self.selectedNetIndex = 0;
            self.currentOrdinal = 0;
        } else {
            NSInteger sel = MIN(MAX(index, 0), count - 1);
            self.selectedNetIndex = sel;
            BMNet *net = sample.nets[(NSUInteger)sel];
            if (net.closed) self.currentOrdinal = 0;
            else self.currentOrdinal = MIN((NSInteger)net.bonds.count, (NSInteger)[self currentPattern].count - 1);
        }
        if (self.state == BMMachineStateLooping) {
            self.looping = NO;
            self.state = BMMachineStateReady;
        }
        [self refreshToolTarget];
        [self clearContactFaultsIfRecoverable];
    }
    NSString *extra = discarded > 0 ? [NSString stringWithFormat:@" · %ld bond%@ discarded", (long)discarded, discarded == 1 ? @"" : @"s"] : @"";
    [self appendLogKind:BMLogKindInfo message:[NSString stringWithFormat:@"Contact %@ removed%@", removed.label, extra] net:removed.label grade:@""];
    [self updateStatus];
    [self notify];
    return YES;
}

- (NSString *)interlockReason {
    if (self.estop) return @"Emergency stop engaged";
    if (!self.powerOn) return @"Power is off";
    if (self.bonding) return @"Bond sequence in progress";
    if (!self.sampleLoaded) return @"No sample loaded";
    if (self.state == BMMachineStateBoot) return @"Self-test in progress";
    if (self.state == BMMachineStateLooping) return @"Stage is indexing";
    if (self.state == BMMachineStateHeating) return @"Stage temperature stabilizing";
    if (self.state == BMMachineStateFault) return [self faultDescription];
    if (self.state != BMMachineStateReady && self.state != BMMachineStateIdle && self.state != BMMachineStateStandby) {
        return @"Machine is not ready";
    }
    if (!self.vacuumOn || self.vacuumInHg < [BMMachineLimits minVacuumInHg]) return @"Vacuum below 20 inHg";
    if (!self.heaterOn) return @"Stage heater is off";
    if (fabs(self.stageTempActual - self.stageTempSet) > 5.0) return @"Stage temperature stabilizing";
    if (self.state != BMMachineStateReady) return @"Machine is not ready";
    if (self.stageTempActual > self.session.sample.maxStageTempC + 5.0) return @"Stage above sample thermal limit";
    if (self.spoolRemainingPct <= 0.5) return @"Wire spool empty";
    if (self.toolLifePct <= 0.05) return @"Wedge tool life exhausted";
    if (self.wireTailMil < 2.0) return @"Wire tail too short";
    BMNet *net = [self currentNet];
    if (!net) return self.session.sample.freeform ? @"Place a contact on the chip first" : @"Select a net";
    if (net.closed) return @"Net already closed";
    if (self.faults != BMFaultCodeNone) return [self faultDescription];
    return @"";
}

- (BOOL)canBond {
    return [self.interlockReason length] == 0;
}

- (BOOL)beginBond {
    NSString *reason = [self interlockReason];
    if (reason.length > 0) {
        [self appendLogKind:BMLogKindFault message:[NSString stringWithFormat:@"Interlock · %@", reason] net:@"" grade:@""];
        [self updateStatus];
        [self notify];
        return NO;
    }
    self.bonding = YES;
    self.holdActive = YES;
    self.bondElapsed = 0;
    self.bondProgress = 0;
    self.toolZ = 1.0;
    self.ultrasonicOn = NO;
    self.scrubPhase = 0;
    self.severPull = 0;
    self.lastBond = nil;
    self.autoMoveProgress = 0;
    if (self.currentOrdinal == 0) self.state = BMMachineStateFirstBond;
    else if ([self isCurrentBondFinal]) self.state = BMMachineStateSecondBond;
    else self.state = BMMachineStateStitchBond;
    [self updateStatus];
    [self notify];
    return YES;
}

- (void)endBondHold {
    self.holdActive = NO;
    if (self.bonding && self.bondElapsed < 0.18) {
        [self abortBond];
    }
}

- (void)abortBond {
    if (!self.bonding) return;
    self.bonding = NO;
    self.holdActive = NO;
    self.ultrasonicOn = NO;
    self.toolZ = 1.0;
    self.severPull = 0;
    self.bondProgress = 0;
    self.state = BMMachineStateReady;
    [self appendLogKind:BMLogKindFault message:@"Sequence aborted before contact" net:@"" grade:@""];
    [self updateStatus];
    [self notify];
}

- (void)emergencyStop {
    self.estop = YES;
    self.powerOn = NO;
    self.vacuumOn = NO;
    self.heaterOn = NO;
    self.lampOn = NO;
    self.bonding = NO;
    self.ultrasonicOn = NO;
    self.toolZ = 1.0;
    self.severPull = 0;
    self.faults |= BMFaultCodeEmergency;
    self.state = BMMachineStateEmergencyStop;
    [self appendLogKind:BMLogKindFault message:@"EMERGENCY STOP · outputs disabled" net:@"" grade:@""];
    [self updateStatus];
    [self notify];
}

- (void)resetEmergencyStop {
    if (!self.estop) return;
    self.estop = NO;
    self.faults &= ~BMFaultCodeEmergency;
    self.faults &= ~BMFaultCodeBond;
    self.powerOn = NO;
    self.state = BMMachineStateOff;
    [self appendLogKind:BMLogKindInfo message:@"E-stop reset · power off" net:@"" grade:@""];
    [self updateStatus];
    [self notify];
}

- (void)clearFault {
    if (self.estop) return;
    self.faults = BMFaultCodeNone;
    if (!self.sampleLoaded) {
        self.state = BMMachineStateIdle;
    } else if (self.heaterOn && fabs(self.stageTempActual - self.stageTempSet) > 5.0) {
        self.state = BMMachineStateHeating;
    } else {
        self.state = BMMachineStateReady;
    }
    [self appendLogKind:BMLogKindInfo message:@"Fault cleared" net:@"" grade:@""];
    [self updateStatus];
    [self notify];
}

- (void)runUltrasonicTest {
    if (!self.powerOn || self.estop || self.bonding) return;
    self.ultrasonicTestProgress = 0.001;
    self.pllLocked = YES;
    [self appendLogKind:BMLogKindInfo message:@"U/S test · PLL locked · 62.5 kHz" net:@"" grade:@""];
    [self notify];
}

#pragma mark - Bond advance

- (void)advanceBond:(NSTimeInterval)dt {
    self.bondElapsed += dt;
    BMRecipe *r = self.session.recipe;
    NSInteger set = [self currentParameterSet];
    CGFloat timeMS = (set == 2) ? r.time2 : r.time1;
    CGFloat scrub = timeMS / 1000.0;
    CGFloat descend = 0.18;
    CGFloat rise = 0.16;
    CGFloat pull = 0.12;
    BOOL final = [self isCurrentBondFinal];
    CGFloat total = descend + scrub + rise + (final ? pull : 0.0);
    CGFloat t = self.bondElapsed;
    self.bondProgress = [BMMachineLimits clamp:t / fmax(total, 0.01) min:0.0 max:1.0];

    if (t < descend) {
        self.toolZ = 1.0 - (CGFloat)(t / descend);
        self.ultrasonicOn = NO;
        self.severPull = 0;
    } else if (t < descend + scrub) {
        self.toolZ = 0.0;
        self.ultrasonicOn = YES;
        self.scrubPhase += (CGFloat)dt * 46.0;
        self.severPull = 0;
    } else if (t < descend + scrub + rise) {
        self.ultrasonicOn = NO;
        self.toolZ = (CGFloat)((t - descend - scrub) / rise);
        self.severPull = 0;
    } else {
        self.ultrasonicOn = NO;
        self.toolZ = 1.0;
        // Final bond only: the clamp pulls the wire back until it snaps.
        if (final) {
            CGFloat pullT = (t - (descend + scrub + rise)) / fmax(pull, 0.01);
            self.severPull = [BMMachineLimits clamp:pullT min:0.0 max:1.0];
        } else {
            self.severPull = 0;
        }
    }
    if (t >= total) {
        [self finishBond];
    }
}

- (void)finishBond {
    BMNet *net = [self currentNet];
    if (!net) { [self abortBond]; return; }
    BMRecipe *r = self.session.recipe;
    BMSample *sample = self.session.sample;
    NSInteger ord = self.currentOrdinal;
    NSInteger set = [self currentParameterSet];
    BOOL final = [self isCurrentBondFinal];
    CGFloat power = (set == 2) ? r.power2 : r.power1;
    CGFloat timeMS = (set == 2) ? r.time2 : r.time1;
    CGFloat force = (set == 2) ? r.force2 : r.force1;
    CGFloat temp = self.stageTempActual;
    CGFloat wear = 1.0 - self.toolLifePct;
    CGFloat noise = (BMEngineUnit(&_rngState) * 2.0 - 1.0) * 1.4;
    CGFloat q = [BMBondPhysics qualityForSample:sample recipe:r ordinal:(ord == 0 ? 0 : 1)
                                           power:power time:timeMS force:force temperature:temp
                                        toolWear:wear noise:noise];
    CGFloat damage = [BMBondPhysics damageForSample:sample recipe:r ordinal:(ord == 0 ? 0 : 1)
                                              power:power time:timeMS force:force temperature:temp];
    CGFloat pStar, tStar, fStar, tempStar;
    [BMBondPhysics targetsForSample:sample recipe:r ordinal:(ord == 0 ? 0 : 1)
                              power:&pStar time:&tStar force:&fStar temp:&tempStar
                             sigmaP:NULL sigmaT:NULL sigmaF:NULL sigmaTemp:NULL];
    CGFloat strength = [BMBondPhysics strengthForQuality:q diameter:r.wireDiameterUM force:force targetForce:fStar damage:damage];
    CGFloat rc = [BMBondPhysics resistanceForQuality:q diameter:r.wireDiameterUM padMetal:sample.padMetal];

    BMBond *bond = [[BMBond alloc] init];
    bond.netIndex = self.selectedNetIndex;
    bond.ordinal = ord;
    bond.power = power;
    bond.timeMS = timeMS;
    bond.forceG = force;
    bond.temperatureC = temp;
    bond.quality = q;
    bond.damage = damage;
    bond.strengthGF = strength;
    bond.resistanceMOhm = rc;
    bond.grade = [BMBondPhysics gradeForQuality:q];
    bond.defect = [BMBondPhysics defectForQuality:q damage:damage sample:sample];
    bond.stitch = (ord > 0 && !final);

    BMPad *pad = [self currentTargetPad];
    pad.bonded = YES;
    pad.bondQuality = q;
    [net.bonds addObject:bond];
    [self.session.bonds addObject:bond];
    self.lastBond = bond;

    self.toolBondCount += 1;
    self.toolLifePct = [BMMachineLimits clamp:1.0 - (CGFloat)self.toolBondCount / (CGFloat)self.toolLifeBonds min:0.0 max:1.0];
    self.spoolRemainingPct = fmax(0.0, self.spoolRemainingPct - 0.02);
    self.bonding = NO;
    self.holdActive = NO;
    self.ultrasonicOn = NO;
    self.toolZ = 1.0;
    self.bondProgress = 0;

    NSString *grade = [bond gradeText];
    NSString *bondNote = [NSString stringWithFormat:@"%@ · %.0f%% · %.1f gf · %.1f mΩ",
                          ord == 0 ? @"First bond" : (final ? @"Second bond" : @"Stitch bond"),
                          q, strength, rc];

    if (q < 45.0 || damage > 0.80) {
        net.damaged = YES;
        self.faults |= BMFaultCodeBond;
        self.state = BMMachineStateFault;
        [self appendLogKind:BMLogKindFault message:[NSString stringWithFormat:@"Bond fault · %@ · %@", bondNote, bond.defect]
                        net:net.label grade:grade];
        [self updateStatus];
        [self notify];
        return;
    }

    if (final) {
        CGFloat pullback = r.pullbackPct;
        BOOL severed = pullback >= 15.0;
        if (!severed) {
            self.faults |= BMFaultCodeWire;
            self.state = BMMachineStateFault;
            [self appendLogKind:BMLogKindFault message:@"Wire not severed · increase clamp pull-back"
                            net:net.label grade:grade];
            [self updateStatus];
            [self notify];
            return;
        }
        if (pullback > 80.0) {
            bond.strengthGF *= 0.85;
        }
        // The wire snaps at the second-bond wedge: start the sever flash and
        // remember the net so the view can settle its loop and pay out the tail.
        self.severPull = 0;
        self.severFlash = 1.0;
        self.severAge = 0;
        self.severedNet = net;
        CGFloat totalR = 0;
        for (BMBond *b in net.bonds) totalR += b.resistanceMOhm;
        totalR += [BMBondPhysics wireResistanceMOhmForDiameter:r.wireDiameterUM lengthMM:1.1];
        net.resistanceMOhm = totalR;
        net.closed = (q >= 50.0 && damage <= 0.80 && severed);
        self.wireTailMil = r.tailMil;
        self.currentOrdinal = 0;

        if (net.closed) {
            [self appendLogKind:BMLogKindBond message:bondNote net:net.label grade:grade];
            NSInteger next = [self firstOpenNetIndex];
            if (next >= 0) {
                self.selectedNetIndex = next;
                [self refreshToolTarget];
                self.state = BMMachineStateReady;
                [self appendLogKind:BMLogKindInfo message:[NSString stringWithFormat:@"Net closed · %.1f mΩ · next %@", totalR, self.session.sample.nets[next].label] net:net.label grade:@""];
            } else {
                self.state = BMMachineStateReady;
                [self refreshToolTarget];
                [self appendLogKind:BMLogKindInfo message:[NSString stringWithFormat:@"All %@ closed · yield %.1f%% · cryostat interlock released", self.session.sample.freeform ? @"contacts" : @"nets", self.session.yieldPercent] net:@"" grade:@""];
            }
        } else {
            self.faults |= BMFaultCodeBond;
            self.state = BMMachineStateFault;
            [self appendLogKind:BMLogKindFault message:[NSString stringWithFormat:@"Net incomplete · %@", bond.defect] net:net.label grade:grade];
        }
    } else {
        self.currentOrdinal = ord + 1;
        self.state = BMMachineStateLooping;
        self.autoMoveProgress = 0;
        self.looping = YES;
        [self refreshToolTarget];
        [self appendLogKind:BMLogKindBond message:bondNote net:net.label grade:grade];
    }
    [self updateStatus];
    [self notify];
}

#pragma mark - Advance

- (void)advanceBy:(NSTimeInterval)dt {
    if (!self.session) return;
    if (self.estop) {
        [self updateStatus];
        [self notify];
        return;
    }
    if (self.state == BMMachineStateBoot) {
        self.bootProgress += (CGFloat)(dt / 1.2);
        if (self.bootProgress >= 1.0) {
            self.bootProgress = 1.0;
            self.state = BMMachineStateIdle;
            self.pllLocked = YES;
            [self appendLogKind:BMLogKindInfo message:@"Self-test passed · PLL locked · 62.5 kHz" net:@"" grade:@""];
        }
    }

    if (self.powerOn) {
        CGFloat target = self.heaterOn ? self.stageTempSet : [BMMachineLimits ambientC];
        CGFloat tau = self.heaterOn ? 2.0 : 4.5;
        self.stageTempActual += (target - self.stageTempActual) * (CGFloat)(1.0 - exp(-dt / tau));
        CGFloat vTarget = self.vacuumOn ? 26.4 : 0.0;
        CGFloat vTau = self.vacuumOn ? 1.1 : 0.8;
        self.vacuumInHg += (vTarget - self.vacuumInHg) * (CGFloat)(1.0 - exp(-dt / vTau));
        if (self.vacuumInHg < 0.05) self.vacuumInHg = 0.0;
    } else {
        self.stageTempActual += ([BMMachineLimits ambientC] - self.stageTempActual) * (CGFloat)(1.0 - exp(-dt / 6.0));
        self.vacuumInHg += (0.0 - self.vacuumInHg) * (CGFloat)(1.0 - exp(-dt / 1.0));
        if (self.vacuumInHg < 0.05) self.vacuumInHg = 0.0;
    }

    if (self.ultrasonicTestProgress > 0) {
        self.ultrasonicTestProgress += (CGFloat)(dt / 0.25);
        if (self.ultrasonicTestProgress >= 1.0) self.ultrasonicTestProgress = 0.0;
    }
    if (self.severFlash > 0) {
        // Decay the sever flash over ~0.55 s and let the loop settle wobble.
        self.severAge += dt;
        self.severFlash = MAX(0.0, self.severFlash - (CGFloat)(dt / 0.55));
        if (self.severFlash <= 0.0) self.severedNet = nil;
    }
    if (self.resistanceMeasureProgress > 0) {
        self.resistanceMeasureProgress += (CGFloat)(dt / 1.0);
        if (self.resistanceMeasureProgress >= 1.0) {
            self.resistanceMeasureProgress = 0.0;
            [self appendLogKind:BMLogKindInfo message:[NSString stringWithFormat:@"4-wire resistance · %.1f mΩ · %ld nets continuous", self.session.totalResistanceMOhm, (long)self.session.closedNetCount] net:@"" grade:@""];
        }
    }

    if (self.bonding) {
        [self advanceBond:dt];
    }

    if (self.state == BMMachineStateLooping && !self.bonding) {
        self.autoMoveProgress += (CGFloat)(dt / 0.35);
        if (self.autoMoveProgress >= 1.0) {
            self.autoMoveProgress = 1.0;
            self.toolPointMM = self.toolTargetMM;
            self.looping = NO;
            self.state = BMMachineStateReady;
        }
    }

    if (!self.bonding && self.sampleLoaded) {
        CGFloat k = (CGFloat)(1.0 - exp(-dt * 14.0));
        self.toolPointMM = CGPointMake(BMLerp(self.toolPointMM.x, self.toolTargetMM.x, k),
                                       BMLerp(self.toolPointMM.y, self.toolTargetMM.y, k));
    }

    if (self.sampleLoaded && self.powerOn && self.vacuumOn && self.heaterOn && self.state == BMMachineStateReady &&
        fabs(self.stageTempActual - self.stageTempSet) > 5.0) {
        self.state = BMMachineStateHeating;
    }
    if (self.sampleLoaded && self.powerOn && self.vacuumOn && self.heaterOn && self.vacuumInHg >= 20.0 &&
        (self.state == BMMachineStateHeating || self.state == BMMachineStateIdle || self.state == BMMachineStateStandby)) {
        if (fabs(self.stageTempActual - self.stageTempSet) <= 5.0) {
            self.state = BMMachineStateReady;
            [self appendLogKind:BMLogKindInfo message:[NSString stringWithFormat:@"Stage stable at %.0f °C", self.stageTempActual] net:@"" grade:@""];
        }
    }

    if (self.sampleLoaded && self.state != BMMachineStateCooling && self.state != BMMachineStateMeasuring &&
        self.state != BMMachineStateFault && self.state != BMMachineStateEmergencyStop &&
        self.stageTempActual > self.session.sample.maxStageTempC + 5.0) {
        self.faults |= BMFaultCodeTemperature;
        self.state = BMMachineStateFault;
        self.bonding = NO;
        self.ultrasonicOn = NO;
        [self appendLogKind:BMLogKindFault message:@"Stage over temperature · sample thermal limit exceeded" net:@"" grade:@""];
    }

    if (self.cryostatRunning) {
        [self advanceCryostat:dt];
    }

    [self updateStatus];
    [self notify];
}

#pragma mark - Pull test and resistance

- (BMBond *)pullTestBond:(BMBond *)bond {
    if (!bond || bond.pulled) return bond;
    CGFloat measured = bond.strengthGF * (0.96 + BMEngineUnit(&_rngState) * 0.08);
    BMBreakMode mode = BMBreakModeWire;
    if (bond.damage > 0.80) mode = BMBreakModeCrater;
    else if (bond.quality < 45.0) mode = BMBreakModeLift;
    else if (bond.quality < 65.0) mode = BMBreakModeHeel;
    bond.pulled = YES;
    bond.breakMode = mode;
    bond.strengthGF = measured;
    BMNet *net = self.session.sample.nets[bond.netIndex];
    if (mode == BMBreakModeCrater || mode == BMBreakModeLift) {
        net.damaged = YES;
        net.closed = NO;
        self.faults |= BMFaultCodeBond;
        self.state = BMMachineStateFault;
    }
    NSString *verdict = measured >= 5.0 ? @"pass" : (measured >= 3.0 ? @"marginal" : @"fail");
    [self appendLogKind:BMLogKindInfo
                message:[NSString stringWithFormat:@"Pull test · %.1f gf · %@ · %@", measured, [bond breakModeText], verdict]
                    net:net.label grade:@""];
    [self updateStatus];
    [self notify];
    return bond;
}

- (void)measureResistance {
    if (!self.sampleLoaded || self.bonding) return;
    self.resistanceMeasureProgress = 0.001;
    [self notify];
}

#pragma mark - Cryostat and experiment

- (BOOL)startCooldown {
    if (!self.sampleLoaded || self.bonding || !self.powerOn || self.estop) return NO;
    if (self.cryostatRunning || self.state == BMMachineStateCooling) return NO;
    if (self.faults != BMFaultCodeNone || self.state == BMMachineStateFault || self.state == BMMachineStateEmergencyStop) return NO;
    if (![self allNetsClosed]) return NO;
    if (self.session.yieldPercent < 90.0) return NO;
    if (!self.session.sample.superconducting) {
        [self appendLogKind:BMLogKindInfo message:@"Sample is not a superconducting device · cryostat disabled" net:@"" grade:@""];
        return NO;
    }
    self.state = BMMachineStateCooling;
    self.cryostatRunning = YES;
    self.cryostatAtBase = NO;
    self.cryostatProgress = 0;
    self.cryostatTemperatureK = 300.0;
    self.cryostatRTemperatures = @[];
    self.cryostatRValues = @[];
    self.experimentComplete = NO;
    self.experimentStatus = @"Cooling";
    self.experimentX = @[];
    self.experimentY = @[];
    self.experimentY2 = @[];
    self.loggedBase = NO;
    [self appendLogKind:BMLogKindInfo message:@"Cryostat cooldown started · 300 K → base" net:@"" grade:@""];
    [self updateStatus];
    [self notify];
    return YES;
}

- (void)fastCool {
    if (!self.cryostatRunning && self.state != BMMachineStateCooling) {
        if (![self startCooldown]) return;
    }
    self.cryostatProgress = 0.999;
    [self advanceCryostat:8.0];
    [self updateStatus];
    [self notify];
}

- (void)stopCooldown {
    if (!self.cryostatRunning) return;
    self.cryostatRunning = NO;
    self.state = BMMachineStateReady;
    [self appendLogKind:BMLogKindInfo message:@"Cooldown aborted" net:@"" grade:@""];
    [self updateStatus];
    [self notify];
}

- (void)advanceCryostat:(NSTimeInterval)dt {
    self.cryostatProgress += (CGFloat)(dt / 8.0);
    BMSample *s = self.session.sample;
    if (self.cryostatProgress >= 1.0) {
        self.cryostatProgress = 1.0;
        self.cryostatRunning = NO;
        self.cryostatAtBase = YES;
        self.cryostatTemperatureK = s.baseTempK;
        self.state = BMMachineStateMeasuring;
        [self generateCryostatData];
        [self generateExperimentData];
        if (!self.loggedBase) {
            self.loggedBase = YES;
            NSString *base = [s baseTemperatureText];
            [self appendLogKind:BMLogKindExperiment message:[NSString stringWithFormat:@"Base temperature reached · %@ · R(10 mK) %.2f µΩ", base, [self lowTemperatureResistance] * 1e6] net:@"" grade:@""];
            [self appendLogKind:BMLogKindExperiment message:self.experimentResultText net:@"" grade:@""];
        }
        return;
    }
    CGFloat p = self.cryostatProgress;
    CGFloat t;
    if (p < 0.20) t = 300.0 + (77.0 - 300.0) * (p / 0.20);
    else if (p < 0.45) t = 77.0 + (4.2 - 77.0) * ((p - 0.20) / 0.25);
    else if (p < 0.70) t = 4.2 + (0.8 - 4.2) * ((p - 0.45) / 0.25);
    else t = 0.8 + (s.baseTempK - 0.8) * ((p - 0.70) / 0.30);
    self.cryostatTemperatureK = t;
}

- (CGFloat)lowTemperatureResistance {
    if (self.cryostatRValues.count == 0) return 0.0;
    return self.cryostatRValues.firstObject.doubleValue;
}

- (void)generateCryostatData {
    if (!self.session.sample) return;
    BMSample *s = self.session.sample;
    NSMutableArray<NSNumber *> *temps = [NSMutableArray array];
    NSMutableArray<NSNumber *> *values = [NSMutableArray array];
    const NSInteger N = 96;
    CGFloat logMin = -2.0;
    CGFloat logMax = log10(300.0);
    for (NSInteger i = 0; i < N; i++) {
        CGFloat f = (CGFloat)i / (CGFloat)(N - 1);
        CGFloat T = pow(10.0, logMin + (logMax - logMin) * f);
        CGFloat R;
        if (s.superconducting) {
            CGFloat Rn = (s.kind == BMSampleKindSuperconducting) ? 0.145 : 0.12;
            CGFloat w = fmax(0.01, 0.045 * s.tcKelvin);
            R = Rn / (1.0 + exp((s.tcKelvin - T) / w)) + 1.0e-5;
        } else {
            R = 0.145 * (0.15 + 0.85 * (T / 300.0)) + 0.02;
        }
        [temps addObject:@(T)];
        [values addObject:@(R)];
    }
    self.cryostatRTemperatures = temps;
    self.cryostatRValues = values;
}

- (void)generateExperimentData {
    if (!self.session.sample) return;
    BMSample *s = self.session.sample;
    self.experimentComplete = NO;
    if (!s.superconducting) {
        self.experimentStatus = @"Not a superconducting device";
        self.experimentTitle = @"No cryogenic light–matter experiment";
        self.experimentXUnit = @"";
        self.experimentYUnit = @"";
        self.experimentResultText = @"This die is not superconducting; cryogenic photoresponse is unavailable.";
        self.experimentX = @[];
        self.experimentY = @[];
        self.experimentY2 = @[];
        return;
    }
    if ([s.identifier isEqualToString:@"SQ-01"]) {
        const NSInteger N = 180;
        NSMutableArray<NSNumber *> *x = [NSMutableArray array];
        NSMutableArray<NSNumber *> *y = [NSMutableArray array];
        NSMutableArray<NSNumber *> *y2 = [NSMutableArray array];
        CGFloat f0 = 6.720;
        CGFloat shift = 0.0018;
        CGFloat depth = 0.84;
        CGFloat width = 0.0045;
        for (NSInteger i = 0; i < N; i++) {
            CGFloat f = 6.0 + 1.0 * (CGFloat)i / (CGFloat)(N - 1);
            CGFloat a = 1.0 - depth / (1.0 + pow((f - f0) / width, 2.0));
            CGFloat b = 1.0 - (depth - 0.10) / (1.0 + pow((f - (f0 + shift)) / (width * 1.15), 2.0));
            [x addObject:@(f)];
            [y addObject:@(a)];
            [y2 addObject:@(b)];
        }
        self.experimentX = x;
        self.experimentY = y;
        self.experimentY2 = y2;
        self.experimentTitle = @"Resonator transmission |S21|";
        self.experimentXUnit = @"GHz";
        self.experimentYUnit = @"norm.";
        self.experimentResult = 12400.0;
        self.experimentResultText = @"Q = 1.24 × 10⁴ · f₀ = 6.720 GHz · +1.8 MHz shift under 1550 nm";
        self.experimentStatus = @"Illumination on · 1550 nm · 12 nW";
    } else if ([s.identifier isEqualToString:@"MK-02"]) {
        const NSInteger N = 80;
        NSMutableArray<NSNumber *> *x = [NSMutableArray array];
        NSMutableArray<NSNumber *> *y = [NSMutableArray array];
        NSMutableArray<NSNumber *> *y2 = [NSMutableArray array];
        for (NSInteger i = 0; i < N; i++) {
            CGFloat f = (CGFloat)i / (CGFloat)(N - 1);
            CGFloat P = 0.1 * pow(1000.0, f);
            CGFloat df = -2.4e-4 * sqrt(P / 12.0) / (1.0 + 0.10 * (P / 100.0));
            [x addObject:@(P)];
            [y addObject:@(df)];
            [y2 addObject:@(df * 0.42)];
        }
        self.experimentX = x;
        self.experimentY = y;
        self.experimentY2 = y2;
        self.experimentTitle = @"Resonance shift vs optical power";
        self.experimentXUnit = @"nW";
        self.experimentYUnit = @"Δf/f";
        self.experimentResult = -2.4e-4;
        self.experimentResultText = @"Δf/f = −2.4 × 10⁻⁴ at 12 nW · η = 0.62 · 1550 nm";
        self.experimentStatus = @"Illumination on · 1550 nm · 12 nW";
    } else {
        const NSInteger N = 90;
        NSMutableArray<NSNumber *> *x = [NSMutableArray array];
        NSMutableArray<NSNumber *> *y = [NSMutableArray array];
        for (NSInteger i = 0; i < N; i++) {
            CGFloat I = 2.0 + 10.0 * (CGFloat)i / (CGFloat)(N - 1);
            CGFloat rise = 1.0 / (1.0 + exp(-(I - 4.2) / 0.45));
            CGFloat latching = 1.0 - 0.72 / (1.0 + exp(-(I - 10.4) / 0.28));
            [x addObject:@(I)];
            [y addObject:@(820.0 * rise * latching)];
        }
        self.experimentX = x;
        self.experimentY = y;
        self.experimentY2 = @[];
        self.experimentTitle = @"Count rate vs bias current";
        self.experimentXUnit = @"µA";
        self.experimentYUnit = @"kcps";
        self.experimentResult = 820.0;
        self.experimentResultText = @"Plateau 820 kcps · QE 0.71 at 1550 nm · 1.5 K";
        self.experimentStatus = @"Illumination on · 1550 nm · single-photon regime";
    }
    self.experimentComplete = YES;
}

- (void)runExperiment {
    if (!self.cryostatAtBase || !self.session.sample.superconducting) return;
    [self generateExperimentData];
    [self appendLogKind:BMLogKindExperiment message:self.experimentResultText net:@"" grade:@""];
    [self updateStatus];
    [self notify];
}

#pragma mark - Demo scene helpers

- (void)prepareFocusScene {
    if (!self.session.sample || self.session.sample.nets.count == 0) return;
    self.selectedNetIndex = MIN(9, (NSInteger)self.session.sample.nets.count - 1);
    BMNet *net = self.session.sample.nets[self.selectedNetIndex];
    if (net.bonds.count == 0) {
        BMRecipe *r = self.session.recipe;
        BMBond *bond = [[BMBond alloc] init];
        bond.netIndex = self.selectedNetIndex;
        bond.ordinal = 0;
        bond.power = r.power1;
        bond.timeMS = r.time1;
        bond.forceG = r.force1;
        bond.temperatureC = self.stageTempActual;
        bond.quality = 96.8;
        bond.damage = 0.05;
        bond.strengthGF = 10.4;
        bond.resistanceMOhm = 16.0;
        bond.grade = BMBondGradeA;
        bond.defect = @"—";
        [net.bonds addObject:bond];
        [self.session.bonds addObject:net.bonds.lastObject];
        net.chipPad.bonded = YES;
        net.chipPad.bondQuality = 96.8;
    }
    self.currentOrdinal = 1;
    self.state = BMMachineStateSecondBond;
    self.bonding = YES;
    self.holdActive = YES;
    self.bondElapsed = 0.18 + 0.5 * (self.session.recipe.time1 / 1000.0);
    self.ultrasonicOn = YES;
    self.toolZ = 0.0;
    self.bondProgress = 0.32;
    self.scrubPhase = 1.4;
    [self refreshToolTarget];
    self.toolPointMM = self.toolTargetMM;
    [self updateStatus];
    [self notify];
}

- (void)prepareCryostatDemo {
    if (!self.session.sample) return;
    self.cryostatAtBase = YES;
    self.cryostatRunning = NO;
    self.cryostatProgress = 1.0;
    self.cryostatTemperatureK = self.session.sample.baseTempK;
    self.state = BMMachineStateMeasuring;
    [self generateCryostatData];
    [self generateExperimentData];
    [self appendLogKind:BMLogKindExperiment message:[NSString stringWithFormat:@"Cooldown complete · %@ · R = %.2f µΩ", [self.session.sample baseTemperatureText], [self lowTemperatureResistance] * 1e6] net:@"" grade:@""];
    [self appendLogKind:BMLogKindExperiment message:self.experimentResultText net:@"" grade:@""];
    [self updateStatus];
    [self notify];
}

- (NSString *)gradeColorKeyForBond:(BMBond *)bond {
    switch (bond.grade) {
        case BMBondGradeA: return @"green";
        case BMBondGradeB: return @"cyan";
        case BMBondGradeC: return @"amber";
        case BMBondGradeD: return @"orange";
        default: return @"red";
    }
}

@end
