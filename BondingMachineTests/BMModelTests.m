#import <XCTest/XCTest.h>
#import "BMTestSupport.h"
#import "BMBondPhysics.h"

@interface BMModelTests : XCTestCase
@end

@implementation BMModelTests

- (void)testMachineLimits {
    XCTAssertEqual([BMMachineLimits minPowerLow], 0.0);
    XCTAssertEqual([BMMachineLimits maxPowerLow], 1.0);
    XCTAssertEqual([BMMachineLimits maxPowerHigh], 2.0);
    XCTAssertEqual([BMMachineLimits minTimeMS], 10.0);
    XCTAssertEqual([BMMachineLimits maxTimeMS], 400.0);
    XCTAssertEqual([BMMachineLimits minForceG], 15.0);
    XCTAssertEqual([BMMachineLimits maxForceG], 150.0);
    XCTAssertEqual([BMMachineLimits minStageTempC], 22.0);
    XCTAssertEqual([BMMachineLimits maxStageTempC], 250.0);
    XCTAssertEqual([BMMachineLimits minWireUM], 12.7);
    XCTAssertEqual([BMMachineLimits maxWireUM], 50.8);
    XCTAssertEqual([BMMachineLimits minVacuumInHg], 20.0);
    XCTAssertEqual([BMMachineLimits ambientC], 22.0);
    XCTAssertEqual([BMMachineLimits zTravelMM], 12.7);
    XCTAssertEqual([BMMachineLimits toolLifeBonds], 50000);
    XCTAssertEqual([BMMachineLimits maxFreeformContacts], 20);
    XCTAssertEqual([BMMachineLimits freeformDieInsetMM], 0.30);
    XCTAssertEqual([BMMachineLimits freeformMinSpacingMM], 0.45);
    XCTAssertEqual([BMMachineLimits freeformChipPadWidthMM], 0.22);
    XCTAssertEqual([BMMachineLimits freeformChipPadHeightMM], 0.28);
    XCTAssertEqual([BMMachineLimits freeformStitchOffsetMM], 0.55);
    XCTAssertEqual([BMMachineLimits freeformLineOffsetMM], 1.05);

    XCTAssertEqual([BMMachineLimits clamp:5 min:0 max:1], 1.0);
    XCTAssertEqual([BMMachineLimits clamp:-5 min:0 max:1], 0.0);
    XCTAssertEqual([BMMachineLimits clamp:0.5 min:0 max:1], 0.5);

    XCTAssertEqualObjects([BMMachineLimits stringFromTemperature:120.4], @"120 °C");
    XCTAssertEqualObjects([BMMachineLimits stringFromTemperature:22.0], @"22 °C");
    XCTAssertEqualObjects([BMMachineLimits stringFromMicrons:25.0], @"25.0 µm");
    XCTAssertEqualObjects([BMMachineLimits stringFromMicrons:12.7], @"12.7 µm");
}

- (void)testSampleLibraryContents {
    NSArray<BMSample *> *samples = [BMSampleLibrary allSamples];
    XCTAssertEqual(samples.count, 7);
    NSArray<NSString *> *ids = @[@"SQ-01", @"MK-02", @"SN-03", @"GA-04", @"PH-05", @"TC-06", @"FF-01"];
    for (NSUInteger i = 0; i < ids.count; i++) {
        XCTAssertEqualObjects(samples[i].identifier, ids[i]);
    }

    BMSample *sq = [BMSampleLibrary sampleWithIdentifier:@"SQ-01"];
    XCTAssertEqualObjects(sq.name, @"Superconducting transmon qubit");
    XCTAssertEqualObjects(sq.lot, @"SC-2026-014");
    XCTAssertEqual(sq.kind, BMSampleKindSuperconducting);
    XCTAssertEqualWithAccuracy(sq.dieWidthMM, 4.2, 1e-9);
    XCTAssertEqualWithAccuracy(sq.dieHeightMM, 4.2, 1e-9);
    XCTAssertEqualObjects(sq.padMetal, @"Al");
    XCTAssertEqualWithAccuracy(sq.maxStageTempC, 150.0, 1e-9);
    XCTAssertTrue(sq.fragile);
    XCTAssertTrue(sq.superconducting);
    XCTAssertFalse(sq.freeform);
    XCTAssertEqualWithAccuracy(sq.tcKelvin, 1.20, 1e-9);
    XCTAssertEqualWithAccuracy(sq.baseTempK, 0.010, 1e-9);
    XCTAssertEqualObjects(sq.experimentUnit, @"GHz");
    XCTAssertEqualObjects(sq.structure, @"resonator");
    XCTAssertEqualObjects(sq.accentHex, @"#A78BFA");
    XCTAssertEqual(sq.nets.count, 12);
    XCTAssertEqual(sq.padCount, 36);
    XCTAssertEqualObjects(sq.nets.firstObject.label, @"Q1.DRV");
    XCTAssertEqualObjects(sq.nets.lastObject.label, @"GND");

    BMSample *mk = [BMSampleLibrary sampleWithIdentifier:@"MK-02"];
    XCTAssertEqual(mk.nets.count, 16);
    XCTAssertEqualObjects(mk.padMetal, @"NbTiN");
    XCTAssertEqualWithAccuracy(mk.baseTempK, 0.100, 1e-9);
    XCTAssertEqualWithAccuracy(mk.tcKelvin, 12.40, 1e-9);
    XCTAssertEqualObjects(mk.accentHex, @"#63D8FF");
    XCTAssertEqualObjects([mk baseTemperatureText], @"100 mK");

    BMSample *sn = [BMSampleLibrary sampleWithIdentifier:@"SN-03"];
    XCTAssertEqual(sn.nets.count, 8);
    XCTAssertEqualObjects(sn.padMetal, @"NbTiN");
    XCTAssertEqualWithAccuracy(sn.maxStageTempC, 140.0, 1e-9);
    XCTAssertEqualWithAccuracy(sn.baseTempK, 1.50, 1e-9);
    XCTAssertEqualObjects([sn baseTemperatureText], @"1.5 K");

    BMSample *ga = [BMSampleLibrary sampleWithIdentifier:@"GA-04"];
    XCTAssertEqual(ga.kind, BMSampleKindIII_V);
    XCTAssertEqual(ga.nets.count, 10);
    XCTAssertEqualObjects(ga.padMetal, @"Au");
    XCTAssertEqualWithAccuracy(ga.maxStageTempC, 100.0, 1e-9);
    XCTAssertTrue(ga.fragile);
    XCTAssertFalse(ga.superconducting);
    XCTAssertEqualObjects([ga baseTemperatureText], @"300.0 K");
    XCTAssertEqualObjects(ga.kindText, @"III–V MMIC");

    BMSample *ph = [BMSampleLibrary sampleWithIdentifier:@"PH-05"];
    XCTAssertEqual(ph.kind, BMSampleKindSilicon);
    XCTAssertEqual(ph.nets.count, 10);
    XCTAssertFalse(ph.fragile);
    XCTAssertEqualObjects(ph.kindText, @"SILICON PHOTONIC");

    BMSample *tc = [BMSampleLibrary sampleWithIdentifier:@"TC-06"];
    XCTAssertEqual(tc.kind, BMSampleKindCalibration);
    XCTAssertEqual(tc.nets.count, 20);
    XCTAssertEqualObjects(tc.kindText, @"CALIBRATION");

    XCTAssertEqualObjects([sq kindText], @"SUPERCONDUCTING");
    XCTAssertEqualObjects([sq baseTemperatureText], @"10 mK");

    XCTAssertNil([BMSampleLibrary sampleWithIdentifier:@"NOPE"]);
    XCTAssertEqualObjects([BMSampleLibrary demoSample].identifier, @"SQ-01");
    XCTAssertEqualObjects([BMSampleLibrary cryostatSample].identifier, @"MK-02");
    XCTAssertEqualObjects([BMSampleLibrary freeformSample].identifier, @"FF-01");
}

- (void)testFreeformSampleDefinition {
    BMSample *ff = [BMSampleLibrary freeformSample];
    XCTAssertNotNil(ff);
    XCTAssertEqualObjects(ff.name, @"Freeform practice chip");
    XCTAssertEqualObjects(ff.lot, @"PRAC-2026-001");
    XCTAssertEqual(ff.kind, BMSampleKindFreeform);
    XCTAssertTrue(ff.freeform);
    XCTAssertFalse(ff.superconducting);
    XCTAssertFalse(ff.fragile);
    XCTAssertEqualWithAccuracy(ff.dieWidthMM, 4.0, 1e-9);
    XCTAssertEqualWithAccuracy(ff.dieHeightMM, 4.0, 1e-9);
    XCTAssertEqualObjects(ff.padMetal, @"Al");
    XCTAssertEqualWithAccuracy(ff.maxStageTempC, 200.0, 1e-9);
    XCTAssertEqualObjects(ff.structure, @"freeform");
    XCTAssertEqualObjects(ff.accentHex, @"#FF8A65");
    XCTAssertEqual(ff.nets.count, 0);
    XCTAssertEqualObjects(ff.kindText, @"FREEFORM");
}

- (void)testSampleNetGeometry {
    BMSample *sq = [BMSampleLibrary demoSample];
    BMNet *n0 = sq.nets[0];
    XCTAssertEqualObjects(n0.identifier, @"N01");
    XCTAssertEqualObjects(n0.label, @"Q1.DRV");
    XCTAssertEqual(n0.index, 0);
    XCTAssertFalse(n0.closed);
    XCTAssertFalse(n0.damaged);
    XCTAssertFalse(n0.pullTested);

    CGFloat ySpan = 4.2 * 0.70;
    CGFloat spacing = ySpan / 5.0;
    XCTAssertEqualWithAccuracy(n0.chipPad.stagePoint.x, -(2.1 - 0.30), 1e-9);
    XCTAssertEqualWithAccuracy(n0.chipPad.stagePoint.y, -ySpan / 2.0, 1e-9);
    XCTAssertEqualWithAccuracy(n0.chipPad.widthMM, 0.13, 1e-9);
    XCTAssertEqualWithAccuracy(n0.chipPad.heightMM, 0.19, 1e-9);
    XCTAssertEqualObjects(n0.chipPad.metal, @"Al");
    XCTAssertFalse(n0.chipPad.lineSide);
    XCTAssertEqual(n0.chipPad.netIndex, 0);

    XCTAssertEqualWithAccuracy(n0.linePad.stagePoint.x, -(2.1 + 1.05), 1e-9);
    XCTAssertEqualWithAccuracy(n0.linePad.stagePoint.y, -ySpan / 2.0, 1e-9);
    XCTAssertEqualObjects(n0.linePad.metal, @"Au");
    XCTAssertTrue(n0.linePad.lineSide);
    XCTAssertEqualWithAccuracy(n0.linePad.widthMM, 0.20, 1e-9);
    XCTAssertEqualWithAccuracy(n0.linePad.heightMM, 0.26, 1e-9);

    XCTAssertEqualWithAccuracy(n0.stitchPad.stagePoint.x, -(2.1 + 0.55), 1e-9);
    XCTAssertEqualWithAccuracy(n0.stitchPad.stagePoint.y, -ySpan / 2.0, 1e-9);
    XCTAssertEqualObjects(n0.stitchPad.metal, @"Au");
    XCTAssertTrue(n0.stitchPad.lineSide);
    XCTAssertEqualWithAccuracy(n0.stitchPad.widthMM, 0.16, 1e-9);
    XCTAssertEqualWithAccuracy(n0.stitchPad.heightMM, 0.22, 1e-9);

    // Right-hand side net shares the row, mirrored in X.
    BMNet *n1 = sq.nets[1];
    XCTAssertEqualObjects(n1.label, @"Q1.RO");
    XCTAssertEqualObjects(n1.identifier, @"N02");
    XCTAssertEqualWithAccuracy(n1.chipPad.stagePoint.x, 2.1 - 0.30, 1e-9);
    XCTAssertEqualWithAccuracy(n1.chipPad.stagePoint.y, -ySpan / 2.0, 1e-9);
    XCTAssertEqualWithAccuracy(n1.linePad.stagePoint.x, 2.1 + 1.05, 1e-9);
    XCTAssertEqualWithAccuracy(n1.stitchPad.stagePoint.x, 2.1 + 0.55, 1e-9);

    BMNet *last = sq.nets[11];
    XCTAssertEqualObjects(last.label, @"GND");
    XCTAssertEqualObjects(last.identifier, @"N12");
    XCTAssertEqualWithAccuracy(last.chipPad.stagePoint.y, ySpan / 2.0, 1e-9);
    XCTAssertEqualWithAccuracy(last.chipPad.stagePoint.y - n0.chipPad.stagePoint.y, spacing * 5.0, 1e-9);
}

- (void)testFreeformNetFactory {
    BMNet *left = [BMSampleLibrary freeformNetWithLabel:@"P1" index:0 x:-1.25 y:0.60 dieWidth:4.0 metal:@"Al"];
    XCTAssertEqualObjects(left.identifier, @"N01");
    XCTAssertEqualObjects(left.label, @"P1");
    XCTAssertEqual(left.index, 0);
    XCTAssertFalse(left.closed);
    XCTAssertEqualWithAccuracy(left.chipPad.stagePoint.x, -1.25, 1e-9);
    XCTAssertEqualWithAccuracy(left.chipPad.stagePoint.y, 0.60, 1e-9);
    XCTAssertEqualWithAccuracy(left.chipPad.widthMM, 0.22, 1e-9);
    XCTAssertEqualWithAccuracy(left.chipPad.heightMM, 0.28, 1e-9);
    XCTAssertEqualObjects(left.chipPad.metal, @"Al");
    XCTAssertFalse(left.chipPad.lineSide);
    XCTAssertEqual(left.chipPad.netIndex, 0);
    XCTAssertEqualWithAccuracy(left.stitchPad.stagePoint.x, -(2.0 + 0.55), 1e-9);
    XCTAssertEqualWithAccuracy(left.stitchPad.stagePoint.y, 0.60, 1e-9);
    XCTAssertEqualWithAccuracy(left.stitchPad.widthMM, 0.16, 1e-9);
    XCTAssertEqualWithAccuracy(left.stitchPad.heightMM, 0.22, 1e-9);
    XCTAssertEqualObjects(left.stitchPad.metal, @"Au");
    XCTAssertTrue(left.stitchPad.lineSide);
    XCTAssertEqual(left.stitchPad.netIndex, 0);
    XCTAssertEqualWithAccuracy(left.linePad.stagePoint.x, -(2.0 + 1.05), 1e-9);
    XCTAssertEqualWithAccuracy(left.linePad.stagePoint.y, 0.60, 1e-9);
    XCTAssertEqualWithAccuracy(left.linePad.widthMM, 0.20, 1e-9);
    XCTAssertEqualWithAccuracy(left.linePad.heightMM, 0.26, 1e-9);
    XCTAssertEqualObjects(left.linePad.metal, @"Au");
    XCTAssertTrue(left.linePad.lineSide);

    BMNet *right = [BMSampleLibrary freeformNetWithLabel:@"P3" index:2 x:1.0 y:-0.4 dieWidth:4.0 metal:@"Au"];
    XCTAssertEqualObjects(right.identifier, @"N03");
    XCTAssertEqual(right.index, 2);
    XCTAssertEqualWithAccuracy(right.stitchPad.stagePoint.x, 2.0 + 0.55, 1e-9);
    XCTAssertEqualWithAccuracy(right.linePad.stagePoint.x, 2.0 + 1.05, 1e-9);
    XCTAssertEqualWithAccuracy(right.chipPad.stagePoint.x, 1.0, 1e-9);
    XCTAssertEqualObjects(right.chipPad.metal, @"Au");
    XCTAssertEqual(right.chipPad.netIndex, 2);
    XCTAssertEqual(right.linePad.netIndex, 2);
    XCTAssertEqual(right.stitchPad.netIndex, 2);

    // x == 0 routes to the right-hand line pads; nil metal falls back to Al.
    BMNet *center = [BMSampleLibrary freeformNetWithLabel:@"P2" index:1 x:0.0 y:0.0 dieWidth:4.0 metal:(NSString *)nil];
    XCTAssertEqualWithAccuracy(center.linePad.stagePoint.x, 3.05, 1e-9);
    XCTAssertEqualWithAccuracy(center.stitchPad.stagePoint.x, 2.55, 1e-9);
    XCTAssertEqualObjects(center.chipPad.metal, @"Al");
}

- (void)testSessionStatisticsAndDemoLots {
    BMSession *empty = [[BMSession alloc] init];
    XCTAssertEqual(empty.goodBondCount, 0);
    XCTAssertEqual(empty.yieldPercent, 0.0);
    XCTAssertEqual(empty.averageQuality, 0.0);
    XCTAssertEqual(empty.averageStrengthGF, 0.0);
    XCTAssertEqual(empty.totalResistanceMOhm, 0.0);
    XCTAssertEqualObjects(empty.operatorName, @"LAB-OP");
    XCTAssertNotNil(empty.startedAt);
    XCTAssertNotNil(empty.bonds);
    XCTAssertNotNil(empty.log);

    BMSession *demo = [BMSampleLibrary demoSession];
    XCTAssertTrue(demo.demo);
    XCTAssertEqualObjects(demo.sample.identifier, @"SQ-01");
    XCTAssertEqualObjects(demo.recipe.identifier, @"AL-25-SC");
    XCTAssertEqual(demo.bonds.count, 18);
    XCTAssertEqual(demo.goodBondCount, 17);
    XCTAssertEqualWithAccuracy(demo.yieldPercent, 100.0 * 17.0 / 18.0, 1e-6);
    XCTAssertEqual(demo.closedNetCount, 9);
    XCTAssertEqual(demo.sample.closedNetCount, 9);
    XCTAssertEqual(demo.log.count, 12);
    XCTAssertTrue([demo.log.firstObject.message hasPrefix:@"Demo lot loaded"]);
    XCTAssertEqual(demo.log.firstObject.kind, BMLogKindInfo);
    XCTAssertTrue([demo.log.lastObject.message hasPrefix:@"Stage stable at 120 °C"]);
    XCTAssertGreaterThan(demo.averageQuality, 90.0);
    XCTAssertGreaterThan(demo.averageStrengthGF, 8.0);
    XCTAssertGreaterThan(demo.totalResistanceMOhm, 100.0);
    NSInteger aCount = 0, bCount = 0;
    for (BMBond *b in demo.bonds) {
        if (b.grade == BMBondGradeA) aCount++;
        else if (b.grade == BMBondGradeB) bCount++;
    }
    XCTAssertEqual(aCount, 17);
    XCTAssertEqual(bCount, 1);
    XCTAssertEqual(demo.bonds[7].grade, BMBondGradeB);
    XCTAssertEqualWithAccuracy(demo.bonds[7].quality, 84.0, 1e-9);
    XCTAssertFalse(demo.bonds[7].stitch);
    for (NSInteger i = 0; i < 9; i++) {
        BMNet *net = demo.sample.nets[i];
        XCTAssertTrue(net.closed);
        XCTAssertEqual(net.bonds.count, 2);
        XCTAssertTrue(net.chipPad.bonded);
        XCTAssertTrue(net.linePad.bonded);
        XCTAssertFalse(net.stitchPad.bonded);
        XCTAssertGreaterThan(net.resistanceMOhm, 0);
        XCTAssertEqualObjects(net.bonds[0].defect, @"—");
    }
    XCTAssertFalse(demo.sample.nets[9].closed);
    XCTAssertEqual(demo.sample.nets[9].bonds.count, 0);
    // Log entries carry net labels and grades for bond logs.
    NSInteger bondLogs = 0;
    for (BMLogEntry *e in demo.log) {
        if (e.kind == BMLogKindBond) {
            bondLogs++;
            XCTAssertTrue([e.message hasPrefix:@"Net closed"]);
            XCTAssertTrue([e.message containsString:@"2 bonds"]);
            XCTAssertTrue([e.netLabel length] > 0);
            XCTAssertTrue([e.gradeText length] > 0);
            XCTAssertGreaterThan(e.strengthGF, 0);
            XCTAssertGreaterThan(e.resistanceMOhm, 0);
        }
    }
    XCTAssertEqual(bondLogs, 9);

    BMSession *insp = [BMSampleLibrary inspectionSession];
    XCTAssertTrue(insp.demo);
    XCTAssertEqual(insp.bonds.count, 24);
    XCTAssertEqual(insp.closedNetCount, 12);
    XCTAssertEqual(insp.goodBondCount, 23);
    XCTAssertEqualWithAccuracy(insp.yieldPercent, 100.0 * 23.0 / 24.0, 1e-6);
    XCTAssertEqual(insp.bonds[13].grade, BMBondGradeB);
    XCTAssertTrue(insp.bonds.firstObject.pulled);
    XCTAssertEqual(insp.bonds.firstObject.breakMode, BMBreakModeWire);
    XCTAssertEqualWithAccuracy(insp.bonds.firstObject.strengthGF, 8.4, 1e-9);
    XCTAssertTrue([insp.bonds.firstObject breakModeText] != nil);
    XCTAssertEqual(insp.log.count, 15);
    XCTAssertTrue([insp.log.firstObject.message hasPrefix:@"Inspection lot"]);
    BMLogEntry *pullLog = nil, *resLog = nil;
    for (BMLogEntry *e in insp.log) {
        if ([e.message hasPrefix:@"Pull test"]) pullLog = e;
        if ([e.message hasPrefix:@"4-wire resistance"]) resLog = e;
    }
    XCTAssertNotNil(pullLog);
    XCTAssertEqualObjects(pullLog.message, @"Pull test · 8.4 gf · wire break · pass");
    XCTAssertEqualObjects(pullLog.netLabel, @"Q1.DRV");
    XCTAssertNotNil(resLog);
    XCTAssertTrue([resLog.message containsString:@"all nets continuous"]);
    NSString *expectedResLog = [NSString stringWithFormat:@"4-wire resistance · %.1f mΩ · all nets continuous", insp.totalResistanceMOhm];
    XCTAssertEqualObjects(resLog.message, expectedResLog);

    BMSession *cryo = [BMSampleLibrary cryostatSession];
    XCTAssertEqualObjects(cryo.sample.identifier, @"MK-02");
    XCTAssertEqual(cryo.bonds.count, 32);
    XCTAssertEqual(cryo.closedNetCount, 16);
    XCTAssertEqual(cryo.goodBondCount, 31);
    XCTAssertEqualWithAccuracy(cryo.yieldPercent, 100.0 * 31.0 / 32.0, 1e-6);
    XCTAssertEqual(cryo.bonds[21].grade, BMBondGradeB);
    XCTAssertEqual(cryo.log.count, 18);
    XCTAssertTrue([cryo.log.firstObject.message hasPrefix:@"Cryostat lot"]);
    XCTAssertTrue([cryo.log.lastObject.message containsString:@"cryostat interlock released"]);

    BMSession *fresh = [BMSampleLibrary newSessionWithSample:[BMSampleLibrary demoSample] recipe:[BMRecipeLibrary defaultRecipe]];
    XCTAssertFalse(fresh.demo);
    XCTAssertEqual(fresh.bonds.count, 0);
    XCTAssertEqual(fresh.log.count, 1);
    XCTAssertTrue([fresh.log.firstObject.message hasPrefix:@"Session started · "]);
    XCTAssertEqual(fresh.closedNetCount, 0);
    XCTAssertEqualWithAccuracy(fresh.yieldPercent, 0.0, 1e-9);
}

- (void)testRecipeLibrary {
    NSArray<BMRecipe *> *builtIn = [BMRecipeLibrary builtInRecipes];
    XCTAssertEqual(builtIn.count, 6);
    NSArray<NSString *> *ids = @[@"AL-25-SC", @"AL-25-NBTIN", @"AL-25-GAAS", @"AL-50-PWR", @"AL-12-FINE", @"AU-25-GOLD"];
    for (NSUInteger i = 0; i < ids.count; i++) {
        XCTAssertEqualObjects(builtIn[i].identifier, ids[i]);
        XCTAssertTrue(builtIn[i].builtIn);
        XCTAssertEqual([builtIn[i] validationWarnings].count, 0);
        BMRecipe *clamped = [builtIn[i] copy];
        [clamped clampToLimits];
        XCTAssertEqualWithAccuracy(clamped.power1, builtIn[i].power1, 1e-9, @"%@ power1 should be in range", ids[i]);
        XCTAssertEqualWithAccuracy(clamped.power2, builtIn[i].power2, 1e-9, @"%@ power2 should be in range", ids[i]);
    }

    BMRecipe *sc = builtIn[0];
    XCTAssertEqualObjects(sc.name, @"Al 25 µm · Superconducting");
    XCTAssertEqualWithAccuracy(sc.wireDiameterUM, 25.0, 1e-9);
    XCTAssertEqualWithAccuracy(sc.power1, 0.55, 1e-9);
    XCTAssertEqualWithAccuracy(sc.time1, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(sc.force1, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(sc.power2, 0.48, 1e-9);
    XCTAssertEqualWithAccuracy(sc.time2, 40.0, 1e-9);
    XCTAssertEqualWithAccuracy(sc.force2, 40.0, 1e-9);
    XCTAssertEqualWithAccuracy(sc.stageTempC, 120.0, 1e-9);
    XCTAssertEqualWithAccuracy(sc.loopHeightMil, 8.0, 1e-9);
    XCTAssertEqualWithAccuracy(sc.tailMil, 6.0, 1e-9);
    XCTAssertEqualWithAccuracy(sc.pullbackPct, 35.0, 1e-9);
    XCTAssertTrue(sc.rampEnabled);
    XCTAssertEqualWithAccuracy(sc.rampMS, 60.0, 1e-9);
    XCTAssertFalse(sc.highPower);
    XCTAssertEqualObjects(sc.stitchMode, @"1-2-2");
    XCTAssertFalse(sc.stitchEnabled);

    BMRecipe *nbtin = builtIn[1];
    XCTAssertEqualObjects(nbtin.identifier, @"AL-25-NBTIN");
    XCTAssertEqualObjects(nbtin.name, @"Al 25 µm · NbTiN pads");
    XCTAssertEqualWithAccuracy(nbtin.power1, 0.73, 1e-9);
    XCTAssertEqualWithAccuracy(nbtin.force1, 58.0, 1e-9);
    XCTAssertEqualWithAccuracy(nbtin.power2, 0.63, 1e-9);
    XCTAssertEqualWithAccuracy(nbtin.force2, 52.0, 1e-9);
    XCTAssertEqualWithAccuracy(nbtin.stageTempC, 138.0, 1e-9);
    XCTAssertFalse(nbtin.highPower);
    XCTAssertTrue(nbtin.rampEnabled);

    BMRecipe *pwr = builtIn[3];
    XCTAssertEqualObjects(pwr.identifier, @"AL-50-PWR");
    XCTAssertEqualWithAccuracy(pwr.wireDiameterUM, 50.0, 1e-9);
    XCTAssertTrue(pwr.highPower);
    XCTAssertGreaterThan(pwr.power1, 1.0);

    BMRecipe *fine = builtIn[4];
    XCTAssertEqualWithAccuracy(fine.wireDiameterUM, 12.7, 1e-9);
    BMRecipe *gold = builtIn[5];
    XCTAssertEqualObjects(gold.wireMaterial, @"Au");

    XCTAssertEqualObjects([BMRecipeLibrary defaultRecipe].identifier, @"AL-25-SC");

    BMSample *ga = [BMSampleLibrary sampleWithIdentifier:@"GA-04"];
    XCTAssertEqualObjects([BMRecipeLibrary recipeForSample:ga].identifier, @"AL-25-GAAS");
    for (NSString *sid in @[@"MK-02", @"SN-03"]) {
        BMSample *s = [BMSampleLibrary sampleWithIdentifier:sid];
        XCTAssertEqualObjects([BMRecipeLibrary recipeForSample:s].identifier, @"AL-25-NBTIN", @"%@", sid);
    }
    for (NSString *sid in @[@"SQ-01", @"PH-05", @"TC-06", @"FF-01"]) {
        BMSample *s = [BMSampleLibrary sampleWithIdentifier:sid];
        XCTAssertEqualObjects([BMRecipeLibrary recipeForSample:s].identifier, @"AL-25-SC", @"%@", sid);
    }
    // The auto-selected NbTiN recipe reaches A-grade on both bonds at the stabilized stage temperature.
    for (NSString *sid in @[@"MK-02", @"SN-03"]) {
        BMSample *s = [BMSampleLibrary sampleWithIdentifier:sid];
        BMRecipe *r = [BMRecipeLibrary recipeForSample:s];
        CGFloat p1, t1, f1, temp1, p2, t2, f2, temp2;
        [BMBondPhysics targetsForSample:s recipe:r ordinal:0 power:&p1 time:&t1 force:&f1 temp:&temp1 sigmaP:NULL sigmaT:NULL sigmaF:NULL sigmaTemp:NULL];
        [BMBondPhysics targetsForSample:s recipe:r ordinal:1 power:&p2 time:&t2 force:&f2 temp:&temp2 sigmaP:NULL sigmaT:NULL sigmaF:NULL sigmaTemp:NULL];
        CGFloat q1 = [BMBondPhysics qualityForSample:s recipe:r ordinal:0 power:r.power1 time:r.time1 force:r.force1 temperature:r.stageTempC - 3.0 toolWear:0.02 noise:0];
        CGFloat q2 = [BMBondPhysics qualityForSample:s recipe:r ordinal:1 power:r.power2 time:r.time2 force:r.force2 temperature:r.stageTempC - 3.0 toolWear:0.02 noise:0];
        XCTAssertGreaterThanOrEqual(q1, 92.0, @"%@ first bond", sid);
        XCTAssertGreaterThanOrEqual(q2, 92.0, @"%@ second bond", sid);
        XCTAssertEqual([BMBondPhysics gradeForQuality:q1], BMBondGradeA, @"%@ first bond", sid);
        XCTAssertEqual([BMBondPhysics gradeForQuality:q2], BMBondGradeA, @"%@ second bond", sid);
        XCTAssertLessThanOrEqual(r.stageTempC, s.maxStageTempC - 2.0, @"%@ setpoint must stay below the die limit", sid);
    }
    XCTAssertNil([BMRecipeLibrary recipeWithIdentifier:@"UNKNOWN"]);

    // recipeWithIdentifier returns an independent copy.
    BMRecipe *r1 = [BMRecipeLibrary recipeWithIdentifier:@"AL-25-SC"];
    r1.power1 = 0.1;
    BMRecipe *r2 = [BMRecipeLibrary recipeWithIdentifier:@"AL-25-SC"];
    XCTAssertEqualWithAccuracy(r2.power1, 0.55, 1e-9);
    XCTAssertNotEqual(r1, r2);
}

- (void)testRecipeDefaultsCopyAndClamping {
    BMRecipe *r = [[BMRecipe alloc] init];
    XCTAssertEqual(r.identifier.length, 36);
    XCTAssertEqualObjects(r.name, @"Untitled recipe");
    XCTAssertEqualObjects(r.summary, @"");
    XCTAssertEqualWithAccuracy(r.wireDiameterUM, 25.0, 1e-9);
    XCTAssertEqualObjects(r.wireMaterial, @"Al");
    XCTAssertEqualWithAccuracy(r.power1, 0.55, 1e-9);
    XCTAssertEqualWithAccuracy(r.time1, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(r.force1, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(r.power2, 0.48, 1e-9);
    XCTAssertEqualWithAccuracy(r.time2, 40.0, 1e-9);
    XCTAssertEqualWithAccuracy(r.force2, 40.0, 1e-9);
    XCTAssertEqualWithAccuracy(r.stageTempC, 120.0, 1e-9);
    XCTAssertEqualWithAccuracy(r.loopHeightMil, 8.0, 1e-9);
    XCTAssertEqualWithAccuracy(r.tailMil, 6.0, 1e-9);
    XCTAssertEqualWithAccuracy(r.pullbackPct, 35.0, 1e-9);
    XCTAssertTrue(r.rampEnabled);
    XCTAssertEqualWithAccuracy(r.rampMS, 60.0, 1e-9);
    XCTAssertFalse(r.highPower);
    XCTAssertEqualObjects(r.stitchMode, @"1-2-2");
    XCTAssertFalse(r.stitchEnabled);
    XCTAssertFalse(r.builtIn);
    XCTAssertEqualObjects(r.wireDescription, @"Al 25.0 µm");

    r.identifier = @"CUSTOM-1";
    r.name = @"Custom";
    r.summary = @"Summary";
    r.wireDiameterUM = 30.0;
    r.wireMaterial = @"Au";
    r.power1 = 0.61; r.time1 = 50; r.force1 = 52;
    r.power2 = 0.51; r.time2 = 44; r.force2 = 46;
    r.stageTempC = 140; r.loopHeightMil = 9; r.tailMil = 7; r.pullbackPct = 42;
    r.rampEnabled = NO; r.rampMS = 75; r.highPower = YES;
    r.stitchMode = @"1-2-1"; r.stitchEnabled = YES; r.builtIn = YES;
    BMRecipe *copy = [r copy];
    XCTAssertEqualObjects(copy.identifier, @"CUSTOM-1");
    XCTAssertEqualObjects(copy.name, @"Custom");
    XCTAssertEqualObjects(copy.summary, @"Summary");
    XCTAssertEqualWithAccuracy(copy.wireDiameterUM, 30.0, 1e-9);
    XCTAssertEqualObjects(copy.wireMaterial, @"Au");
    XCTAssertEqualWithAccuracy(copy.power1, 0.61, 1e-9);
    XCTAssertEqualWithAccuracy(copy.time1, 50, 1e-9);
    XCTAssertEqualWithAccuracy(copy.force1, 52, 1e-9);
    XCTAssertEqualWithAccuracy(copy.power2, 0.51, 1e-9);
    XCTAssertEqualWithAccuracy(copy.time2, 44, 1e-9);
    XCTAssertEqualWithAccuracy(copy.force2, 46, 1e-9);
    XCTAssertEqualWithAccuracy(copy.stageTempC, 140, 1e-9);
    XCTAssertEqualWithAccuracy(copy.loopHeightMil, 9, 1e-9);
    XCTAssertEqualWithAccuracy(copy.tailMil, 7, 1e-9);
    XCTAssertEqualWithAccuracy(copy.pullbackPct, 42, 1e-9);
    XCTAssertFalse(copy.rampEnabled);
    XCTAssertEqualWithAccuracy(copy.rampMS, 75, 1e-9);
    XCTAssertTrue(copy.highPower);
    XCTAssertEqualObjects(copy.stitchMode, @"1-2-1");
    XCTAssertTrue(copy.stitchEnabled);
    XCTAssertTrue(copy.builtIn);
    XCTAssertEqualObjects(copy.wireDescription, @"Au 30.0 µm");
    r.name = @"Mutated";
    XCTAssertEqualObjects(copy.name, @"Custom");

    BMRecipe *c = [[BMRecipe alloc] init];
    c.highPower = NO;
    c.power1 = 5.0; c.power2 = -1.0;
    c.time1 = 1.0; c.time2 = 999.0;
    c.force1 = 1.0; c.force2 = 999.0;
    c.stageTempC = 500.0;
    c.wireDiameterUM = 100.0;
    c.loopHeightMil = 99.0;
    c.tailMil = 0.0;
    c.pullbackPct = 200.0;
    c.rampMS = 5.0;
    [c clampToLimits];
    XCTAssertEqualWithAccuracy(c.power1, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.power2, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.time1, 10.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.time2, 400.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.force1, 15.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.force2, 150.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.stageTempC, 250.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.wireDiameterUM, 50.8, 1e-9);
    XCTAssertEqualWithAccuracy(c.loopHeightMil, 15.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.tailMil, 2.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.pullbackPct, 100.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.rampMS, 20.0, 1e-9);

    c.highPower = YES;
    c.power1 = 5.0;
    c.power2 = -3.0;
    c.stageTempC = 1.0;
    c.wireDiameterUM = 1.0;
    [c clampToLimits];
    XCTAssertEqualWithAccuracy(c.power1, 2.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.power2, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.stageTempC, 22.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.wireDiameterUM, 12.7, 1e-9);
}

- (void)testRecipeValidationWarnings {
    BMRecipe *r = [[BMRecipe alloc] init];
    XCTAssertEqual([r validationWarnings].count, 0);

    r.power1 = 1.5;
    NSArray<NSString *> *w = [r validationWarnings];
    XCTAssertEqual(w.count, 1);
    XCTAssertTrue([w containsObject:@"Ultrasonic power exceeds the selected range."]);
    r.highPower = YES;
    XCTAssertEqual([r validationWarnings].count, 0);
    r.power2 = 2.5;
    XCTAssertTrue([[r validationWarnings] containsObject:@"Ultrasonic power exceeds the selected range."]);

    BMRecipe *all = [[BMRecipe alloc] init];
    all.highPower = NO;
    all.power1 = 1.5;
    all.wireDiameterUM = 60.0;
    all.tailMil = 2.0;
    all.pullbackPct = 10.0;
    all.loopHeightMil = 14.0;
    all.rampEnabled = NO;
    all.stageTempC = 220.0;
    NSArray<NSString *> *warnings = [all validationWarnings];
    XCTAssertEqual(warnings.count, 7);
    XCTAssertTrue([warnings containsObject:@"Ultrasonic power exceeds the selected range."]);
    XCTAssertTrue([warnings containsObject:@"Wire diameter is outside 12.7–50.8 µm."]);
    XCTAssertTrue([warnings containsObject:@"Short tail may starve the next bond."]);
    XCTAssertTrue([warnings containsObject:@"Pull-back below 15% may not sever the wire."]);
    XCTAssertTrue([warnings containsObject:@"High loop may sag or sweep."]);
    XCTAssertTrue([warnings containsObject:@"Force ramp off increases damage risk on fragile dies."]);
    XCTAssertTrue([warnings containsObject:@"Stage temperature above 200 °C accelerates oxidation."]);

    all.pullbackPct = 90.0;
    all.wireDiameterUM = 5.0;
    warnings = [all validationWarnings];
    XCTAssertEqual(warnings.count, 7);
    XCTAssertTrue([warnings containsObject:@"Pull-back above 80% risks heel damage."]);
    XCTAssertFalse([warnings containsObject:@"Pull-back below 15% may not sever the wire."]);
}

- (void)testBondAndLogModelDefaults {
    BMBond *b = [[BMBond alloc] init];
    XCTAssertEqual(b.identifier.length, 36);
    XCTAssertNotNil(b.timestamp);
    XCTAssertEqualObjects(b.defect, @"—");
    XCTAssertFalse(b.pulled);
    XCTAssertEqual(b.breakMode, BMBreakModeNone);
    XCTAssertEqualObjects([b breakModeText], @"—");

    b.grade = BMBondGradeA; XCTAssertEqualObjects([b gradeText], @"A");
    b.grade = BMBondGradeB; XCTAssertEqualObjects([b gradeText], @"B");
    b.grade = BMBondGradeC; XCTAssertEqualObjects([b gradeText], @"C");
    b.grade = BMBondGradeD; XCTAssertEqualObjects([b gradeText], @"D");
    b.grade = BMBondGradeF; XCTAssertEqualObjects([b gradeText], @"F");

    b.breakMode = BMBreakModeWire; XCTAssertEqualObjects([b breakModeText], @"Wire break");
    b.breakMode = BMBreakModeHeel; XCTAssertEqualObjects([b breakModeText], @"Heel break");
    b.breakMode = BMBreakModeLift; XCTAssertEqualObjects([b breakModeText], @"Bond lift");
    b.breakMode = BMBreakModeCrater; XCTAssertEqualObjects([b breakModeText], @"Pad crater");

    BMNet *n = [[BMNet alloc] init];
    XCTAssertNotNil(n.bonds);
    XCTAssertEqual(n.bonds.count, 0);
    XCTAssertEqualWithAccuracy(n.resistanceMOhm, 0.0, 1e-9);

    BMLogEntry *e = [[BMLogEntry alloc] init];
    XCTAssertNotNil(e.timestamp);
    XCTAssertEqualObjects(e.netLabel, @"");
    XCTAssertEqualObjects(e.gradeText, @"");
    XCTAssertEqualObjects(e.message, @"");

    BMPad *p = [[BMPad alloc] init];
    XCTAssertFalse(p.bonded);
}

@end

#pragma mark - Bond physics

@interface BMBondPhysicsTests : XCTestCase
@end

@implementation BMBondPhysicsTests

- (void)testTargetsForSuperconductingAlSample {
    BMSample *sq = [BMSampleLibrary demoSample];
    BMRecipe *r = [BMRecipeLibrary defaultRecipe];
    CGFloat p = 0, t = 0, f = 0, temp = 0, sP = 0, sT = 0, sF = 0, sTemp = 0;
    [BMBondPhysics targetsForSample:sq recipe:r ordinal:0 power:&p time:&t force:&f temp:&temp sigmaP:&sP sigmaT:&sT sigmaF:&sF sigmaTemp:&sTemp];
    XCTAssertEqualWithAccuracy(p, 0.55, 1e-9);
    XCTAssertEqualWithAccuracy(t, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(f, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(temp, 120.0, 1e-9);
    XCTAssertEqualWithAccuracy(sP, 0.18, 1e-9);
    XCTAssertEqualWithAccuracy(sT, 18.0, 1e-9);
    XCTAssertEqualWithAccuracy(sF, 14.0, 1e-9);
    XCTAssertEqualWithAccuracy(sTemp, 35.0, 1e-9);

    [BMBondPhysics targetsForSample:sq recipe:r ordinal:1 power:&p time:&t force:&f temp:&temp sigmaP:&sP sigmaT:&sT sigmaF:&sF sigmaTemp:&sTemp];
    XCTAssertEqualWithAccuracy(p, 0.55 * 0.87, 1e-9);
    XCTAssertEqualWithAccuracy(t, 45.0 * 0.90, 1e-9);
    XCTAssertEqualWithAccuracy(f, 45.0 * 0.90, 1e-9);
    XCTAssertEqualWithAccuracy(temp, 120.0, 1e-9);

    // NULL output pointers are allowed.
    [BMBondPhysics targetsForSample:sq recipe:r ordinal:0 power:NULL time:NULL force:NULL temp:NULL sigmaP:NULL sigmaT:NULL sigmaF:NULL sigmaTemp:NULL];
}

- (void)testTargetsRespectPadMetalAndThermalLimits {
    BMRecipe *r = [BMRecipeLibrary defaultRecipe];
    CGFloat p = 0, t = 0, f = 0, temp = 0;
    BMSample *ga = [BMSampleLibrary sampleWithIdentifier:@"GA-04"];
    [BMBondPhysics targetsForSample:ga recipe:r ordinal:0 power:&p time:&t force:&f temp:&temp sigmaP:NULL sigmaT:NULL sigmaF:NULL sigmaTemp:NULL];
    XCTAssertEqualWithAccuracy(p, 0.55 * 0.86, 1e-9);
    XCTAssertEqualWithAccuracy(f, 45.0 * 0.82, 1e-9);
    XCTAssertEqualWithAccuracy(temp, 100.0, 1e-9, @"Au offset -10 clamped by the 100 °C sample limit");

    BMSample *mk = [BMSampleLibrary cryostatSample];
    [BMBondPhysics targetsForSample:mk recipe:r ordinal:0 power:&p time:&t force:&f temp:&temp sigmaP:NULL sigmaT:NULL sigmaF:NULL sigmaTemp:NULL];
    XCTAssertEqualWithAccuracy(p, 0.55 * 1.32, 1e-9);
    XCTAssertEqualWithAccuracy(f, 45.0 * 1.28, 1e-9);
    XCTAssertEqualWithAccuracy(temp, 138.0, 1e-9);

    BMRecipe *pwr = [BMRecipeLibrary recipeWithIdentifier:@"AL-50-PWR"];
    BMSample *sq = [BMSampleLibrary demoSample];
    CGFloat sP = 0, sF = 0;
    [BMBondPhysics targetsForSample:sq recipe:pwr ordinal:0 power:&p time:&t force:&f temp:&temp sigmaP:&sP sigmaT:NULL sigmaF:&sF sigmaTemp:NULL];
    CGFloat scale = pow(50.0 / 25.0, 1.6);
    XCTAssertEqualWithAccuracy(p, 0.55 * scale, 1e-9);
    XCTAssertEqualWithAccuracy(t, 45.0 * (0.88 + 0.12 * 2.0), 1e-9);
    XCTAssertEqualWithAccuracy(f, 45.0 * scale, 1e-9);
    XCTAssertEqualWithAccuracy(sP, 0.18 * scale, 1e-9);
    XCTAssertEqualWithAccuracy(sF, 14.0 * scale, 1e-9);
    XCTAssertEqualWithAccuracy(temp, 120.0, 1e-9);

    BMRecipe *fine = [BMRecipeLibrary recipeWithIdentifier:@"AL-12-FINE"];
    [BMBondPhysics targetsForSample:sq recipe:fine ordinal:0 power:&p time:&t force:&f temp:&temp sigmaP:&sP sigmaT:NULL sigmaF:&sF sigmaTemp:NULL];
    CGFloat fScale = pow(12.7 / 25.0, 1.6);
    XCTAssertEqualWithAccuracy(p, 0.55 * fScale, 1e-9);
    XCTAssertEqualWithAccuracy(t, 45.0 * (0.88 + 0.12 * (12.7 / 25.0)), 1e-9);
    XCTAssertEqualWithAccuracy(sP, fmax(0.08, 0.18 * fScale), 1e-9);
    XCTAssertEqualWithAccuracy(sP, 0.08, 1e-9);
    XCTAssertEqualWithAccuracy(sF, fmax(6.0, 14.0 * fScale), 1e-9);
    XCTAssertEqualWithAccuracy(sF, 6.0, 1e-9);
}

- (void)testQualityModel {
    BMSample *sq = [BMSampleLibrary demoSample];
    BMRecipe *r = [BMRecipeLibrary defaultRecipe];
    CGFloat q = [BMBondPhysics qualityForSample:sq recipe:r ordinal:0 power:0.55 time:45 force:45 temperature:120 toolWear:0 noise:0];
    // Cleanliness penalty for Al pads: 15 * (1 - 0.91) = 1.35.
    XCTAssertEqualWithAccuracy(q, 98.65, 1e-6);

    CGFloat qWear = [BMBondPhysics qualityForSample:sq recipe:r ordinal:0 power:0.55 time:45 force:45 temperature:120 toolWear:0.5 noise:0];
    XCTAssertEqualWithAccuracy(qWear, 98.65 - 6.0, 1e-6);

    CGFloat qNoise = [BMBondPhysics qualityForSample:sq recipe:r ordinal:0 power:0.55 time:45 force:45 temperature:120 toolWear:0 noise:2.0];
    XCTAssertEqualWithAccuracy(qNoise, 100.0, 1e-6, @"clamped at 100");

    BMRecipe *noRamp = [r copy];
    noRamp.rampEnabled = NO;
    CGFloat qNoRamp = [BMBondPhysics qualityForSample:sq recipe:noRamp ordinal:0 power:0.55 time:45 force:45 temperature:120 toolWear:0 noise:0];
    XCTAssertEqualWithAccuracy(qNoRamp, 100.0 * (0.32 + 0.22 + 0.26 + 0.10 + 0.10 * 0.55) - 1.35, 1e-6);
    // Non-fragile samples lose less when the ramp is off.
    BMSample *ph = [BMSampleLibrary sampleWithIdentifier:@"PH-05"];
    BMRecipe *phRecipe = [r copy];
    phRecipe.rampEnabled = NO;
    CGFloat qPh = [BMBondPhysics qualityForSample:ph recipe:phRecipe ordinal:0 power:0.55 time:45 force:45 temperature:120 toolWear:0 noise:0];
    XCTAssertEqualWithAccuracy(qPh, 100.0 * (0.32 + 0.22 + 0.26 + 0.10 + 0.10 * 0.90) - 1.35, 1e-6);

    // Second bond uses the reduced targets.
    CGFloat qSecond = [BMBondPhysics qualityForSample:sq recipe:r ordinal:1 power:0.48 time:40 force:40 temperature:120 toolWear:0 noise:0];
    XCTAssertGreaterThan(qSecond, 96.0);
    XCTAssertLessThan(qSecond, 98.65);

    // Off-target power collapses quality.
    CGFloat qBad = [BMBondPhysics qualityForSample:sq recipe:r ordinal:0 power:0.0 time:45 force:45 temperature:120 toolWear:0 noise:0];
    CGFloat qBadExpected = 100.0 * (0.32 * exp(-0.5 * pow(0.55 / 0.18, 2.0)) + 0.22 + 0.26 + 0.10 + 0.10) - 1.35;
    XCTAssertEqualWithAccuracy(qBad, qBadExpected, 1e-6);
    XCTAssertLessThan(qBad, 70.0);

    // Extreme values never escape 0…100.
    CGFloat qMin = [BMBondPhysics qualityForSample:sq recipe:r ordinal:0 power:0 time:400 force:15 temperature:250 toolWear:1.5 noise:-50];
    XCTAssertEqualWithAccuracy(qMin, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics qualityForSample:sq recipe:r ordinal:0 power:0.55 time:45 force:45 temperature:120 toolWear:0 noise:500], 100.0, 1e-9);

    // Pad metal cleanliness differs.
    BMSample *ga = [BMSampleLibrary sampleWithIdentifier:@"GA-04"];
    CGFloat gaTargetP = 0.55 * 0.86, gaTargetT = 45.0, gaTargetF = 45.0 * 0.82, gaTargetTemp = 100.0;
    CGFloat qGa = [BMBondPhysics qualityForSample:ga recipe:r ordinal:0 power:gaTargetP time:gaTargetT force:gaTargetF temperature:gaTargetTemp toolWear:0 noise:0];
    XCTAssertEqualWithAccuracy(qGa, 100.0 - 15.0 * (1.0 - 0.95), 1e-6);
}

- (void)testDamageModel {
    BMSample *sq = [BMSampleLibrary demoSample];
    BMRecipe *r = [BMRecipeLibrary defaultRecipe];
    CGFloat d0 = [BMBondPhysics damageForSample:sq recipe:r ordinal:0 power:0.55 time:45 force:45 temperature:120];
    XCTAssertEqualWithAccuracy(d0, 0.0, 1e-9);

    CGFloat dOverP = [BMBondPhysics damageForSample:sq recipe:r ordinal:0 power:0.55 * 1.5 time:45 force:45 temperature:120];
    XCTAssertEqualWithAccuracy(dOverP, 0.35 * 0.60 * 1.35, 1e-6);

    CGFloat dOverF = [BMBondPhysics damageForSample:sq recipe:r ordinal:0 power:0.55 time:45 force:90.0 temperature:120];
    XCTAssertEqualWithAccuracy(dOverF, 0.30 * 2.0 * 0.60 * 1.35, 1e-6);

    BMRecipe *noRamp = [r copy];
    noRamp.rampEnabled = NO;
    CGFloat dNoRamp = [BMBondPhysics damageForSample:sq recipe:noRamp ordinal:0 power:0.55 * 1.5 time:45 force:45 temperature:120];
    XCTAssertEqualWithAccuracy(dNoRamp, 0.35 * 1.35, 1e-6);

    // Non-fragile sample: no 1.35 multiplier.
    BMSample *ph = [BMSampleLibrary sampleWithIdentifier:@"PH-05"];
    CGFloat dPh = [BMBondPhysics damageForSample:ph recipe:r ordinal:0 power:0.55 * 1.5 time:45 force:45 temperature:120];
    XCTAssertEqualWithAccuracy(dPh, 0.35 * 0.60, 1e-6);

    // Exceeding the sample thermal limit adds a large cratering penalty.
    BMSample *ga = [BMSampleLibrary sampleWithIdentifier:@"GA-04"];
    CGFloat dGa = [BMBondPhysics damageForSample:ga recipe:r ordinal:0 power:0.55 * 0.86 time:45 force:45 * 0.82 temperature:100.0];
    XCTAssertEqualWithAccuracy(dGa, 0.0, 1e-9);
    CGFloat dHot = [BMBondPhysics damageForSample:ga recipe:r ordinal:0 power:0.55 * 0.86 time:45 force:45 * 0.82 temperature:112.0];
    // overTemp = 12/45; plus 0.45 + 0.04 * 12 = 0.93
    XCTAssertEqualWithAccuracy(dHot, (0.20 * (12.0 / 45.0)) * 0.60 * 1.35 + 0.93, 1e-6);
    XCTAssertGreaterThan(dHot, 0.8);

    // Clamped to 1.5.
    CGFloat dMax = [BMBondPhysics damageForSample:ga recipe:noRamp ordinal:0 power:5.0 time:400 force:150 temperature:250];
    XCTAssertEqualWithAccuracy(dMax, 1.5, 1e-9);
}

- (void)testStrengthResistanceAndGrades {
    XCTAssertEqualWithAccuracy([BMBondPhysics strengthForQuality:100 diameter:25 force:45 targetForce:45 damage:0], 14.0, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics strengthForQuality:100 diameter:25 force:22.5 targetForce:45 damage:0], 14.0 * 0.95, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics strengthForQuality:100 diameter:25 force:0 targetForce:45 damage:0], 14.0 * 0.90, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics strengthForQuality:100 diameter:25 force:45 targetForce:45 damage:0.5], 14.0 * 0.875, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics strengthForQuality:100 diameter:50 force:45 targetForce:45 damage:0], 14.0 * pow(2.0, 1.6), 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics strengthForQuality:0 diameter:25 force:45 targetForce:45 damage:0], 3.0, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics strengthForQuality:50 diameter:25 force:45 targetForce:45 damage:0], 3.0 + 11.0 * pow(0.5, 1.4), 1e-9);

    XCTAssertEqualWithAccuracy([BMBondPhysics resistanceForQuality:100 diameter:25 padMetal:@"Al"], 8.0, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics resistanceForQuality:100 diameter:25 padMetal:@"Au"], 8.0 * 0.82, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics resistanceForQuality:100 diameter:25 padMetal:@"NbTiN"], 8.0 * 1.18, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics resistanceForQuality:100 diameter:25 padMetal:@"Nb"], 8.0 * 1.18, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics resistanceForQuality:100 diameter:25 padMetal:@"GaAs"], 8.0 * 1.10, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics resistanceForQuality:100 diameter:50 padMetal:@"Al"], 8.0 * pow(0.5, 1.3), 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics resistanceForQuality:90 diameter:25 padMetal:@"Al"], 8.9, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics resistanceForQuality:0 diameter:25 padMetal:@"Al"], 98.0, 1e-9);

    XCTAssertEqual([BMBondPhysics gradeForQuality:100], BMBondGradeA);
    XCTAssertEqual([BMBondPhysics gradeForQuality:90.0], BMBondGradeA);
    XCTAssertEqual([BMBondPhysics gradeForQuality:89.99], BMBondGradeB);
    XCTAssertEqual([BMBondPhysics gradeForQuality:78.0], BMBondGradeB);
    XCTAssertEqual([BMBondPhysics gradeForQuality:77.99], BMBondGradeC);
    XCTAssertEqual([BMBondPhysics gradeForQuality:65.0], BMBondGradeC);
    XCTAssertEqual([BMBondPhysics gradeForQuality:64.99], BMBondGradeD);
    XCTAssertEqual([BMBondPhysics gradeForQuality:50.0], BMBondGradeD);
    XCTAssertEqual([BMBondPhysics gradeForQuality:49.99], BMBondGradeF);
    XCTAssertEqual([BMBondPhysics gradeForQuality:0.0], BMBondGradeF);

    XCTAssertEqualObjects([BMBondPhysics gradeTextForGrade:BMBondGradeA], @"A");
    XCTAssertEqualObjects([BMBondPhysics gradeTextForGrade:BMBondGradeB], @"B");
    XCTAssertEqualObjects([BMBondPhysics gradeTextForGrade:BMBondGradeC], @"C");
    XCTAssertEqualObjects([BMBondPhysics gradeTextForGrade:BMBondGradeD], @"D");
    XCTAssertEqualObjects([BMBondPhysics gradeTextForGrade:BMBondGradeF], @"F");
}

- (void)testDefectPredictionAndWireResistance {
    BMSample *sq = [BMSampleLibrary demoSample];
    BMSample *ph = [BMSampleLibrary sampleWithIdentifier:@"PH-05"];
    XCTAssertEqualObjects([BMBondPhysics defectForQuality:95 damage:0.1 sample:sq], @"—");
    XCTAssertEqualObjects([BMBondPhysics defectForQuality:95 damage:0.81 sample:sq], @"Cratering / pad damage");
    XCTAssertEqualObjects([BMBondPhysics defectForQuality:44.9 damage:0.2 sample:sq], @"Non-stick / lift");
    XCTAssertEqualObjects([BMBondPhysics defectForQuality:45.0 damage:0.2 sample:sq], @"Weak bond");
    XCTAssertEqualObjects([BMBondPhysics defectForQuality:59.9 damage:0.2 sample:sq], @"Weak bond");
    XCTAssertEqualObjects([BMBondPhysics defectForQuality:60.0 damage:0.2 sample:sq], @"Marginal heel");
    XCTAssertEqualObjects([BMBondPhysics defectForQuality:70.0 damage:0.2 sample:sq], @"Marginal heel");
    XCTAssertEqualObjects([BMBondPhysics defectForQuality:70.0 damage:0.2 sample:ph], @"—");
    XCTAssertEqualObjects([BMBondPhysics defectForQuality:78.0 damage:0.2 sample:sq], @"—");
    // Damage takes priority over quality.
    XCTAssertEqualObjects([BMBondPhysics defectForQuality:30.0 damage:0.9 sample:sq], @"Cratering / pad damage");

    XCTAssertEqualWithAccuracy([BMBondPhysics predictedQualityForRecipe:nil sample:sq], 0.0, 1e-9);
    BMRecipe *r = [BMRecipeLibrary defaultRecipe];
    XCTAssertEqualWithAccuracy([BMBondPhysics predictedQualityForRecipe:r sample:nil], 0.0, 1e-9);
    CGFloat q1 = [BMBondPhysics qualityForSample:sq recipe:r ordinal:0 power:r.power1 time:r.time1 force:r.force1 temperature:r.stageTempC toolWear:0.09 noise:0.0];
    CGFloat q2 = [BMBondPhysics qualityForSample:sq recipe:r ordinal:1 power:r.power2 time:r.time2 force:r.force2 temperature:r.stageTempC toolWear:0.09 noise:0.0];
    XCTAssertEqualWithAccuracy([BMBondPhysics predictedQualityForRecipe:r sample:sq], 0.5 * (q1 + q2), 1e-9);
    XCTAssertGreaterThan([BMBondPhysics predictedQualityForRecipe:r sample:sq], 95.0);

    BMSample *ga = [BMSampleLibrary sampleWithIdentifier:@"GA-04"];
    BMRecipe *gaasRecipe = [BMRecipeLibrary recipeWithIdentifier:@"AL-25-GAAS"];
    XCTAssertGreaterThan([BMBondPhysics predictedQualityForRecipe:gaasRecipe sample:ga], 88.0);
    // A wildly off recipe predicts poorly.
    BMRecipe *bad = [r copy];
    bad.power1 = 1.0; bad.power2 = 1.0; bad.time1 = 400; bad.time2 = 400; bad.force1 = 150; bad.force2 = 150;
    XCTAssertLessThan([BMBondPhysics predictedQualityForRecipe:bad sample:sq], 70.0);

    CGFloat radius = 12.5e-6;
    CGFloat area = M_PI * radius * radius;
    CGFloat expected = (2.65e-8 * 1.1e-3 / area) * 1000.0;
    XCTAssertEqualWithAccuracy([BMBondPhysics wireResistanceMOhmForDiameter:25.0 lengthMM:1.1], expected, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics wireResistanceMOhmForDiameter:25.0 lengthMM:1.1], 59.39, 0.05);
    // Resistance scales inversely with area.
    XCTAssertEqualWithAccuracy([BMBondPhysics wireResistanceMOhmForDiameter:50.0 lengthMM:1.1], expected / 4.0, 1e-9);
    XCTAssertEqualWithAccuracy([BMBondPhysics wireResistanceMOhmForDiameter:25.0 lengthMM:2.2], expected * 2.0, 1e-9);
}

@end
