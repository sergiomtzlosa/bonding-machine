#import "BMModel.h"
#import "BMBondPhysics.h"
#import <math.h>

static uint32_t BMNextRandom(uint32_t *state) {
    *state = (*state) * 1664525u + 1013904223u;
    return *state;
}

static CGFloat BMRandomUnit(uint32_t *state) {
    return (CGFloat)(BMNextRandom(state) & 0xFFFF) / 65535.0;
}

#pragma mark - BMPad

@implementation BMPad
@end

#pragma mark - BMBond

@implementation BMBond
- (instancetype)init {
    self = [super init];
    if (self) {
        _identifier = [[NSUUID UUID] UUIDString];
        _timestamp = [NSDate date];
        _defect = @"—";
    }
    return self;
}
- (NSString *)gradeText { return [BMBondPhysics gradeTextForGrade:self.grade]; }
- (NSString *)breakModeText {
    switch (self.breakMode) {
        case BMBreakModeWire: return @"Wire break";
        case BMBreakModeHeel: return @"Heel break";
        case BMBreakModeLift: return @"Bond lift";
        case BMBreakModeCrater: return @"Pad crater";
        default: return @"—";
    }
}
@end

#pragma mark - BMNet

@implementation BMNet
- (instancetype)init {
    self = [super init];
    if (self) {
        _bonds = [NSMutableArray array];
        _resistanceMOhm = 0.0;
    }
    return self;
}
@end

#pragma mark - BMRecipe

@implementation BMRecipe
- (instancetype)init {
    self = [super init];
    if (self) {
        _identifier = [[NSUUID UUID] UUIDString];
        _name = @"Untitled recipe";
        _summary = @"";
        _wireDiameterUM = 25.0;
        _wireMaterial = @"Al";
        _power1 = 0.55;
        _time1 = 45.0;
        _force1 = 45.0;
        _power2 = 0.48;
        _time2 = 40.0;
        _force2 = 40.0;
        _stageTempC = 120.0;
        _loopHeightMil = 8.0;
        _tailMil = 6.0;
        _pullbackPct = 35.0;
        _rampEnabled = YES;
        _rampMS = 60.0;
        _highPower = NO;
        _stitchMode = @"1-2-2";
        _stitchEnabled = NO;
        _builtIn = NO;
    }
    return self;
}

- (id)copyWithZone:(NSZone *)zone {
    BMRecipe *copy = [[BMRecipe allocWithZone:zone] init];
    copy.identifier = self.identifier;
    copy.name = self.name;
    copy.summary = self.summary;
    copy.wireDiameterUM = self.wireDiameterUM;
    copy.wireMaterial = self.wireMaterial;
    copy.power1 = self.power1;
    copy.time1 = self.time1;
    copy.force1 = self.force1;
    copy.power2 = self.power2;
    copy.time2 = self.time2;
    copy.force2 = self.force2;
    copy.stageTempC = self.stageTempC;
    copy.loopHeightMil = self.loopHeightMil;
    copy.tailMil = self.tailMil;
    copy.pullbackPct = self.pullbackPct;
    copy.rampEnabled = self.rampEnabled;
    copy.rampMS = self.rampMS;
    copy.highPower = self.highPower;
    copy.stitchMode = self.stitchMode;
    copy.stitchEnabled = self.stitchEnabled;
    copy.builtIn = self.builtIn;
    return copy;
}

- (void)clampToLimits {
    CGFloat maxP = self.highPower ? BMMachineLimits.maxPowerHigh : BMMachineLimits.maxPowerLow;
    self.power1 = [BMMachineLimits clamp:self.power1 min:0.0 max:maxP];
    self.power2 = [BMMachineLimits clamp:self.power2 min:0.0 max:maxP];
    self.time1 = [BMMachineLimits clamp:self.time1 min:BMMachineLimits.minTimeMS max:BMMachineLimits.maxTimeMS];
    self.time2 = [BMMachineLimits clamp:self.time2 min:BMMachineLimits.minTimeMS max:BMMachineLimits.maxTimeMS];
    self.force1 = [BMMachineLimits clamp:self.force1 min:BMMachineLimits.minForceG max:BMMachineLimits.maxForceG];
    self.force2 = [BMMachineLimits clamp:self.force2 min:BMMachineLimits.minForceG max:BMMachineLimits.maxForceG];
    self.stageTempC = [BMMachineLimits clamp:self.stageTempC min:BMMachineLimits.minStageTempC max:BMMachineLimits.maxStageTempC];
    self.wireDiameterUM = [BMMachineLimits clamp:self.wireDiameterUM min:BMMachineLimits.minWireUM max:BMMachineLimits.maxWireUM];
    self.loopHeightMil = [BMMachineLimits clamp:self.loopHeightMil min:3.0 max:15.0];
    self.tailMil = [BMMachineLimits clamp:self.tailMil min:2.0 max:12.0];
    self.pullbackPct = [BMMachineLimits clamp:self.pullbackPct min:0.0 max:100.0];
    self.rampMS = [BMMachineLimits clamp:self.rampMS min:20.0 max:120.0];
}

- (NSArray<NSString *> *)validationWarnings {
    NSMutableArray<NSString *> *warnings = [NSMutableArray array];
    CGFloat maxP = self.highPower ? BMMachineLimits.maxPowerHigh : BMMachineLimits.maxPowerLow;
    if (self.power1 > maxP + 1e-6 || self.power2 > maxP + 1e-6) {
        [warnings addObject:@"Ultrasonic power exceeds the selected range."];
    }
    if (self.wireDiameterUM < BMMachineLimits.minWireUM || self.wireDiameterUM > BMMachineLimits.maxWireUM) {
        [warnings addObject:@"Wire diameter is outside 12.7–50.8 µm."];
    }
    if (self.tailMil < 2.5) [warnings addObject:@"Short tail may starve the next bond."];
    if (self.pullbackPct < 15.0) [warnings addObject:@"Pull-back below 15% may not sever the wire."];
    if (self.pullbackPct > 80.0) [warnings addObject:@"Pull-back above 80% risks heel damage."];
    if (self.loopHeightMil > 13.0) [warnings addObject:@"High loop may sag or sweep."];
    if (!self.rampEnabled) [warnings addObject:@"Force ramp off increases damage risk on fragile dies."];
    if (self.stageTempC > 200.0) [warnings addObject:@"Stage temperature above 200 °C accelerates oxidation."];
    return warnings;
}

- (NSString *)wireDescription {
    return [NSString stringWithFormat:@"%@ %.1f µm", self.wireMaterial, self.wireDiameterUM];
}
@end

#pragma mark - BMSample

@implementation BMSample
- (NSInteger)padCount { return (NSInteger)self.nets.count * 3; }
- (NSInteger)closedNetCount {
    NSInteger n = 0;
    for (BMNet *net in self.nets) if (net.closed) n++;
    return n;
}
- (NSString *)kindText {
    switch (self.kind) {
        case BMSampleKindSuperconducting: return @"SUPERCONDUCTING";
        case BMSampleKindIII_V: return @"III–V MMIC";
        case BMSampleKindSilicon: return @"SILICON PHOTONIC";
        case BMSampleKindFreeform: return @"FREEFORM";
        default: return @"CALIBRATION";
    }
}
- (NSString *)baseTemperatureText {
    if (self.baseTempK < 1.0) return [NSString stringWithFormat:@"%.0f mK", self.baseTempK * 1000.0];
    return [NSString stringWithFormat:@"%.1f K", self.baseTempK];
}
@end

#pragma mark - BMLogEntry

@implementation BMLogEntry
- (instancetype)init {
    self = [super init];
    if (self) {
        _timestamp = [NSDate date];
        _netLabel = @"";
        _gradeText = @"";
        _message = @"";
    }
    return self;
}
@end

#pragma mark - BMSession

@implementation BMSession
- (instancetype)init {
    self = [super init];
    if (self) {
        _bonds = [NSMutableArray array];
        _log = [NSMutableArray array];
        _startedAt = [NSDate date];
        _operatorName = @"LAB-OP";
    }
    return self;
}
- (NSInteger)goodBondCount {
    NSInteger n = 0;
    for (BMBond *b in self.bonds) if (b.grade == BMBondGradeA) n++;
    return n;
}
- (NSInteger)closedNetCount {
    NSInteger n = 0;
    for (BMNet *net in self.sample.nets) if (net.closed) n++;
    return n;
}
- (CGFloat)yieldPercent {
    if (self.bonds.count == 0) return 0.0;
    return 100.0 * (CGFloat)[self goodBondCount] / (CGFloat)self.bonds.count;
}
- (CGFloat)averageQuality {
    if (self.bonds.count == 0) return 0.0;
    CGFloat sum = 0.0;
    for (BMBond *b in self.bonds) sum += b.quality;
    return sum / (CGFloat)self.bonds.count;
}
- (CGFloat)averageStrengthGF {
    if (self.bonds.count == 0) return 0.0;
    CGFloat sum = 0.0;
    for (BMBond *b in self.bonds) sum += b.strengthGF;
    return sum / (CGFloat)self.bonds.count;
}
- (CGFloat)totalResistanceMOhm {
    CGFloat sum = 0.0;
    for (BMNet *net in self.sample.nets) if (net.closed) sum += net.resistanceMOhm;
    return sum;
}
@end

#pragma mark - BMMachineLimits

@implementation BMMachineLimits
+ (CGFloat)minPowerLow { return 0.0; }
+ (CGFloat)maxPowerLow { return 1.0; }
+ (CGFloat)maxPowerHigh { return 2.0; }
+ (CGFloat)minTimeMS { return 10.0; }
+ (CGFloat)maxTimeMS { return 400.0; }
+ (CGFloat)minForceG { return 15.0; }
+ (CGFloat)maxForceG { return 150.0; }
+ (CGFloat)minStageTempC { return 22.0; }
+ (CGFloat)maxStageTempC { return 250.0; }
+ (CGFloat)minWireUM { return 12.7; }
+ (CGFloat)maxWireUM { return 50.8; }
+ (CGFloat)minVacuumInHg { return 20.0; }
+ (CGFloat)ambientC { return 22.0; }
+ (CGFloat)zTravelMM { return 12.7; }
+ (NSInteger)toolLifeBonds { return 50000; }
+ (NSInteger)maxFreeformContacts { return 20; }
+ (CGFloat)freeformDieInsetMM { return 0.30; }
+ (CGFloat)freeformMinSpacingMM { return 0.45; }
+ (CGFloat)freeformChipPadWidthMM { return 0.22; }
+ (CGFloat)freeformChipPadHeightMM { return 0.28; }
+ (CGFloat)freeformStitchOffsetMM { return 0.55; }
+ (CGFloat)freeformLineOffsetMM { return 1.05; }
+ (CGFloat)clamp:(CGFloat)value min:(CGFloat)min max:(CGFloat)max {
    return fmax(min, fmin(max, value));
}
+ (NSString *)stringFromTemperature:(CGFloat)celsius {
    return [NSString stringWithFormat:@"%.0f °C", celsius];
}
+ (NSString *)stringFromMicrons:(CGFloat)microns {
    return [NSString stringWithFormat:@"%.1f µm", microns];
}
@end

#pragma mark - Builders

static BMPad *BMMakePad(NSString *label, CGFloat x, CGFloat y, CGFloat w, CGFloat h,
                        NSString *metal, BOOL lineSide, NSInteger netIndex) {
    BMPad *pad = [[BMPad alloc] init];
    pad.label = label;
    pad.stagePoint = CGPointMake(x, y);
    pad.widthMM = w;
    pad.heightMM = h;
    pad.metal = metal;
    pad.lineSide = lineSide;
    pad.netIndex = netIndex;
    return pad;
}

static BMSample *BMMakeSample(NSString *identifier, NSString *name, NSString *subtitle, NSString *lot,
                              BMSampleKind kind, CGFloat dieW, CGFloat dieH, NSString *metal,
                              CGFloat maxTemp, BOOL fragile, BOOL superconducting, CGFloat tc,
                              CGFloat baseTemp, NSString *experiment, NSString *experimentUnit,
                              NSString *structure, NSString *accentHex, NSString *notes,
                              NSArray<NSString *> *labels) {
    BMSample *sample = [[BMSample alloc] init];
    sample.identifier = identifier;
    sample.name = name;
    sample.subtitle = subtitle;
    sample.lot = lot;
    sample.kind = kind;
    sample.dieWidthMM = dieW;
    sample.dieHeightMM = dieH;
    sample.padMetal = metal;
    sample.maxStageTempC = maxTemp;
    sample.fragile = fragile;
    sample.superconducting = superconducting;
    sample.tcKelvin = tc;
    sample.baseTempK = baseTemp;
    sample.experimentName = experiment;
    sample.experimentUnit = experimentUnit;
    sample.structure = structure;
    sample.accentHex = accentHex;
    sample.notes = notes;

    NSInteger n = (NSInteger)labels.count;
    NSInteger perSide = (n + 1) / 2;
    CGFloat ySpan = dieH * 0.70;
    CGFloat yStart = -ySpan / 2.0;
    CGFloat spacing = perSide > 1 ? ySpan / (CGFloat)(perSide - 1) : 0.0;

    NSMutableArray<BMNet *> *nets = [NSMutableArray arrayWithCapacity:n];
    for (NSInteger i = 0; i < n; i++) {
        BOOL left = (i % 2 == 0);
        NSInteger row = i / 2;
        CGFloat y = perSide > 1 ? yStart + (CGFloat)row * spacing : 0.0;
        CGFloat sign = left ? -1.0 : 1.0;

        BMPad *chipPad = BMMakePad(labels[i], sign * (dieW / 2.0 - 0.30), y, 0.13, 0.19, metal, NO, i);
        BMPad *linePad = BMMakePad(labels[i], sign * (dieW / 2.0 + 1.05), y, 0.20, 0.26, @"Au", YES, i);
        BMPad *stitchPad = BMMakePad(labels[i], sign * (dieW / 2.0 + 0.55), y, 0.16, 0.22, @"Au", YES, i);

        BMNet *net = [[BMNet alloc] init];
        net.identifier = [NSString stringWithFormat:@"N%02ld", (long)(i + 1)];
        net.label = labels[i];
        net.index = i;
        net.chipPad = chipPad;
        net.linePad = linePad;
        net.stitchPad = stitchPad;
        [nets addObject:net];
    }
    sample.nets = nets;
    return sample;
}

@implementation BMSampleLibrary

+ (NSArray<BMSample *> *)allSamples {
    NSMutableArray<BMSample *> *samples = [NSMutableArray array];

    [samples addObject:BMMakeSample(@"SQ-01", @"Superconducting transmon qubit", @"Al pads · Nb resonators · 12 nets",
        @"SC-2026-014", BMSampleKindSuperconducting, 4.2, 4.2, @"Al", 150.0, YES, YES, 1.20, 0.010,
        @"Resonator transmission + illumination", @"GHz", @"resonator", @"#A78BFA",
        @"Dilution-refrigerator sample. Keep stage ≤ 150 °C and use force-ramped bonding.",
        @[@"Q1.DRV", @"Q1.RO", @"Q1.FLUX", @"Q2.DRV", @"Q2.RO", @"Q2.FLUX",
          @"Q3.DRV", @"Q3.RO", @"Q3.FLUX", @"BUS.A", @"BUS.B", @"GND"])];

    [samples addObject:BMMakeSample(@"MK-02", @"MKID detector array", @"NbTiN meanders · 16 nets · 1550 nm",
        @"SC-2026-021", BMSampleKindSuperconducting, 5.0, 5.0, @"NbTiN", 150.0, YES, YES, 12.40, 0.100,
        @"Resonance shift vs 1550 nm flux", @"MHz", @"meander", @"#63D8FF",
        @"Microwave kinetic inductance array for cryogenic photoresponse measurements.",
        @[@"K01", @"K02", @"K03", @"K04", @"K05", @"K06", @"K07", @"K08",
          @"K09", @"K10", @"K11", @"K12", @"K13", @"K14", @"K15", @"K16"])];

    [samples addObject:BMMakeSample(@"SN-03", @"Nanowire single-photon detector", @"NbTiN nanowire · 8 nets",
        @"SC-2026-030", BMSampleKindSuperconducting, 3.0, 3.0, @"NbTiN", 140.0, YES, YES, 11.80, 1.50,
        @"Count rate vs bias current", @"kcps", @"nanowire", @"#8B9CFF",
        @"Fibre-coupled SNSPD die. Bond with low force and stable stage temperature.",
        @[@"BIAS", @"SNSPD.A", @"SNSPD.B", @"GND", @"HEATER", @"TEMP", @"SPARE.1", @"SPARE.2"])];

    [samples addObject:BMMakeSample(@"GA-04", @"GaAs MMIC amplifier", @"Au pads · 10 nets · fragile",
        @"III-V-2026-007", BMSampleKindIII_V, 3.6, 3.0, @"Au", 100.0, YES, NO, 0.0, 300.0,
        @"Not a superconducting device", @"", @"amplifier", @"#FFB454",
        @"Sensitive III–V die. Force ramp strongly recommended; stage must stay ≤ 100 °C.",
        @[@"RF.IN", @"RF.OUT", @"VDD.1", @"VDD.2", @"VGG.1", @"VGG.2",
          @"GND.1", @"GND.2", @"BIAS.1", @"BIAS.2"])];

    [samples addObject:BMMakeSample(@"PH-05", @"Silicon photonic circuit", @"Al pads · grating couplers · 10 nets",
        @"SI-2026-033", BMSampleKindSilicon, 4.0, 3.0, @"Al", 150.0, NO, NO, 0.0, 300.0,
        @"Room-temperature optical transmission", @"dB", @"waveguide", @"#5BE39B",
        @"Silicon-on-insulator photonic die with edge-coupled transmission lines.",
        @[@"MZI.I", @"MZI.Q", @"RING.1", @"RING.2", @"HEATER.1", @"HEATER.2",
          @"GC.1", @"GC.2", @"GND.1", @"GND.2"])];

    [samples addObject:BMMakeSample(@"TC-06", @"Al-on-Si calibration coupon", @"Al pads · 20 nets · process check",
        @"CAL-2026-001", BMSampleKindCalibration, 5.0, 5.0, @"Al", 200.0, NO, NO, 0.0, 300.0,
        @"Process calibration only", @"", @"coupon", @"#B9C0C9",
        @"Calibration coupon for stage temperature, force and pull-test verification.",
        @[@"T01", @"T02", @"T03", @"T04", @"T05", @"T06", @"T07", @"T08", @"T09", @"T10",
          @"T11", @"T12", @"T13", @"T14", @"T15", @"T16", @"T17", @"T18", @"T19", @"T20"])];

    BMSample *freeform = BMMakeSample(@"FF-01", @"Freeform practice chip", @"Blank Al die · place up to 20 contacts",
        @"PRAC-2026-001", BMSampleKindFreeform, 4.0, 4.0, @"Al", 200.0, NO, NO, 0.0, 300.0,
        @"Not a cryogenic device", @"", @"freeform", @"#FF8A65",
        @"Blank aluminium die for microcontact practice. Place contacts anywhere inside the die, bond them with the normal sequence, and remove contacts to rework.",
        @[]);
    freeform.freeform = YES;
    [samples addObject:freeform];

    return samples;
}

+ (BMSample *)sampleWithIdentifier:(NSString *)identifier {
    for (BMSample *s in [self allSamples]) {
        if ([s.identifier isEqualToString:identifier]) return s;
    }
    return nil;
}

+ (BMSample *)demoSample { return [self sampleWithIdentifier:@"SQ-01"]; }
+ (BMSample *)cryostatSample { return [self sampleWithIdentifier:@"MK-02"]; }
+ (BMSample *)freeformSample { return [self sampleWithIdentifier:@"FF-01"]; }

+ (BMNet *)freeformNetWithLabel:(NSString *)label index:(NSInteger)index
                              x:(CGFloat)x y:(CGFloat)y dieWidth:(CGFloat)dieW metal:(NSString *)metal {
    CGFloat chipW = [BMMachineLimits freeformChipPadWidthMM];
    CGFloat chipH = [BMMachineLimits freeformChipPadHeightMM];
    CGFloat stitchX = dieW / 2.0 + [BMMachineLimits freeformStitchOffsetMM];
    CGFloat lineX = dieW / 2.0 + [BMMachineLimits freeformLineOffsetMM];
    CGFloat sign = x < 0 ? -1.0 : 1.0;

    BMPad *chipPad = BMMakePad(label, x, y, chipW, chipH, metal ?: @"Al", NO, index);
    BMPad *linePad = BMMakePad(label, sign * lineX, y, 0.20, 0.26, @"Au", YES, index);
    BMPad *stitchPad = BMMakePad(label, sign * stitchX, y, 0.16, 0.22, @"Au", YES, index);

    BMNet *net = [[BMNet alloc] init];
    net.identifier = [NSString stringWithFormat:@"N%02ld", (long)(index + 1)];
    net.label = label;
    net.index = index;
    net.chipPad = chipPad;
    net.linePad = linePad;
    net.stitchPad = stitchPad;
    return net;
}

+ (void)appendLogToSession:(BMSession *)session kind:(BMLogKind)kind message:(NSString *)message {
    BMLogEntry *e = [[BMLogEntry alloc] init];
    e.kind = kind;
    e.message = message;
    e.timestamp = [NSDate date];
    [session.log addObject:e];
}

+ (void)seedBondsInSession:(BMSession *)session nets:(NSInteger)nets qualityBase:(CGFloat)qualityBase
                      seed:(uint32_t)seed forceMarginalIndex:(NSInteger)marginalIndex {
    BMRecipe *recipe = session.recipe;
    BMSample *sample = session.sample;
    uint32_t state = seed;
    NSInteger bondIndex = 0;
    NSArray<NSNumber *> *pattern = @[@1, @2];
    if (recipe.stitchEnabled) {
        NSArray<NSString *> *parts = [recipe.stitchMode componentsSeparatedByString:@"-"];
        NSMutableArray<NSNumber *> *p = [NSMutableArray array];
        for (NSString *part in parts) [p addObject:@([part integerValue])];
        if (p.count >= 2) pattern = p;
    }

    for (NSInteger netIdx = 0; netIdx < nets && netIdx < (NSInteger)sample.nets.count; netIdx++) {
        BMNet *net = sample.nets[netIdx];
        CGFloat totalR = 0.0;
        for (NSInteger ord = 0; ord < (NSInteger)pattern.count; ord++) {
            NSInteger set = pattern[ord].integerValue;
            BOOL second = (set == 2);
            CGFloat p = second ? recipe.power2 : recipe.power1;
            CGFloat t = second ? recipe.time2 : recipe.time1;
            CGFloat f = second ? recipe.force2 : recipe.force1;
            CGFloat noise = (BMRandomUnit(&state) * 6.0 - 3.0) * 0.45;
            CGFloat q = [BMMachineLimits clamp:qualityBase + noise - 0.05 * (CGFloat)netIdx min:82.0 max:99.0];
            if (bondIndex == marginalIndex) q = 84.0;
            CGFloat damage = 0.04 + 0.02 * BMRandomUnit(&state);
            CGFloat pStar, tStar, fStar, tempStar;
            [BMBondPhysics targetsForSample:sample recipe:recipe ordinal:(ord == 0 ? 0 : 1)
                                      power:&pStar time:&tStar force:&fStar temp:&tempStar
                                     sigmaP:NULL sigmaT:NULL sigmaF:NULL sigmaTemp:NULL];
            CGFloat strength = [BMBondPhysics strengthForQuality:q diameter:recipe.wireDiameterUM
                                                           force:f targetForce:fStar damage:damage];
            CGFloat rc = [BMBondPhysics resistanceForQuality:q diameter:recipe.wireDiameterUM padMetal:sample.padMetal];

            BMBond *bond = [[BMBond alloc] init];
            bond.netIndex = netIdx;
            bond.ordinal = ord;
            bond.power = p;
            bond.timeMS = t;
            bond.forceG = f;
            bond.temperatureC = recipe.stageTempC;
            bond.quality = q;
            bond.damage = damage;
            bond.strengthGF = strength;
            bond.resistanceMOhm = rc;
            bond.grade = [BMBondPhysics gradeForQuality:q];
            bond.defect = [BMBondPhysics defectForQuality:q damage:damage sample:sample];
            bond.stitch = (ord > 0 && ord < (NSInteger)pattern.count - 1);
            [net.bonds addObject:bond];
            [session.bonds addObject:bond];

            BMPad *pad = (ord == 0) ? net.chipPad : ((ord == (NSInteger)pattern.count - 1) ? net.linePad : net.stitchPad);
            pad.bonded = YES;
            pad.bondQuality = q;
            totalR += rc;
            bondIndex++;
        }
        totalR += [BMBondPhysics wireResistanceMOhmForDiameter:recipe.wireDiameterUM lengthMM:1.1];
        net.resistanceMOhm = totalR;
        net.closed = YES;

        BMLogEntry *e = [[BMLogEntry alloc] init];
        e.kind = BMLogKindBond;
        e.netLabel = net.label;
        e.message = [NSString stringWithFormat:@"Net closed · %ld bond%@ · %.1f gf · %.1f mΩ",
                     (long)net.bonds.count, net.bonds.count == 1 ? @"" : @"s",
                     net.bonds.lastObject.strengthGF, net.resistanceMOhm];
        BMBond *last = net.bonds.lastObject;
        e.gradeText = [last gradeText];
        e.strengthGF = last.strengthGF;
        e.resistanceMOhm = net.resistanceMOhm;
        e.timestamp = [NSDate dateWithTimeIntervalSinceNow:-60.0 * (CGFloat)(nets - netIdx)];
        [session.log addObject:e];
    }
}

+ (BMSession *)newSessionWithSample:(BMSample *)sample recipe:(BMRecipe *)recipe {
    BMSession *session = [[BMSession alloc] init];
    session.sample = sample;
    session.recipe = recipe;
    session.demo = NO;
    [self appendLogToSession:session kind:BMLogKindInfo
                     message:[NSString stringWithFormat:@"Session started · %@", sample.name]];
    return session;
}

+ (BMSession *)demoSession {
    BMSession *session = [[BMSession alloc] init];
    session.sample = [self demoSample];
    session.recipe = [BMRecipeLibrary defaultRecipe];
    session.demo = YES;
    [self appendLogToSession:session kind:BMLogKindInfo message:@"Demo lot loaded · SQ-01 · SC-2026-014"];
    [self appendLogToSession:session kind:BMLogKindInfo message:@"Recipe AL-25-SC applied · Al 25 µm"];
    [self seedBondsInSession:session nets:9 qualityBase:96.4 seed:0xB0D1A001u forceMarginalIndex:7];
    [self appendLogToSession:session kind:BMLogKindInfo message:@"Stage stable at 120 °C · vacuum 26.4 inHg"];
    return session;
}

+ (BMSession *)inspectionSession {
    BMSession *session = [[BMSession alloc] init];
    session.sample = [self demoSample];
    session.recipe = [BMRecipeLibrary defaultRecipe];
    session.demo = YES;
    [self appendLogToSession:session kind:BMLogKindInfo message:@"Inspection lot · SQ-01 · SC-2026-014"];
    [self seedBondsInSession:session nets:12 qualityBase:96.6 seed:0xB0D1A012u forceMarginalIndex:13];
    BMBond *first = session.bonds.firstObject;
    if (first) {
        first.pulled = YES;
        first.breakMode = BMBreakModeWire;
        first.strengthGF = 8.4;
        BMLogEntry *e = [[BMLogEntry alloc] init];
        e.kind = BMLogKindInfo;
        e.netLabel = session.sample.nets.firstObject.label;
        e.message = @"Pull test · 8.4 gf · wire break · pass";
        [session.log addObject:e];
    }
    [self appendLogToSession:session kind:BMLogKindInfo message:[NSString stringWithFormat:@"4-wire resistance · %.1f mΩ · all nets continuous", session.totalResistanceMOhm]];
    return session;
}

+ (BMSession *)cryostatSession {
    BMSession *session = [[BMSession alloc] init];
    session.sample = [self cryostatSample];
    session.recipe = [BMRecipeLibrary recipeForSample:session.sample];
    session.demo = YES;
    [self appendLogToSession:session kind:BMLogKindInfo message:@"Cryostat lot · MK-02 · SC-2026-021"];
    [self seedBondsInSession:session nets:16 qualityBase:96.8 seed:0x4D4B4944u forceMarginalIndex:21];
    [self appendLogToSession:session kind:BMLogKindInfo message:@"All 16 nets closed · cryostat interlock released"];
    return session;
}

@end

#pragma mark - BMRecipeLibrary

@implementation BMRecipeLibrary

+ (NSArray<BMRecipe *> *)builtInRecipes {
    NSMutableArray<BMRecipe *> *recipes = [NSMutableArray array];

    BMRecipe *sc = [[BMRecipe alloc] init];
    sc.identifier = @"AL-25-SC";
    sc.name = @"Al 25 µm · Superconducting";
    sc.summary = @"Gentle baseline for superconducting qubit and detector dies. Force-ramped.";
    sc.wireDiameterUM = 25.0;
    sc.wireMaterial = @"Al";
    sc.power1 = 0.55; sc.time1 = 45.0; sc.force1 = 45.0;
    sc.power2 = 0.48; sc.time2 = 40.0; sc.force2 = 40.0;
    sc.stageTempC = 120.0; sc.loopHeightMil = 8.0; sc.tailMil = 6.0; sc.pullbackPct = 35.0;
    sc.rampEnabled = YES; sc.rampMS = 60.0; sc.highPower = NO;
    sc.stitchMode = @"1-2-2"; sc.stitchEnabled = NO; sc.builtIn = YES;
    [recipes addObject:sc];

    BMRecipe *nbtin = [[BMRecipe alloc] init];
    nbtin.identifier = @"AL-25-NBTIN";
    nbtin.name = @"Al 25 µm · NbTiN pads";
    nbtin.summary = @"Higher power, force and stage temperature for NbTiN meanders and nanowires.";
    nbtin.wireDiameterUM = 25.0;
    nbtin.wireMaterial = @"Al";
    nbtin.power1 = 0.73; nbtin.time1 = 45.0; nbtin.force1 = 58.0;
    nbtin.power2 = 0.63; nbtin.time2 = 40.0; nbtin.force2 = 52.0;
    nbtin.stageTempC = 138.0; nbtin.loopHeightMil = 8.0; nbtin.tailMil = 6.0; nbtin.pullbackPct = 35.0;
    nbtin.rampEnabled = YES; nbtin.rampMS = 60.0; nbtin.highPower = NO;
    nbtin.stitchMode = @"1-2-2"; nbtin.stitchEnabled = NO; nbtin.builtIn = YES;
    [recipes addObject:nbtin];

    BMRecipe *gaas = [[BMRecipe alloc] init];
    gaas.identifier = @"AL-25-GAAS";
    gaas.name = @"Al 25 µm · GaAs gentle";
    gaas.summary = @"Low-force, low-temperature process for fragile III–V MMICs.";
    gaas.wireDiameterUM = 25.0;
    gaas.wireMaterial = @"Al";
    gaas.power1 = 0.40; gaas.time1 = 38.0; gaas.force1 = 32.0;
    gaas.power2 = 0.35; gaas.time2 = 34.0; gaas.force2 = 28.0;
    gaas.stageTempC = 80.0; gaas.loopHeightMil = 7.0; gaas.tailMil = 6.0; gaas.pullbackPct = 40.0;
    gaas.rampEnabled = YES; gaas.rampMS = 80.0; gaas.highPower = NO;
    gaas.stitchMode = @"1-2-2"; gaas.stitchEnabled = NO; gaas.builtIn = YES;
    [recipes addObject:gaas];

    BMRecipe *pwr = [[BMRecipe alloc] init];
    pwr.identifier = @"AL-50-PWR";
    pwr.name = @"Al 50 µm · Power";
    pwr.summary = @"High-force process for 2 mil aluminium wire and power pads.";
    pwr.wireDiameterUM = 50.0;
    pwr.wireMaterial = @"Al";
    pwr.power1 = 1.45; pwr.time1 = 70.0; pwr.force1 = 95.0;
    pwr.power2 = 1.25; pwr.time2 = 60.0; pwr.force2 = 85.0;
    pwr.stageTempC = 150.0; pwr.loopHeightMil = 10.0; pwr.tailMil = 8.0; pwr.pullbackPct = 45.0;
    pwr.rampEnabled = YES; pwr.rampMS = 70.0; pwr.highPower = YES;
    pwr.stitchMode = @"1-2-2"; pwr.stitchEnabled = NO; pwr.builtIn = YES;
    [recipes addObject:pwr];

    BMRecipe *fine = [[BMRecipe alloc] init];
    fine.identifier = @"AL-12-FINE";
    fine.name = @"Al 12.7 µm · Fine pitch";
    fine.summary = @"Fine-wire recipe for dense pad arrays and short loops.";
    fine.wireDiameterUM = 12.7;
    fine.wireMaterial = @"Al";
    fine.power1 = 0.32; fine.time1 = 28.0; fine.force1 = 22.0;
    fine.power2 = 0.28; fine.time2 = 25.0; fine.force2 = 20.0;
    fine.stageTempC = 110.0; fine.loopHeightMil = 6.0; fine.tailMil = 4.0; fine.pullbackPct = 30.0;
    fine.rampEnabled = YES; fine.rampMS = 50.0; fine.highPower = NO;
    fine.stitchMode = @"1-2-2"; fine.stitchEnabled = NO; fine.builtIn = YES;
    [recipes addObject:fine];

    BMRecipe *gold = [[BMRecipe alloc] init];
    gold.identifier = @"AU-25-GOLD";
    gold.name = @"Au 25 µm · Gold";
    gold.summary = @"Gold wire and gold pad process for III–V and test vehicles.";
    gold.wireDiameterUM = 25.0;
    gold.wireMaterial = @"Au";
    gold.power1 = 0.48; gold.time1 = 40.0; gold.force1 = 35.0;
    gold.power2 = 0.42; gold.time2 = 35.0; gold.force2 = 32.0;
    gold.stageTempC = 150.0; gold.loopHeightMil = 8.0; gold.tailMil = 6.0; gold.pullbackPct = 35.0;
    gold.rampEnabled = YES; gold.rampMS = 60.0; gold.highPower = NO;
    gold.stitchMode = @"1-2-2"; gold.stitchEnabled = NO; gold.builtIn = YES;
    [recipes addObject:gold];

    return recipes;
}

+ (BMRecipe *)defaultRecipe {
    return [[self builtInRecipes] firstObject];
}

+ (BMRecipe *)recipeForSample:(BMSample *)sample {
    if (sample.kind == BMSampleKindIII_V) return [self recipeWithIdentifier:@"AL-25-GAAS"];
    if ([sample.padMetal isEqualToString:@"NbTiN"]) return [self recipeWithIdentifier:@"AL-25-NBTIN"];
    return [self defaultRecipe];
}

+ (BMRecipe *)recipeWithIdentifier:(NSString *)identifier {
    for (BMRecipe *r in [self builtInRecipes]) {
        if ([r.identifier isEqualToString:identifier]) return [r copy];
    }
    return nil;
}

@end
