#import <XCTest/XCTest.h>
#import <math.h>
#import "BMTestSupport.h"
#import "BMBondPhysics.h"

static NSArray<BMLogEntry *> *BMLogsWithPrefix(NSArray<BMLogEntry *> *log, NSString *prefix) {
    NSMutableArray<BMLogEntry *> *out = [NSMutableArray array];
    for (BMLogEntry *e in log) if ([e.message hasPrefix:prefix]) [out addObject:e];
    return out;
}

static BMLogEntry *BMLogContaining(NSArray<BMLogEntry *> *log, NSString *needle) {
    for (BMLogEntry *e in log) if ([e.message containsString:needle]) return e;
    return nil;
}

static BMSession *BMFreshSession(void) {
    return [BMSampleLibrary newSessionWithSample:[BMSampleLibrary demoSample] recipe:[BMRecipeLibrary defaultRecipe]];
}

/// Advances until the engine reaches Ready (or a guard trips).
static void BMAdvanceToReady(BMSimulationEngine *engine) {
    NSInteger guard = 0;
    while (engine.state != BMMachineStateReady && guard++ < 2000) [engine advanceBy:0.05];
}

@interface BMSimulationEngine (BMTestStatus)
- (void)updateStatus;
@end

@interface BMSimulationEngineTests : XCTestCase
@end

@implementation BMSimulationEngineTests

#pragma mark - Construction and session adoption

- (void)testInitialStateWithoutSession {
    BMSimulationEngine *e = [[BMSimulationEngine alloc] init];
    XCTAssertNil(e.session);
    XCTAssertFalse(e.sampleLoaded);
    XCTAssertEqual(e.state, BMMachineStateOff);
    XCTAssertFalse(e.powerOn);
    XCTAssertFalse(e.vacuumOn);
    XCTAssertFalse(e.heaterOn);
    XCTAssertFalse(e.lampOn);
    XCTAssertFalse(e.pllLocked);
    XCTAssertFalse(e.estop);
    XCTAssertEqualWithAccuracy(e.vacuumInHg, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.stageTempActual, 22.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.lampIntensity, 0.8, 1e-9);
    XCTAssertEqualWithAccuracy(e.spoolRemainingPct, 82.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolLifePct, 1.0, 1e-9);
    XCTAssertEqual(e.toolBondCount, 0);
    XCTAssertEqual(e.toolLifeBonds, 50000);
    XCTAssertTrue(e.assistedStaging);
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertEqualObjects(e.statusMessage, @"POWER OFF");
    XCTAssertEqualObjects(e.hintMessage, @"Turn the power key to start");
    XCTAssertNil(e.lastBond);
    XCTAssertFalse(e.bonding);
    XCTAssertEqualWithAccuracy(e.toolZ, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.bondProgress, 0.0, 1e-9);
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertFalse(e.cryostatRunning);
    XCTAssertFalse(e.cryostatAtBase);
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 300.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.cryostatProgress, 0.0, 1e-9);
    XCTAssertEqual(e.cryostatRTemperatures.count, 0);
    XCTAssertEqual(e.cryostatRValues.count, 0);
    XCTAssertEqual(e.experimentX.count, 0);
    XCTAssertEqual(e.experimentY.count, 0);
    XCTAssertEqual(e.experimentY2.count, 0);
    XCTAssertEqualObjects(e.experimentTitle, @"");
    XCTAssertEqualObjects(e.experimentStatus, @"");
    XCTAssertEqualObjects(e.experimentResultText, @"");
    XCTAssertFalse(e.experimentComplete);
    XCTAssertEqualWithAccuracy(e.experimentResult, 0.0, 1e-9);
    XCTAssertEqualObjects([e stateText], @"OFF");
    XCTAssertNil([e currentNet]);
    XCTAssertNil([e currentTargetPad]);
    XCTAssertFalse([e allNetsClosed]);
    XCTAssertFalse([e isFreeformSample]);
    XCTAssertEqualWithAccuracy([e predictedQuality], 0.0, 1e-9);
    XCTAssertEqualObjects([e currentPattern], (@[@1, @2]));
    XCTAssertEqual([e currentParameterSet], 1);
    XCTAssertFalse([e isCurrentBondFinal], @"Without a session the default 1-2 pattern starts on its first bond");
    XCTAssertEqualObjects([e interlockReason], @"Power is off");
    XCTAssertFalse([e canBond]);
    XCTAssertEqualObjects([e nextFreeformLabel], @"P1");

    // initWithSession:nil is equivalent.
    BMSimulationEngine *e2 = [[BMSimulationEngine alloc] initWithSession:nil];
    XCTAssertNil(e2.session);
    XCTAssertEqual(e2.state, BMMachineStateOff);

    // Advancing without a session is a safe no-op.
    [e advanceBy:1.0];
    XCTAssertEqual(e.state, BMMachineStateOff);
    [e start];
    [e stop];
    XCTAssertEqual(e.state, BMMachineStateOff);
}

- (void)testFreshNonDemoSessionAdoption {
    BMSession *session = BMFreshSession();
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:session];
    XCTAssertEqual(e.session, session);
    XCTAssertFalse(e.powerOn);
    XCTAssertFalse(e.sampleLoaded);
    XCTAssertFalse(e.vacuumOn);
    XCTAssertFalse(e.heaterOn);
    XCTAssertFalse(e.lampOn);
    XCTAssertFalse(e.pllLocked);
    XCTAssertEqual(e.state, BMMachineStateOff);
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqualWithAccuracy(e.stageTempSet, 120.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.stageTempActual, 22.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.wireTailMil, 6.0, 1e-9);
    XCTAssertEqualObjects(e.statusMessage, @"POWER OFF");
    XCTAssertGreaterThan([e predictedQuality], 90.0);
    XCTAssertNil([e currentNet], @"No sample is loaded yet");
    XCTAssertFalse([e allNetsClosed]);
    XCTAssertEqualObjects([e interlockReason], @"Power is off");
}

- (void)testDemoSessionAdoption {
    BMSession *demo = [BMSampleLibrary demoSession];
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:demo];
    XCTAssertTrue(e.powerOn);
    XCTAssertTrue(e.vacuumOn);
    XCTAssertEqualWithAccuracy(e.vacuumInHg, 26.4, 1e-9);
    XCTAssertTrue(e.heaterOn);
    XCTAssertTrue(e.lampOn);
    XCTAssertTrue(e.pllLocked);
    XCTAssertTrue(e.sampleLoaded);
    XCTAssertEqualWithAccuracy(e.stageTempSet, 120.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.stageTempActual, 120.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.spoolRemainingPct, 82.0, 1e-9);
    XCTAssertEqual(e.toolBondCount, 4550);
    XCTAssertEqualWithAccuracy(e.toolLifePct, 1.0 - 4550.0 / 50000.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.wireTailMil, 6.0, 1e-9);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual(e.selectedNetIndex, 9, @"First open net after 9 closed nets");
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqualObjects([e currentNet].label, @"BUS.A");
    XCTAssertEqual([e currentTargetPad], [e currentNet].chipPad);
    XCTAssertEqualWithAccuracy(e.toolTargetMM.x, [e currentNet].chipPad.stagePoint.x, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolTargetMM.y, [e currentNet].chipPad.stagePoint.y, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolPointMM.x, e.toolTargetMM.x, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolPointMM.y, e.toolTargetMM.y, 1e-9);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · BUS.A");
    XCTAssertEqualObjects(e.hintMessage, @"Hold the bond lever (Space) over BUS.A");
    XCTAssertFalse([e allNetsClosed]);
    XCTAssertEqualObjects([e interlockReason], @"");
    XCTAssertTrue([e canBond]);

    // Every closed net is reported as already closed when selected.
    [e selectNetAtIndex:0];
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqualObjects([e interlockReason], @"Net already closed");
    XCTAssertFalse([e canBond]);
}

- (void)testAllNetsClosedSessionAdoptionAndLoadSession {
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary inspectionSession]];
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertTrue([e allNetsClosed]);
    XCTAssertEqualObjects(e.statusMessage, @"ALL NETS CLOSED");
    XCTAssertEqualObjects(e.hintMessage, @"Open Cryostat to cool down and measure");
    XCTAssertEqualObjects([e interlockReason], @"Net already closed");
    XCTAssertEqual([e currentTargetPad], [e currentNet].chipPad);

    // loadSession adopts a fresh session and clears outputs.
    [e loadSession:BMFreshSession()];
    XCTAssertFalse(e.powerOn);
    XCTAssertFalse(e.sampleLoaded);
    XCTAssertEqual(e.state, BMMachineStateOff);
    XCTAssertEqual(e.toolBondCount, 0);
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertFalse(e.estop);

    // loadSession:nil returns to the power-off state.
    [e loadSession:nil];
    XCTAssertNil(e.session);
    XCTAssertEqual(e.state, BMMachineStateOff);
    XCTAssertEqualObjects(e.statusMessage, @"POWER OFF");
    XCTAssertEqualObjects(e.hintMessage, @"Turn the power key to start");
}

#pragma mark - Power, vacuum, heater, lamp

- (void)testPowerBootTimingAndPowerOff {
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:BMFreshSession()];
    BMTestEngineObserver *obs = [[BMTestEngineObserver alloc] init];
    e.delegate = obs;

    [e powerKey];
    XCTAssertTrue(e.powerOn);
    XCTAssertEqual(e.state, BMMachineStateBoot);
    XCTAssertFalse(e.pllLocked);
    XCTAssertEqualWithAccuracy(e.bootProgress, 0.0, 1e-9);
    XCTAssertEqualObjects(e.statusMessage, @"SELF-TEST");
    XCTAssertEqualObjects(e.hintMessage, @"PLL lock and heater check");
    XCTAssertEqualObjects([e stateText], @"SELF-TEST");
    XCTAssertEqual(obs.updateCount, 1);
    XCTAssertEqual(obs.logCount, 1);
    XCTAssertEqualObjects(e.session.log.lastObject.message, @"Power on · self-test");
    XCTAssertEqual(e.session.log.lastObject.kind, BMLogKindInfo);

    // 0.6 s: half-way through the 1.2 s self-test.
    BMTestAdvance(e, 0.6);
    XCTAssertEqual(e.state, BMMachineStateBoot);
    XCTAssertFalse(e.pllLocked);
    XCTAssertEqualWithAccuracy(e.bootProgress, 0.5, 0.06);
    XCTAssertNil(BMLogContaining(e.session.log, @"Self-test passed"));

    // A second power key press during boot is ignored while booting? No: powerOn && !bonding → powers off.
    // Finish the boot instead.
    BMTestAdvance(e, 0.65);
    XCTAssertEqual(e.state, BMMachineStateIdle);
    XCTAssertTrue(e.pllLocked);
    XCTAssertEqualWithAccuracy(e.bootProgress, 1.0, 1e-9);
    XCTAssertEqualObjects([e stateText], @"IDLE");
    XCTAssertEqualObjects(e.statusMessage, @"IDLE");
    XCTAssertEqualObjects(e.hintMessage, @"Load a sample from the left rail");
    NSArray<BMLogEntry *> *passed = BMLogsWithPrefix(e.session.log, @"Self-test passed");
    XCTAssertEqual(passed.count, 1);
    XCTAssertEqualObjects(passed.firstObject.message, @"Self-test passed · PLL locked · 62.5 kHz");
    // Advancing further never repeats the self-test log.
    BMTestAdvance(e, 2.0);
    XCTAssertEqual(BMLogsWithPrefix(e.session.log, @"Self-test passed").count, 1);

    // Power off clears outputs.
    [e toggleVacuum];
    XCTAssertTrue(e.vacuumOn);
    XCTAssertEqual(e.state, BMMachineStateStandby);
    [e toggleHeater];
    XCTAssertTrue(e.heaterOn);
    [e toggleLamp];
    XCTAssertTrue(e.lampOn);
    [e powerKey];
    XCTAssertFalse(e.powerOn);
    XCTAssertFalse(e.vacuumOn);
    XCTAssertFalse(e.heaterOn);
    XCTAssertFalse(e.lampOn);
    XCTAssertFalse(e.pllLocked);
    XCTAssertEqual(e.state, BMMachineStateOff);
    XCTAssertEqualObjects(e.statusMessage, @"POWER OFF");
    XCTAssertEqualObjects(e.hintMessage, @"Turn the power key to start");
    XCTAssertEqualObjects(e.session.log.lastObject.message, @"Power off");

    // Toggles are gated while powered off.
    NSInteger logsBefore = (NSInteger)e.session.log.count;
    [e toggleVacuum];
    [e toggleHeater];
    [e toggleLamp];
    [e runUltrasonicTest];
    XCTAssertFalse(e.vacuumOn);
    XCTAssertFalse(e.heaterOn);
    XCTAssertFalse(e.lampOn);
    XCTAssertEqual(e.state, BMMachineStateOff);
    XCTAssertEqual(e.session.log.count, logsBefore);
}

- (void)testVacuumHeaterAndLampBehaviour {
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:BMFreshSession()];
    // Gated before power on.
    [e toggleVacuum];
    [e toggleHeater];
    [e toggleLamp];
    XCTAssertFalse(e.vacuumOn);
    XCTAssertFalse(e.heaterOn);
    XCTAssertFalse(e.lampOn);

    [e powerKey];
    BMTestAdvance(e, 1.3);
    XCTAssertEqual(e.state, BMMachineStateIdle);

    // Vacuum on with no sample → standby.
    [e toggleVacuum];
    XCTAssertTrue(e.vacuumOn);
    XCTAssertEqual(e.state, BMMachineStateStandby);
    XCTAssertEqualObjects(e.statusMessage, @"STANDBY");
    XCTAssertEqualObjects(e.hintMessage, @"Load a sample from the left rail");
    XCTAssertEqualObjects(e.session.log.lastObject.message, @"Vacuum pump on");

    // Vacuum pressure approaches 26.4 inHg.
    BMTestAdvance(e, 3.0);
    XCTAssertGreaterThan(e.vacuumInHg, 24.0);
    XCTAssertLessThan(e.vacuumInHg, 26.4);
    BMTestAdvance(e, 8.0);
    XCTAssertEqualWithAccuracy(e.vacuumInHg, 26.4, 0.05);

    // Vacuum off → idle.
    [e toggleVacuum];
    XCTAssertFalse(e.vacuumOn);
    XCTAssertEqual(e.state, BMMachineStateIdle);
    XCTAssertEqualObjects(e.statusMessage, @"IDLE");
    XCTAssertEqualObjects(e.hintMessage, @"Load a sample from the left rail");
    XCTAssertEqualObjects(e.session.log.lastObject.message, @"Vacuum released");
    BMTestAdvance(e, 5.0);
    XCTAssertLessThan(e.vacuumInHg, 0.5);

    // Heater and lamp toggles work without a sample.
    [e toggleHeater];
    XCTAssertTrue(e.heaterOn);
    XCTAssertEqualObjects(e.session.log.lastObject.message, @"Stage heater on");
    [e toggleHeater];
    XCTAssertFalse(e.heaterOn);
    XCTAssertEqualObjects(e.session.log.lastObject.message, @"Stage heater off");

    [e toggleLamp];
    XCTAssertTrue(e.lampOn);
    XCTAssertEqualWithAccuracy(e.lampIntensity, 0.85, 1e-9);
    [e toggleLamp];
    XCTAssertFalse(e.lampOn);
    XCTAssertEqualWithAccuracy(e.lampIntensity, 0.18, 1e-9);
}

- (void)testStatusMessagesWhileSampleLoaded {
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:BMFreshSession()];
    [e powerKey];
    BMTestAdvance(e, 1.3);
    [e toggleVacuum];
    BMTestAdvance(e, 5.0);
    XCTAssertTrue([e loadSample:[BMSampleLibrary demoSample]]);
    XCTAssertTrue(e.heaterOn);
    XCTAssertEqual(e.state, BMMachineStateHeating);
    XCTAssertEqualObjects(e.statusMessage, @"HEATING");
    XCTAssertEqualObjects(e.hintMessage, @"Stage 22 °C → 120 °C");

    // Heater off while vacuum holds → STAGE OFF.
    [e toggleHeater];
    XCTAssertFalse(e.heaterOn);
    XCTAssertEqual(e.state, BMMachineStateIdle);
    XCTAssertEqualObjects(e.statusMessage, @"STAGE OFF");
    XCTAssertEqualObjects(e.hintMessage, @"Switch the stage heater on");
    XCTAssertEqualObjects([e interlockReason], @"Stage heater is off");

    // Heater back on → heating again.
    [e toggleHeater];
    XCTAssertTrue(e.heaterOn);
    XCTAssertEqual(e.state, BMMachineStateHeating);
    XCTAssertEqualObjects(e.statusMessage, @"HEATING");

    // Vacuum released while loaded → VACUUM LOW.
    [e toggleVacuum];
    XCTAssertFalse(e.vacuumOn);
    XCTAssertEqual(e.state, BMMachineStateIdle);
    XCTAssertEqualObjects(e.statusMessage, @"VACUUM LOW");
    XCTAssertEqualObjects(e.hintMessage, @"Vacuum must reach 20 inHg to hold the sample");

    // Vacuum back on with heater on → heating resumes.
    [e toggleVacuum];
    XCTAssertTrue(e.vacuumOn);
    XCTAssertEqual(e.state, BMMachineStateHeating);

    // Let it stabilize (Ready is reached once the stage is within 5 °C of the setpoint).
    BMAdvanceToReady(e);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertGreaterThanOrEqual(e.stageTempActual, 115.0);
    XCTAssertLessThanOrEqual(e.stageTempActual, 120.0);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · Q1.DRV");
    XCTAssertEqualObjects(e.hintMessage, @"Hold the bond lever (Space) over Q1.DRV");
    XCTAssertEqual(BMLogsWithPrefix(e.session.log, @"Stage stable at").count, 1);
    XCTAssertNotNil(BMLogContaining(e.session.log, @"Stage stable at 115 °C"));

    // Vacuum low again after the stage is ready → back to heating state when vacuum returns.
    e.vacuumInHg = 15.0;
    XCTAssertEqualObjects([e interlockReason], @"Vacuum below 20 inHg");
}

#pragma mark - Loading and unloading

- (void)testLoadSampleInterlocksAndFields {
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:BMFreshSession()];
    BMSample *demo = [BMSampleLibrary demoSample];

    // Power off.
    XCTAssertFalse([e loadSample:demo]);
    XCTAssertFalse(e.sampleLoaded);

    // Booting: loading is refused while the self-test runs.
    [e powerKey];
    XCTAssertEqual(e.state, BMMachineStateBoot);
    XCTAssertFalse([e loadSample:demo]);

    // E-stop blocks loading.
    [e emergencyStop];
    [e resetEmergencyStop];
    [e powerKey];
    BMTestAdvance(e, 1.3);
    XCTAssertEqual(e.state, BMMachineStateIdle);
    e.estop = YES;
    XCTAssertFalse([e loadSample:demo]);
    e.estop = NO;

    // nil sample is refused.
    XCTAssertFalse([e loadSample:(BMSample *)nil]);

    // Successful load: vacuum and heater switch on automatically, even when
    // the vacuum pump was off beforehand.
    XCTAssertFalse(e.vacuumOn);
    XCTAssertFalse(e.heaterOn);
    XCTAssertEqualObjects([e interlockReason], @"No sample loaded");
    XCTAssertTrue([e loadSample:demo]);
    XCTAssertTrue(e.sampleLoaded);
    XCTAssertTrue(e.vacuumOn);
    XCTAssertTrue(e.heaterOn);
    XCTAssertEqualWithAccuracy(e.stageTempSet, 120.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.stageTempActual, 22.0, 1e-9);
    XCTAssertEqual(e.state, BMMachineStateHeating);
    XCTAssertEqualWithAccuracy(e.vacuumInHg, 0.0, 1e-9);
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqualWithAccuracy(e.toolZ, 1.0, 1e-9);
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertEqualWithAccuracy(e.wireTailMil, 6.0, 1e-9);
    XCTAssertFalse(e.session.demo);
    XCTAssertEqualObjects(e.session.sample.identifier, @"SQ-01");
    XCTAssertEqualObjects(e.session.recipe.identifier, @"AL-25-SC");
    XCTAssertEqual(e.session.bonds.count, 0);
    BMNet *n0 = e.session.sample.nets.firstObject;
    XCTAssertEqualWithAccuracy(e.toolTargetMM.x, n0.chipPad.stagePoint.x, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolTargetMM.y, n0.chipPad.stagePoint.y, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolPointMM.x, n0.chipPad.stagePoint.x, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolPointMM.y, n0.chipPad.stagePoint.y, 1e-9);

    NSArray<BMLogEntry *> *loadedLogs = BMLogsWithPrefix(e.session.log, @"Sample loaded · ");
    XCTAssertEqual(loadedLogs.count, 1);
    XCTAssertEqualObjects(loadedLogs.firstObject.message, @"Sample loaded · SQ-01 · SC-2026-014");
    XCTAssertEqualObjects(BMLogsWithPrefix(e.session.log, @"Recipe AL-25-SC applied").firstObject.message,
                          @"Recipe AL-25-SC applied · Al 25 µm · Superconducting");

    // Loading is refused while bonding.
    BMAdvanceToReady(e);
    XCTAssertTrue([e beginBond]);
    XCTAssertTrue(e.bonding);
    XCTAssertFalse([e loadSample:[BMSampleLibrary cryostatSample]]);
    XCTAssertEqualObjects(e.session.sample.identifier, @"SQ-01");
    [e abortBond];

    // Loading GA-04 picks the GaAs recipe.
    XCTAssertTrue([e loadSample:[BMSampleLibrary sampleWithIdentifier:@"GA-04"]]);
    XCTAssertEqualObjects(e.session.recipe.identifier, @"AL-25-GAAS");
    XCTAssertEqualWithAccuracy(e.stageTempSet, 80.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.wireTailMil, 6.0, 1e-9);
    XCTAssertEqual(e.state, BMMachineStateHeating);
    BMAdvanceToReady(e);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertGreaterThan(e.stageTempActual, 75.0);
    XCTAssertLessThanOrEqual(e.stageTempActual, 80.0);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · RF.IN");
}

- (void)testUnloadSample {
    BMSimulationEngine *e = BMTestEngineReady(@"SQ-01");
    XCTAssertTrue(e.sampleLoaded);
    XCTAssertTrue(e.vacuumOn);

    // Unloading is ignored while a bond is in progress.
    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 0.05);
    [e unloadSample];
    XCTAssertTrue(e.sampleLoaded);
    XCTAssertTrue(e.bonding);
    XCTAssertTrue(e.vacuumOn);
    [e abortBond];

    [e unloadSample];
    XCTAssertFalse(e.sampleLoaded);
    XCTAssertFalse(e.vacuumOn);
    XCTAssertFalse(e.heaterOn);
    XCTAssertEqual(e.state, BMMachineStateIdle);
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertNil([e currentNet]);
    XCTAssertEqualWithAccuracy(e.toolZ, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolPointMM.x, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolPointMM.y, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolTargetMM.x, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolTargetMM.y, 0.0, 1e-9);
    XCTAssertEqualObjects(e.session.log.lastObject.message, @"Sample unloaded · vacuum released");
    XCTAssertEqualObjects(e.statusMessage, @"IDLE");
    XCTAssertEqualObjects(e.hintMessage, @"Load a sample from the left rail");
    XCTAssertEqualObjects([e interlockReason], @"No sample loaded");
    XCTAssertFalse([e beginBond]);
    XCTAssertEqualObjects(e.session.log.lastObject.message, @"Interlock · No sample loaded");
    XCTAssertEqual(e.session.log.lastObject.kind, BMLogKindFault);
}

#pragma mark - Thermal limit

- (void)testThermalLimitFaultOnGaAs {
    BMSimulationEngine *e = BMTestEngineReady(@"GA-04");
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqualObjects(e.session.recipe.identifier, @"AL-25-GAAS");
    XCTAssertGreaterThan(e.stageTempActual, 75.0);
    XCTAssertLessThanOrEqual(e.stageTempActual, 80.0);

    // AL-50-PWR drives the stage to 150 °C, above the 100 °C GaAs limit.
    [e applyRecipe:[BMRecipeLibrary recipeWithIdentifier:@"AL-50-PWR"]];
    XCTAssertEqual(e.state, BMMachineStateHeating);
    XCTAssertEqualWithAccuracy(e.stageTempSet, 150.0, 1e-9);

    NSInteger guard = 0;
    while (e.state == BMMachineStateHeating && guard++ < 400) [e advanceBy:0.05];
    XCTAssertEqual(e.state, BMMachineStateFault);
    XCTAssertTrue((e.faults & BMFaultCodeTemperature) != 0);
    XCTAssertGreaterThan(e.stageTempActual, 105.0);
    XCTAssertEqualObjects(e.statusMessage, @"FAULT");
    XCTAssertEqualObjects(e.hintMessage, @"Stage temperature above sample limit");
    XCTAssertEqualObjects([e interlockReason], @"Stage temperature above sample limit");
    NSArray<BMLogEntry *> *faultLogs = BMLogsWithPrefix(e.session.log, @"Stage over temperature");
    XCTAssertEqual(faultLogs.count, 1);
    XCTAssertEqualObjects(faultLogs.firstObject.message, @"Stage over temperature · sample thermal limit exceeded");
    XCTAssertEqual(faultLogs.firstObject.kind, BMLogKindFault);
    XCTAssertFalse(e.bonding);
    XCTAssertFalse(e.ultrasonicOn);

    // The fault does not repeat every tick.
    BMTestAdvance(e, 1.0);
    XCTAssertEqual(BMLogsWithPrefix(e.session.log, @"Stage over temperature").count, 1);
    XCTAssertEqual(e.state, BMMachineStateFault);

    // Clearing the fault while the stage is still too hot resumes heating and trips again on the next tick.
    [e clearFault];
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertEqual(e.state, BMMachineStateHeating, @"Setpoint is still far above the stage temperature");
    [e advanceBy:0.05];
    XCTAssertEqual(e.state, BMMachineStateFault);
    XCTAssertTrue((e.faults & BMFaultCodeTemperature) != 0);
    XCTAssertEqual(BMLogsWithPrefix(e.session.log, @"Stage over temperature").count, 2);

    // Recovery: switch the heater off and let the stage cool below the limit.
    [e toggleHeater];
    XCTAssertFalse(e.heaterOn);
    XCTAssertEqual(e.state, BMMachineStateFault);
    BMTestAdvance(e, 8.0);
    XCTAssertEqual(e.state, BMMachineStateFault, @"The fault state is held while the stage cools");
    XCTAssertLessThan(e.stageTempActual, 100.0);
    XCTAssertEqual(BMLogsWithPrefix(e.session.log, @"Stage over temperature").count, 2);

    // Applying the GaAs recipe and clearing the fault resumes heating back to a stable Ready state.
    [e applyRecipe:[BMRecipeLibrary recipeWithIdentifier:@"AL-25-GAAS"]];
    XCTAssertEqual(e.state, BMMachineStateHeating);
    [e clearFault];
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertEqual(e.state, BMMachineStateHeating);
    BMAdvanceToReady(e);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertGreaterThan(e.stageTempActual, 75.0);
    XCTAssertLessThanOrEqual(e.stageTempActual, 80.0);
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertEqual(BMLogsWithPrefix(e.session.log, @"Stage over temperature").count, 2);
}

#pragma mark - Interlocks

- (void)testInterlockReasonBranches {
    // Power off.
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:BMFreshSession()];
    XCTAssertEqualObjects([e interlockReason], @"Power is off");

    // No sample loaded is reported even while the self-test runs.
    [e powerKey];
    XCTAssertEqualObjects([e interlockReason], @"No sample loaded");
    BMTestAdvance(e, 1.3);
    XCTAssertEqualObjects([e interlockReason], @"No sample loaded");

    // A loaded machine that is power-cycled reports the self-test, then the missing vacuum.
    BMSimulationEngine *cycling = BMTestEngineReady(@"SQ-01");
    [cycling powerKey];
    XCTAssertEqual(cycling.state, BMMachineStateOff);
    [cycling powerKey];
    XCTAssertEqual(cycling.state, BMMachineStateBoot);
    XCTAssertEqualObjects([cycling interlockReason], @"Self-test in progress");
    BMTestAdvance(cycling, 1.3);
    XCTAssertEqual(cycling.state, BMMachineStateIdle);
    XCTAssertEqualObjects([cycling interlockReason], @"Vacuum below 20 inHg");

    // E-stop.
    [e emergencyStop];
    XCTAssertEqualObjects([e interlockReason], @"Emergency stop engaged");
    XCTAssertFalse([e canBond]);
    [e resetEmergencyStop];

    // Fresh ready engine.
    e = BMTestEngineReady(@"SQ-01");
    XCTAssertEqualObjects([e interlockReason], @"");
    XCTAssertTrue([e canBond]);

    // Bonding in progress.
    XCTAssertTrue([e beginBond]);
    XCTAssertEqualObjects([e interlockReason], @"Bond sequence in progress");
    [e abortBond];
    XCTAssertEqualObjects([e interlockReason], @"");

    // Indexing (looping) between bonds.
    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 0.45);
    XCTAssertFalse(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateLooping);
    XCTAssertEqualObjects([e interlockReason], @"Stage is indexing");
    XCTAssertEqualObjects(e.statusMessage, @"INDEXING");
    XCTAssertEqualObjects(e.hintMessage, @"Moving to Q1.DRV");
    BMTestAdvance(e, 0.45);
    XCTAssertEqual(e.state, BMMachineStateReady);

    // Vacuum below threshold.
    e.vacuumInHg = 15.0;
    XCTAssertEqualObjects([e interlockReason], @"Vacuum below 20 inHg");
    e.vacuumInHg = 26.4;
    e.vacuumOn = NO;
    XCTAssertEqualObjects([e interlockReason], @"Vacuum below 20 inHg");
    e.vacuumOn = YES;

    // Heater off.
    e.heaterOn = NO;
    XCTAssertEqualObjects([e interlockReason], @"Stage heater is off");
    e.heaterOn = YES;

    // Temperature not yet stabilized.
    e.stageTempActual = e.stageTempSet - 10.0;
    XCTAssertEqualObjects([e interlockReason], @"Stage temperature stabilizing");
    e.stageTempActual = e.stageTempSet;

    // Stage above the sample limit while the setpoint matches.
    e.stageTempSet = 160.0;
    e.stageTempActual = 160.0;
    XCTAssertEqualObjects([e interlockReason], @"Stage above sample thermal limit");
    e.stageTempSet = 120.0;
    e.stageTempActual = 120.0;

    // Spool, tool life and tail.
    e.spoolRemainingPct = 0.5;
    XCTAssertEqualObjects([e interlockReason], @"Wire spool empty");
    e.spoolRemainingPct = 50.0;
    e.toolLifePct = 0.05;
    XCTAssertEqualObjects([e interlockReason], @"Wedge tool life exhausted");
    e.toolLifePct = 0.9;
    e.wireTailMil = 1.9;
    XCTAssertEqualObjects([e interlockReason], @"Wire tail too short");
    e.wireTailMil = 6.0;
    XCTAssertEqualObjects([e interlockReason], @"");

    // No net selected.
    e.selectedNetIndex = 99;
    XCTAssertNil([e currentNet]);
    XCTAssertEqualObjects([e interlockReason], @"Select a net");
    e.selectedNetIndex = 0;
    XCTAssertEqualObjects([e interlockReason], @"");

    // Residual fault bit while the state is Ready.
    e.faults = BMFaultCodeSpool;
    XCTAssertEqualObjects([e interlockReason], @"Wire spool empty");
    e.faults = BMFaultCodeBond;
    XCTAssertEqualObjects([e interlockReason], @"Bond fault · inspect pad and retry");
    e.faults = BMFaultCodeNone;

    // Close net 0 with its second bond; a closed net reports as already closed.
    XCTAssertTrue(BMTestCloseCurrentNet(e));
    XCTAssertTrue(e.session.sample.nets[0].closed);
    XCTAssertEqual(e.selectedNetIndex, 1);
    [e selectNetAtIndex:0];
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqualObjects([e interlockReason], @"Net already closed");
    XCTAssertFalse([e canBond]);

    // Fault state reports the fault description.
    e.faults = BMFaultCodeTool;
    e.state = BMMachineStateFault;
    XCTAssertEqualObjects([e interlockReason], @"Wedge tool life exhausted");
    e.faults = BMFaultCodeNone;
    XCTAssertEqualObjects([e interlockReason], @"No active fault");

    // Unexpected non-ready state.
    e.state = BMMachineStateIdle;
    XCTAssertEqualObjects([e interlockReason], @"Machine is not ready");

    // beginBond logs the refusal as a fault.
    NSInteger before = (NSInteger)e.session.log.count;
    XCTAssertFalse([e beginBond]);
    XCTAssertEqual(e.session.log.count, before + 1);
    XCTAssertEqual(e.session.log.lastObject.kind, BMLogKindFault);
    XCTAssertEqualObjects(e.session.log.lastObject.message, @"Interlock · Machine is not ready");
}

- (void)testInterlockClosedNetAndFreeformWithoutContacts {
    BMSimulationEngine *demo = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary demoSession]];
    [demo selectNetAtIndex:2];
    XCTAssertEqualObjects([demo interlockReason], @"Net already closed");
    XCTAssertFalse([demo beginBond]);
    XCTAssertEqualObjects(demo.session.log.lastObject.message, @"Interlock · Net already closed");

    // Freeform chip without contacts.
    BMSimulationEngine *e = BMTestEngineReady(@"FF-01");
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertTrue([e isFreeformSample]);
    XCTAssertNil([e currentNet]);
    XCTAssertEqualObjects(e.statusMessage, @"FREEFORM · NO CONTACTS");
    XCTAssertEqualObjects(e.hintMessage, @"Place a contact on the die (P), then hold Space to bond");
    XCTAssertEqualObjects([e interlockReason], @"Place a contact on the chip first");
    XCTAssertFalse([e beginBond]);
    XCTAssertEqualObjects(e.session.log.lastObject.message, @"Interlock · Place a contact on the chip first");
    XCTAssertFalse([e allNetsClosed]);
}

- (void)testFaultDescriptions {
    BMSimulationEngine *e = BMTestEngineReady(@"SQ-01");
    e.state = BMMachineStateFault;
    NSDictionary<NSNumber *, NSString *> *expected = @{
        @(BMFaultCodeEmergency): @"Emergency stop engaged",
        @(BMFaultCodeVacuum): @"Vacuum below 20 inHg",
        @(BMFaultCodeTemperature): @"Stage temperature above sample limit",
        @(BMFaultCodeWire): @"Wire not severed · adjust pull-back",
        @(BMFaultCodeTool): @"Wedge tool life exhausted",
        @(BMFaultCodeSpool): @"Wire spool empty",
        @(BMFaultCodeBond): @"Bond fault · inspect pad and retry",
    };
    for (NSNumber *code in expected) {
        e.faults = code.integerValue;
        [e updateStatus];
        XCTAssertEqualObjects([e interlockReason], expected[code], @"fault %@", code);
        XCTAssertEqualObjects(e.hintMessage, expected[code], @"hint %@", code);
        XCTAssertEqualObjects(e.statusMessage, @"FAULT");
    }
    // Priority order: Emergency first, then Vacuum, Temperature, Wire, Tool, Spool, Bond.
    e.faults = BMFaultCodeBond | BMFaultCodeSpool | BMFaultCodeTool;
    XCTAssertEqualObjects([e interlockReason], @"Wedge tool life exhausted");
    e.faults = BMFaultCodeBond | BMFaultCodeWire;
    XCTAssertEqualObjects([e interlockReason], @"Wire not severed · adjust pull-back");
    e.faults = BMFaultCodeTemperature | BMFaultCodeVacuum;
    XCTAssertEqualObjects([e interlockReason], @"Vacuum below 20 inHg");
    e.faults = BMFaultCodeEmergency | BMFaultCodeVacuum;
    XCTAssertEqualObjects([e interlockReason], @"Emergency stop engaged");
    e.faults = BMFaultCodeNone;
    XCTAssertEqualObjects([e interlockReason], @"No active fault");
}

#pragma mark - Bonding

- (void)testFullBondSequenceTwoBondNet {
    BMSimulationEngine *e = BMTestEngineReady(@"SQ-01");
    BMSession *s = e.session;
    BMNet *net0 = s.sample.nets[0];
    BMNet *net1 = s.sample.nets[1];
    XCTAssertEqualObjects([e currentPattern], (@[@1, @2]));
    XCTAssertEqual([e currentParameterSet], 1);
    XCTAssertFalse([e isCurrentBondFinal], @"The 1-2 pattern ends on its second bond");
    XCTAssertEqual([e currentTargetPad], net0.chipPad);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · Q1.DRV");

    // Begin the first bond.
    XCTAssertTrue([e beginBond]);
    XCTAssertTrue(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateFirstBond);
    XCTAssertEqualWithAccuracy(e.bondProgress, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.bondElapsed, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolZ, 1.0, 1e-9);
    XCTAssertFalse(e.ultrasonicOn);
    XCTAssertNil(e.lastBond);
    XCTAssertEqualObjects(e.statusMessage, @"BONDING · Q1.DRV · DESCENDING");
    XCTAssertEqualObjects(e.hintMessage, @"Release to abort before contact");
    XCTAssertEqualObjects([e stateText], @"1ST BOND");
    XCTAssertEqualObjects([e interlockReason], @"Bond sequence in progress");

    // Descent: 0.18 s.
    [e advanceBy:0.09];
    XCTAssertEqualWithAccuracy(e.bondElapsed, 0.09, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolZ, 0.5, 1e-6);
    XCTAssertFalse(e.ultrasonicOn);
    XCTAssertEqualObjects(e.statusMessage, @"BONDING · Q1.DRV · DESCENDING");
    XCTAssertEqualWithAccuracy(e.bondProgress, 0.09 / 0.385, 1e-6);

    // Ultrasonic scrub: 0.18 → 0.225 s (45 ms).
    [e advanceBy:0.10]; // 0.19
    XCTAssertTrue(e.ultrasonicOn);
    XCTAssertEqualWithAccuracy(e.toolZ, 0.0, 1e-9);
    XCTAssertEqualObjects(e.statusMessage, @"BONDING · Q1.DRV · ULTRASONIC");
    XCTAssertEqualObjects(e.hintMessage, @"Ultrasonic energy on · hold steady");
    [e advanceBy:0.03]; // 0.22
    XCTAssertTrue(e.ultrasonicOn);
    XCTAssertGreaterThan(e.scrubPhase, 0.0);

    // Retract: 0.225 → 0.385 s.
    [e advanceBy:0.03]; // 0.25
    XCTAssertFalse(e.ultrasonicOn);
    XCTAssertEqualObjects(e.statusMessage, @"BONDING · Q1.DRV · RETRACTING");
    XCTAssertEqualWithAccuracy(e.toolZ, (0.25 - 0.225) / 0.16, 1e-6);
    XCTAssertTrue(e.bonding);

    // Finish at 0.385 s.
    [e advanceBy:0.10]; // 0.35
    XCTAssertTrue(e.bonding);
    XCTAssertEqualWithAccuracy(e.toolZ, (0.35 - 0.225) / 0.16, 1e-6);
    [e advanceBy:0.05]; // 0.40 → finished
    XCTAssertFalse(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateLooping);
    XCTAssertEqual(e.currentOrdinal, 1);
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(net0.bonds.count, 1);
    XCTAssertFalse(net0.closed);
    XCTAssertTrue(net0.chipPad.bonded);
    XCTAssertFalse(net0.linePad.bonded);
    XCTAssertEqual(net0.chipPad.bondQuality, e.lastBond.quality);
    BMBond *first = e.lastBond;
    XCTAssertNotNil(first);
    XCTAssertEqual(s.bonds.count, 1);
    XCTAssertEqual(s.bonds.firstObject, first);
    XCTAssertEqual(first.netIndex, 0);
    XCTAssertEqual(first.ordinal, 0);
    XCTAssertFalse(first.stitch);
    XCTAssertEqualWithAccuracy(first.power, 0.55, 1e-9);
    XCTAssertEqualWithAccuracy(first.timeMS, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(first.forceG, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(first.temperatureC, e.stageTempActual, 1e-9, @"Bond records the measured stage temperature");
    XCTAssertGreaterThanOrEqual(first.temperatureC, 115.0);
    XCTAssertLessThanOrEqual(first.temperatureC, 120.0);
    XCTAssertEqual(first.grade, BMBondGradeA);
    XCTAssertEqualObjects(first.defect, @"—");
    XCTAssertGreaterThan(first.quality, 90.0);
    XCTAssertGreaterThan(first.strengthGF, 10.0);
    XCTAssertGreaterThan(first.resistanceMOhm, 0.0);
    XCTAssertEqualWithAccuracy(e.toolZ, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.bondProgress, 0.0, 1e-9);
    XCTAssertFalse(e.ultrasonicOn);
    XCTAssertEqual(e.toolBondCount, 1);
    XCTAssertEqualWithAccuracy(e.toolLifePct, 1.0 - 1.0 / 50000.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.spoolRemainingPct, 81.98, 1e-9);
    XCTAssertEqualObjects(e.statusMessage, @"INDEXING");
    XCTAssertEqualObjects(e.hintMessage, @"Moving to Q1.DRV");
    XCTAssertEqual([e currentTargetPad], net0.linePad);
    XCTAssertEqualWithAccuracy(e.toolTargetMM.x, net0.linePad.stagePoint.x, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolTargetMM.y, net0.linePad.stagePoint.y, 1e-9);

    // The first bond is logged as a Bond entry.
    BMLogEntry *bondLog = BMLogContaining(s.log, @"First bond · ");
    XCTAssertNotNil(bondLog);
    XCTAssertEqual(bondLog.kind, BMLogKindBond);
    XCTAssertEqualObjects(bondLog.netLabel, @"Q1.DRV");
    XCTAssertEqualObjects(bondLog.gradeText, @"A");
    NSString *expectedBondLog = [NSString stringWithFormat:@"First bond · %.0f%% · %.1f gf · %.1f mΩ",
                                 first.quality, first.strengthGF, first.resistanceMOhm];
    XCTAssertEqualObjects(bondLog.message, expectedBondLog);

    // Indexing takes 0.35 s; the tool glides toward the line pad.
    BMTestAdvance(e, 0.25);
    XCTAssertEqual(e.state, BMMachineStateLooping);
    XCTAssertGreaterThan(e.toolPointMM.x, e.toolTargetMM.x + 1e-9, @"Still approaching the line pad");
    XCTAssertLessThan(e.toolPointMM.x, net0.chipPad.stagePoint.x, @"Already moving away from the chip pad");
    BMTestAdvance(e, 0.15);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqualWithAccuracy(e.autoMoveProgress, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolPointMM.x, net0.linePad.stagePoint.x, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolPointMM.y, net0.linePad.stagePoint.y, 1e-9);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 2ND BOND · Q1.DRV");
    XCTAssertEqualObjects(e.hintMessage, @"Hold the bond lever (Space) over Q1.DRV");
    XCTAssertEqual([e currentTargetPad], net0.linePad);

    // Second bond: 0.18 + 0.04 + 0.16 + 0.12 = 0.50 s, with pull-back.
    XCTAssertTrue([e beginBond]);
    XCTAssertEqual(e.state, BMMachineStateSecondBond);
    XCTAssertEqualObjects([e stateText], @"2ND BOND");
    XCTAssertNil(e.lastBond, @"Starting a bond clears the previous bond pointer");
    BMTestAdvance(e, 0.20); // descent ends at 0.18
    XCTAssertTrue(e.ultrasonicOn);
    XCTAssertEqualObjects(e.statusMessage, @"BONDING · Q1.DRV · ULTRASONIC");
    BMTestAdvance(e, 0.05); // 0.25: scrub ends at 0.22
    XCTAssertFalse(e.ultrasonicOn);
    XCTAssertEqualObjects(e.statusMessage, @"BONDING · Q1.DRV · PULL-BACK");
    XCTAssertEqualObjects(e.hintMessage, @"Ultrasonic energy on · hold steady");
    BMTestAdvance(e, 0.20); // 0.45: rise ends at 0.38, pull-back until 0.50
    XCTAssertTrue(e.bonding);
    XCTAssertEqualWithAccuracy(e.toolZ, 1.0, 1e-9);
    XCTAssertEqualObjects(e.statusMessage, @"BONDING · Q1.DRV · PULL-BACK");
    BMTestAdvance(e, 0.10); // 0.55 → finished
    XCTAssertFalse(e.bonding);
    XCTAssertTrue(net0.closed);
    XCTAssertTrue(net0.linePad.bonded);
    XCTAssertEqual(net0.bonds.count, 2);
    XCTAssertEqual(s.bonds.count, 2);
    BMBond *second = e.lastBond;
    XCTAssertEqual(second.ordinal, 1);
    XCTAssertFalse(second.stitch);
    XCTAssertEqualWithAccuracy(second.power, 0.48, 1e-9);
    XCTAssertEqualWithAccuracy(second.timeMS, 40.0, 1e-9);
    XCTAssertEqualWithAccuracy(second.forceG, 40.0, 1e-9);
    XCTAssertEqual(second.grade, BMBondGradeA);
    CGFloat expectedR = first.resistanceMOhm + second.resistanceMOhm + [BMBondPhysics wireResistanceMOhmForDiameter:25.0 lengthMM:1.1];
    XCTAssertEqualWithAccuracy(net0.resistanceMOhm, expectedR, 1e-9);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqual(e.selectedNetIndex, 1, @"Advances to the next open net");
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · Q1.RO");
    XCTAssertEqualObjects(e.hintMessage, @"Hold the bond lever (Space) over Q1.RO");
    XCTAssertEqual([e currentTargetPad], net1.chipPad);
    XCTAssertEqualWithAccuracy(e.toolTargetMM.x, net1.chipPad.stagePoint.x, 1e-9);
    XCTAssertEqual(e.toolBondCount, 2);
    BMLogEntry *secondLog = BMLogContaining(s.log, @"Second bond · ");
    XCTAssertNotNil(secondLog);
    XCTAssertEqual(secondLog.kind, BMLogKindBond);
    BMLogEntry *netClosed = BMLogContaining(s.log, @"Net closed · ");
    XCTAssertNotNil(netClosed);
    XCTAssertEqual(netClosed.kind, BMLogKindInfo);
    XCTAssertEqualObjects(netClosed.netLabel, @"Q1.DRV");
    NSString *expectedClosedLog = [NSString stringWithFormat:@"Net closed · %.1f mΩ · next Q1.RO", net0.resistanceMOhm];
    XCTAssertEqualObjects(netClosed.message, expectedClosedLog);

    // Close every remaining net.
    for (NSInteger i = 1; i < 12; i++) {
        XCTAssertTrue(BMTestCloseCurrentNet(e), @"net %ld", (long)i);
    }
    XCTAssertTrue([e allNetsClosed]);
    XCTAssertEqual(s.closedNetCount, 12);
    XCTAssertEqual(s.bonds.count, 24);
    XCTAssertEqual(e.selectedNetIndex, 11);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqualObjects(e.statusMessage, @"ALL NETS CLOSED");
    XCTAssertEqualObjects(e.hintMessage, @"Open Cryostat to cool down and measure");
    XCTAssertEqualWithAccuracy(s.yieldPercent, 100.0, 1e-9);
    BMLogEntry *allClosed = BMLogContaining(s.log, @"All nets closed · ");
    XCTAssertNotNil(allClosed);
    XCTAssertEqual(allClosed.kind, BMLogKindInfo);
    XCTAssertEqualObjects(allClosed.message, @"All nets closed · yield 100.0% · cryostat interlock released");
    XCTAssertEqualObjects([e interlockReason], @"Net already closed");
    XCTAssertTrue([e startCooldown]);
}

- (void)testFinalBondSeverReleaseState {
    BMSimulationEngine *e = BMTestEngineReady(@"SQ-01");
    BMNet *net0 = e.session.sample.nets[0];
    XCTAssertNil(e.severedNet);
    XCTAssertEqualWithAccuracy(e.severFlash, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.severPull, 0.0, 1e-9);

    // First bond plus indexing to the line pad.
    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 0.40);
    XCTAssertEqual(e.state, BMMachineStateLooping);
    BMTestAdvance(e, 0.40);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 2ND BOND · Q1.DRV");
    XCTAssertNil(e.severedNet, @"The first bond never severs wire");
    XCTAssertEqualWithAccuracy(e.severFlash, 0.0, 1e-9);

    // Second bond: 0.18 descent + 0.04 scrub + 0.16 rise + 0.12 pull.
    XCTAssertTrue([e beginBond]);
    XCTAssertEqualWithAccuracy(e.severPull, 0.0, 1e-9, @"beginBond resets the pull state");
    BMTestAdvance(e, 0.30); // still rising at 0.30 s, pull starts at 0.38
    XCTAssertEqualWithAccuracy(e.severPull, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.severFlash, 0.0, 1e-9);
    XCTAssertNil(e.severedNet);

    // Pull-back phase drives severPull from 0 to 1 over 0.12 s.
    BMTestAdvance(e, 0.10); // 0.40 s → mid-pull
    XCTAssertTrue(e.bonding);
    XCTAssertGreaterThan(e.severPull, 0.0);
    XCTAssertLessThan(e.severPull, 1.0);
    XCTAssertEqualWithAccuracy(e.severPull, (0.40 - 0.38) / 0.12, 1e-6);
    BMTestAdvance(e, 0.05); // 0.45 s → further along the pull
    XCTAssertGreaterThan(e.severPull, 0.0);

    // The bond finishes at 0.50 s: the wire snaps at the second bond.
    BMTestAdvance(e, 0.10); // 0.55 s → finished
    XCTAssertFalse(e.bonding);
    XCTAssertTrue(net0.closed);
    XCTAssertEqualWithAccuracy(e.severPull, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.severFlash, 1.0, 1e-6);
    XCTAssertEqualWithAccuracy(e.severAge, 0.0, 1e-6);
    XCTAssertEqual(e.severedNet, net0);

    // The flash decays over ~0.55 s while the loop settles.
    BMTestAdvance(e, 0.30);
    XCTAssertGreaterThan(e.severFlash, 0.0);
    XCTAssertLessThan(e.severFlash, 1.0);
    XCTAssertGreaterThan(e.severAge, 0.25);
    XCTAssertEqual(e.severedNet, net0);
    BMTestAdvance(e, 0.30);
    XCTAssertEqualWithAccuracy(e.severFlash, 0.0, 1e-9);
    XCTAssertNil(e.severedNet, @"The settled loop clears the severed-net pointer");

    // The next bond starts clean.
    XCTAssertTrue([e beginBond]);
    XCTAssertEqualWithAccuracy(e.severPull, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.severFlash, 0.0, 1e-9);
    XCTAssertNil(e.severedNet);
    [e endBondHold]; // abort before contact
    XCTAssertFalse(e.bonding);
}

- (void)testSeverStateClearedByAbortAndFaultPaths {
    BMSimulationEngine *e = BMTestEngineReady(@"SQ-01");
    BMNet *net0 = e.session.sample.nets[0];

    // Close the first net so a sever flash is live.
    XCTAssertTrue(BMTestCloseCurrentNet(e));
    XCTAssertGreaterThan(e.severFlash, 0.0);
    XCTAssertEqual(e.severedNet, net0);

    // Unloading the sample clears all sever state.
    [e unloadSample];
    XCTAssertEqualWithAccuracy(e.severFlash, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.severPull, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.severAge, 0.0, 1e-9);
    XCTAssertNil(e.severedNet);

    // An aborted pull never leaves a stray flash behind.
    BMSimulationEngine *e2 = BMTestEngineReady(@"SQ-01");
    XCTAssertTrue(BMTestCloseCurrentNet(e2));
    XCTAssertGreaterThan(e2.severFlash, 0.0);
    [e2 emergencyStop];
    XCTAssertEqualWithAccuracy(e2.severPull, 0.0, 1e-9);
    XCTAssertFalse(e2.bonding);
    XCTAssertEqual(e2.faults & BMFaultCodeEmergency, BMFaultCodeEmergency);
}

- (void)testHoldAbortBeforeContactAndReleaseAfterContact {
    BMSimulationEngine *e = BMTestEngineReady(@"SQ-01");
    BMSession *s = e.session;

    // Releasing before 0.18 s aborts the sequence.
    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 0.10);
    XCTAssertTrue(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateFirstBond);
    [e endBondHold];
    XCTAssertFalse(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqualWithAccuracy(e.toolZ, 1.0, 1e-9);
    XCTAssertFalse(e.ultrasonicOn);
    XCTAssertEqual(s.bonds.count, 0);
    XCTAssertNil(e.lastBond);
    XCTAssertEqualObjects(s.log.lastObject.message, @"Sequence aborted before contact");
    XCTAssertEqual(s.log.lastObject.kind, BMLogKindFault);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · Q1.DRV");
    // Nothing happens if time keeps advancing after the abort.
    BMTestAdvance(e, 0.5);
    XCTAssertEqual(s.bonds.count, 0);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual(e.toolBondCount, 0);

    // Releasing after 0.18 s lets the bond finish.
    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 0.20);
    XCTAssertTrue(e.bonding);
    XCTAssertTrue(e.ultrasonicOn);
    [e endBondHold];
    XCTAssertTrue(e.bonding, @"The ultrasonic scrub keeps running after release");
    BMTestAdvance(e, 0.25);
    XCTAssertFalse(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateLooping);
    XCTAssertEqual(s.bonds.count, 1);
    XCTAssertNotNil(e.lastBond);

    // abortBond directly, mid-scrub.
    BMTestAdvance(e, 0.5);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 0.20);
    XCTAssertTrue(e.ultrasonicOn);
    [e abortBond];
    XCTAssertFalse(e.bonding);
    XCTAssertFalse(e.ultrasonicOn);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual(e.currentOrdinal, 1, @"The first bond of the net remains");
    XCTAssertEqual(s.bonds.count, 1);
    XCTAssertEqualObjects(s.log.lastObject.message, @"Sequence aborted before contact");

    // abortBond when idle is a no-op.
    NSInteger logCount = (NSInteger)s.log.count;
    [e abortBond];
    XCTAssertEqual(s.log.count, logCount);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual(e.currentOrdinal, 1);
}

- (void)testStitchPatterns {
    // 1-2-2: three bonds per net, first uses set 1, stitch and final use set 2.
    BMRecipe *r = [BMRecipeLibrary defaultRecipe];
    r.stitchEnabled = YES;
    r.stitchMode = @"1-2-2";
    r.power1 = 0.55; r.time1 = 30.0; r.force1 = 45.0;
    r.power2 = 0.48; r.time2 = 20.0; r.force2 = 40.0;
    BMSimulationEngine *e = BMTestEngineReadyWithRecipe(@"SQ-01", r);
    XCTAssertEqualObjects([e currentPattern], (@[@1, @2, @2]));
    XCTAssertEqual([e currentParameterSet], 1);
    XCTAssertFalse([e isCurrentBondFinal]);
    XCTAssertEqual([e currentTargetPad], e.session.sample.nets[0].chipPad);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · Q1.DRV");
    XCTAssertEqualObjects(e.hintMessage, @"Hold the bond lever (Space) over Q1.DRV");

    BMNet *net = e.session.sample.nets[0];

    // Bond 0 (set 1) → INDEXING.
    XCTAssertTrue([e beginBond]);
    XCTAssertEqual(e.state, BMMachineStateFirstBond);
    BMTestAdvance(e, 0.5); // 0.18 + 0.03 + 0.16 = 0.37
    XCTAssertFalse(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateLooping);
    XCTAssertEqual(e.currentOrdinal, 1);
    XCTAssertEqual(e.lastBond.ordinal, 0);
    XCTAssertFalse(e.lastBond.stitch);
    XCTAssertEqualWithAccuracy(e.lastBond.power, 0.55, 1e-9);
    XCTAssertEqualWithAccuracy(e.lastBond.timeMS, 30.0, 1e-9);
    XCTAssertEqual([e currentTargetPad], net.stitchPad);
    XCTAssertEqualObjects(e.hintMessage, @"Moving to Q1.DRV");

    BMTestAdvance(e, 0.45);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual([e currentParameterSet], 2);
    XCTAssertFalse([e isCurrentBondFinal]);
    XCTAssertEqualObjects(e.statusMessage, @"READY · STITCH · Q1.DRV");
    XCTAssertEqualObjects(e.hintMessage, @"Hold the bond lever (Space) over Q1.DRV");
    XCTAssertEqual([e currentTargetPad], net.stitchPad);

    // Bond 1 (set 2, stitch) → INDEXING.
    XCTAssertTrue([e beginBond]);
    XCTAssertEqual(e.state, BMMachineStateStitchBond);
    XCTAssertEqualObjects([e stateText], @"STITCH");
    XCTAssertEqualObjects(e.statusMessage, @"BONDING · Q1.DRV · DESCENDING");
    BMTestAdvance(e, 0.25); // 0.18 + 0.02 = 0.20; rise ends 0.36; no pull-back for a stitch bond
    XCTAssertFalse(e.ultrasonicOn);
    XCTAssertEqualObjects(e.statusMessage, @"BONDING · Q1.DRV · RETRACTING");
    BMTestAdvance(e, 0.15); // 0.40 ≥ 0.36
    XCTAssertFalse(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateLooping);
    XCTAssertEqual(e.currentOrdinal, 2);
    XCTAssertEqual(e.lastBond.ordinal, 1);
    XCTAssertTrue(e.lastBond.stitch);
    XCTAssertEqualWithAccuracy(e.lastBond.power, 0.48, 1e-9);
    XCTAssertEqualWithAccuracy(e.lastBond.timeMS, 20.0, 1e-9);
    XCTAssertTrue(net.stitchPad.bonded);
    XCTAssertEqual(net.bonds.count, 2);
    XCTAssertFalse(net.closed);
    XCTAssertEqual([e currentTargetPad], net.linePad);
    XCTAssertNotNil(BMLogContaining(e.session.log, @"Stitch bond · "));

    BMTestAdvance(e, 0.45);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual([e currentParameterSet], 2);
    XCTAssertTrue([e isCurrentBondFinal]);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 2ND BOND · Q1.DRV");
    XCTAssertEqual([e currentTargetPad], net.linePad);

    // Bond 2 (set 2, final) closes the net with three bonds.
    XCTAssertTrue([e beginBond]);
    XCTAssertEqual(e.state, BMMachineStateSecondBond);
    BMTestAdvance(e, 0.22); // 0.20 scrub end
    XCTAssertEqualObjects(e.statusMessage, @"BONDING · Q1.DRV · PULL-BACK");
    BMTestAdvance(e, 0.40); // total 0.62 ≥ 0.18 + 0.02 + 0.16 + 0.12 = 0.48
    XCTAssertFalse(e.bonding);
    XCTAssertTrue(net.closed);
    XCTAssertEqual(net.bonds.count, 3);
    XCTAssertTrue(net.linePad.bonded);
    XCTAssertFalse(e.lastBond.stitch);
    XCTAssertEqualWithAccuracy(e.lastBond.power, 0.48, 1e-9);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqual(e.selectedNetIndex, 1);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · Q1.RO");

    // 1-1-2: the middle bond uses parameter set 1, the final bond uses set 2.
    BMRecipe *r112 = [BMRecipeLibrary defaultRecipe];
    r112.stitchEnabled = YES;
    r112.stitchMode = @"1-1-2";
    BMSimulationEngine *e112 = BMTestEngineReadyWithRecipe(@"SQ-01", r112);
    XCTAssertEqualObjects([e112 currentPattern], (@[@1, @1, @2]));
    e112.currentOrdinal = 1;
    XCTAssertEqual([e112 currentParameterSet], 1);
    XCTAssertFalse([e112 isCurrentBondFinal]);
    XCTAssertEqual([e112 currentTargetPad], e112.session.sample.nets[0].stitchPad);
    e112.currentOrdinal = 2;
    XCTAssertEqual([e112 currentParameterSet], 2);
    XCTAssertTrue([e112 isCurrentBondFinal]);
    XCTAssertEqual([e112 currentTargetPad], e112.session.sample.nets[0].linePad);
    // Bond the middle bond for real: time1 = 45 ms → total 0.18 + 0.045 + 0.16 = 0.385.
    e112.currentOrdinal = 0;
    XCTAssertTrue(BMTestRunBond(e112));
    BMTestAdvance(e112, 0.45);
    XCTAssertTrue([e112 beginBond]);
    XCTAssertEqual(e112.state, BMMachineStateStitchBond);
    BMTestAdvance(e112, 0.42);
    XCTAssertFalse(e112.bonding);
    XCTAssertEqual(e112.lastBond.ordinal, 1);
    XCTAssertTrue(e112.lastBond.stitch);
    XCTAssertEqualWithAccuracy(e112.lastBond.power, r112.power1, 1e-9);
    XCTAssertEqualWithAccuracy(e112.lastBond.timeMS, r112.time1, 1e-9);
    XCTAssertEqualWithAccuracy(e112.lastBond.forceG, r112.force1, 1e-9);

    // 1-2-1: middle bond uses set 2, final bond uses set 1.
    BMRecipe *r121 = [BMRecipeLibrary defaultRecipe];
    r121.stitchEnabled = YES;
    r121.stitchMode = @"1-2-1";
    r121.power1 = 0.55; r121.time1 = 30.0; r121.force1 = 45.0;
    r121.power2 = 0.48; r121.time2 = 20.0; r121.force2 = 40.0;
    BMSimulationEngine *e121 = BMTestEngineReadyWithRecipe(@"SQ-01", r121);
    XCTAssertEqualObjects([e121 currentPattern], (@[@1, @2, @1]));
    e121.currentOrdinal = 1;
    XCTAssertEqual([e121 currentParameterSet], 2);
    XCTAssertEqual([e121 currentTargetPad], e121.session.sample.nets[0].stitchPad);
    e121.currentOrdinal = 2;
    XCTAssertEqual([e121 currentParameterSet], 1);
    XCTAssertTrue([e121 isCurrentBondFinal]);
    XCTAssertEqual([e121 currentTargetPad], e121.session.sample.nets[0].linePad);
    e121.currentOrdinal = 0;
    XCTAssertTrue(BMTestRunBond(e121));
    BMTestAdvance(e121, 0.45);
    XCTAssertTrue([e121 beginBond]);
    BMTestAdvance(e121, 0.42);
    XCTAssertEqual(e121.lastBond.ordinal, 1);
    XCTAssertTrue(e121.lastBond.stitch);
    XCTAssertEqualWithAccuracy(e121.lastBond.power, 0.48, 1e-9);
    XCTAssertEqualWithAccuracy(e121.lastBond.timeMS, 20.0, 1e-9);
    BMTestAdvance(e121, 0.45);
    XCTAssertTrue([e121 beginBond]);
    XCTAssertEqual(e121.state, BMMachineStateSecondBond);
    BMTestAdvance(e121, 0.55); // 0.18 + 0.03 + 0.16 + 0.12 = 0.49
    XCTAssertFalse(e121.bonding);
    XCTAssertTrue(e121.session.sample.nets[0].closed);
    XCTAssertEqual(e121.session.sample.nets[0].bonds.count, 3);
    XCTAssertFalse(e121.lastBond.stitch);
    XCTAssertEqualWithAccuracy(e121.lastBond.power, 0.55, 1e-9);
    XCTAssertEqualWithAccuracy(e121.lastBond.timeMS, 30.0, 1e-9);

    // 2-2: both bonds use parameter set 2; the first bond already uses power2/time2.
    BMRecipe *r22 = [BMRecipeLibrary defaultRecipe];
    r22.stitchEnabled = YES;
    r22.stitchMode = @"2-2";
    r22.power1 = 0.55; r22.time1 = 45.0; r22.force1 = 45.0;
    r22.power2 = 0.48; r22.time2 = 20.0; r22.force2 = 40.0;
    BMSimulationEngine *e22 = BMTestEngineReadyWithRecipe(@"SQ-01", r22);
    XCTAssertEqualObjects([e22 currentPattern], (@[@2, @2]));
    XCTAssertEqual([e22 currentParameterSet], 2);
    XCTAssertFalse([e22 isCurrentBondFinal], @"The 2-2 pattern still needs its second bond");
    XCTAssertEqual([e22 currentTargetPad], e22.session.sample.nets[0].chipPad);
    XCTAssertTrue(BMTestRunBond(e22));
    XCTAssertFalse(e22.lastBond.stitch, @"The first of two 2-2 bonds is not a stitch");
    XCTAssertEqualWithAccuracy(e22.lastBond.power, 0.48, 1e-9);
    XCTAssertEqualWithAccuracy(e22.lastBond.timeMS, 20.0, 1e-9);
    XCTAssertFalse(e22.session.sample.nets[0].closed);
    XCTAssertEqual(e22.currentOrdinal, 1);
    XCTAssertTrue([e22 isCurrentBondFinal]);
    XCTAssertTrue(BMTestRunBond(e22));
    XCTAssertTrue(e22.session.sample.nets[0].closed);
    XCTAssertEqual(e22.session.sample.nets[0].bonds.count, 2);
    XCTAssertFalse(e22.lastBond.stitch);
    XCTAssertEqualWithAccuracy(e22.lastBond.power, 0.48, 1e-9);

    // Invalid or disabled stitch modes fall back to the plain 1-2 pattern.
    BMRecipe *bad = [BMRecipeLibrary defaultRecipe];
    bad.stitchEnabled = YES;
    bad.stitchMode = @"9-x";
    BMSimulationEngine *eBad = BMTestEngineReadyWithRecipe(@"SQ-01", bad);
    XCTAssertEqualObjects([eBad currentPattern], (@[@1, @2]));
    bad.stitchMode = @"1";
    [eBad applyRecipe:bad];
    XCTAssertEqualObjects([eBad currentPattern], (@[@1, @2]));
    bad.stitchMode = @"";
    [eBad applyRecipe:bad];
    XCTAssertEqualObjects([eBad currentPattern], (@[@1, @2]));
    bad.stitchMode = @"2-3-2";
    [eBad applyRecipe:bad];
    XCTAssertEqualObjects([eBad currentPattern], (@[@2, @2]), @"Invalid entries are dropped, leaving 2-2");

    BMRecipe *disabled = [BMRecipeLibrary defaultRecipe];
    disabled.stitchEnabled = NO;
    disabled.stitchMode = @"1-1-2";
    BMSimulationEngine *eOff = BMTestEngineReadyWithRecipe(@"SQ-01", disabled);
    XCTAssertEqualObjects([eOff currentPattern], (@[@1, @2]));

    eOff.session.recipe = nil;
    XCTAssertEqualObjects([eOff currentPattern], (@[@1, @2]));
}

- (void)testBondFaultAndClearFault {
    // A recipe far off target produces a failing bond on the first attempt.
    BMRecipe *bad = [BMRecipeLibrary defaultRecipe];
    bad.power1 = 0.0;
    bad.time1 = 10.0;
    bad.force1 = 15.0;
    BMSimulationEngine *e = BMTestEngineReadyWithRecipe(@"SQ-01", bad);
    BMSession *s = e.session;
    BMNet *net = s.sample.nets[0];

    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 0.5); // 0.18 + 0.01 + 0.16 = 0.35
    XCTAssertFalse(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateFault);
    XCTAssertTrue((e.faults & BMFaultCodeBond) != 0);
    XCTAssertTrue(net.damaged);
    XCTAssertFalse(net.closed);
    XCTAssertEqual(net.bonds.count, 1);
    XCTAssertTrue(net.chipPad.bonded);
    XCTAssertEqual(e.currentOrdinal, 0, @"A failed bond does not advance the ordinal");
    BMBond *failed = e.lastBond;
    XCTAssertNotNil(failed);
    XCTAssertEqual(failed.grade, BMBondGradeF);
    XCTAssertLessThan(failed.quality, 45.0);
    XCTAssertEqualObjects(failed.defect, @"Non-stick / lift");
    XCTAssertEqualObjects(e.statusMessage, @"FAULT");
    XCTAssertEqualObjects(e.hintMessage, @"Bond fault · inspect pad and retry");
    XCTAssertEqualObjects([e stateText], @"FAULT");
    BMLogEntry *faultLog = s.log.lastObject;
    XCTAssertEqual(faultLog.kind, BMLogKindFault);
    XCTAssertEqualObjects(faultLog.netLabel, @"Q1.DRV");
    XCTAssertEqualObjects(faultLog.gradeText, @"F");
    XCTAssertTrue([faultLog.message hasPrefix:@"Bond fault · First bond · "]);
    XCTAssertTrue([faultLog.message hasSuffix:@"· Non-stick / lift"]);
    XCTAssertFalse([e beginBond]);
    XCTAssertEqualObjects(s.log.lastObject.message, @"Interlock · Bond fault · inspect pad and retry");

    // clearFault returns to Ready without discarding the bad bond.
    [e clearFault];
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqualObjects(s.log.lastObject.message, @"Fault cleared");
    XCTAssertEqual(s.log.lastObject.kind, BMLogKindInfo);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · Q1.DRV");
    XCTAssertTrue(net.damaged);

    // Re-bond with the default recipe; the net eventually closes with the extra bond.
    [e applyRecipe:[BMRecipeLibrary defaultRecipe]];
    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 0.5);
    XCTAssertEqual(e.state, BMMachineStateLooping);
    BMTestAdvance(e, 0.45);
    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 0.6);
    XCTAssertTrue(net.closed);
    XCTAssertEqual(net.bonds.count, 3);
    XCTAssertEqual(e.selectedNetIndex, 1);
    XCTAssertEqual(e.state, BMMachineStateReady);

    // clearFault with no sample loaded goes to Idle; with E-stop it is ignored.
    BMSimulationEngine *idle = [[BMSimulationEngine alloc] initWithSession:BMFreshSession()];
    idle.state = BMMachineStateFault;
    idle.faults = BMFaultCodeVacuum;
    [idle clearFault];
    XCTAssertEqual(idle.state, BMMachineStateIdle);
    XCTAssertEqual(idle.faults, BMFaultCodeNone);
    XCTAssertEqualObjects(idle.session.log.lastObject.message, @"Fault cleared");

    BMSimulationEngine *stopped = BMTestEngineReady(@"SQ-01");
    [stopped emergencyStop];
    NSInteger logs = (NSInteger)stopped.session.log.count;
    [stopped clearFault];
    XCTAssertTrue(stopped.estop);
    XCTAssertEqual(stopped.state, BMMachineStateEmergencyStop);
    XCTAssertTrue((stopped.faults & BMFaultCodeEmergency) != 0);
    XCTAssertEqual(stopped.session.log.count, logs);
}

- (void)testDamageFaultFromOverpower {
    BMRecipe *hot = [BMRecipeLibrary defaultRecipe];
    hot.power1 = 1.0;
    hot.time1 = 120.0;
    hot.force1 = 150.0;
    BMSimulationEngine *e = BMTestEngineReadyWithRecipe(@"SQ-01", hot);
    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 1.0);
    XCTAssertEqual(e.state, BMMachineStateFault);
    XCTAssertTrue((e.faults & BMFaultCodeBond) != 0);
    XCTAssertGreaterThan(e.lastBond.damage, 0.80);
    XCTAssertEqualObjects(e.lastBond.defect, @"Cratering / pad damage");
    XCTAssertTrue(e.session.sample.nets[0].damaged);
    XCTAssertTrue([e.session.log.lastObject.message hasSuffix:@"· Cratering / pad damage"]);
    XCTAssertTrue([e.session.log.lastObject.message hasPrefix:@"Bond fault · "]);
}

#pragma mark - Pull-back and rework

- (void)testLowPullbackWireFaultAndRework {
    BMRecipe *low = [BMRecipeLibrary defaultRecipe];
    low.pullbackPct = 10.0;
    BMSimulationEngine *e = BMTestEngineReadyWithRecipe(@"SQ-01", low);
    BMSession *s = e.session;
    BMNet *net = s.sample.nets[0];

    XCTAssertTrue(BMTestRunBond(e)); // first bond
    BMTestAdvance(e, 0.45);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual(e.currentOrdinal, 1);

    // Second (final) bond: the wire is not severed because pull-back is 10 %.
    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 0.6);
    XCTAssertFalse(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateFault);
    XCTAssertTrue((e.faults & BMFaultCodeWire) != 0);
    XCTAssertFalse((e.faults & BMFaultCodeBond) != 0);
    XCTAssertFalse(net.closed);
    XCTAssertEqual(net.bonds.count, 2);
    XCTAssertTrue(net.linePad.bonded);
    XCTAssertEqual(e.currentOrdinal, 1, @"Ordinal is preserved so the bond can be retried");
    XCTAssertEqualObjects(e.statusMessage, @"FAULT");
    XCTAssertEqualObjects(e.hintMessage, @"Wire not severed · adjust pull-back");
    XCTAssertEqualObjects([e interlockReason], @"Wire not severed · adjust pull-back");
    BMLogEntry *wireLog = s.log.lastObject;
    XCTAssertEqual(wireLog.kind, BMLogKindFault);
    XCTAssertEqualObjects(wireLog.message, @"Wire not severed · increase clamp pull-back");
    XCTAssertEqualObjects(wireLog.netLabel, @"Q1.DRV");

    // Applying a fixed recipe alone does not clear the fault.
    BMRecipe *fixed = [BMRecipeLibrary defaultRecipe];
    fixed.pullbackPct = 35.0;
    [e applyRecipe:fixed];
    XCTAssertEqual(e.state, BMMachineStateFault);
    XCTAssertEqualObjects([e interlockReason], @"Wire not severed · adjust pull-back");
    XCTAssertFalse([e beginBond]);

    // Clearing the fault and re-bonding closes the net.
    [e clearFault];
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 2ND BOND · Q1.DRV");
    XCTAssertTrue([e beginBond]);
    XCTAssertEqual(e.state, BMMachineStateSecondBond);
    BMTestAdvance(e, 0.6);
    XCTAssertFalse(e.bonding);
    XCTAssertTrue(net.closed);
    XCTAssertEqual(net.bonds.count, 3, @"The two earlier bonds are kept alongside the successful retry");
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqual(e.selectedNetIndex, 1);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · Q1.RO");
    XCTAssertNotNil(BMLogContaining(s.log, @"Net closed · "));
}

- (void)testHighPullbackReducesStrength {
    BMRecipe *r35 = [BMRecipeLibrary defaultRecipe];
    r35.pullbackPct = 35.0;
    BMRecipe *r90 = [BMRecipeLibrary defaultRecipe];
    r90.pullbackPct = 90.0;
    BMRecipe *r80 = [BMRecipeLibrary defaultRecipe];
    r80.pullbackPct = 80.0;

    BMSimulationEngine *a = BMTestEngineWithClosedNets(@"SQ-01", r35, 1);
    BMSimulationEngine *b = BMTestEngineWithClosedNets(@"SQ-01", r90, 1);
    BMSimulationEngine *c = BMTestEngineWithClosedNets(@"SQ-01", r80, 1);
    XCTAssertTrue(a.session.sample.nets[0].closed);
    XCTAssertTrue(b.session.sample.nets[0].closed);
    XCTAssertTrue(c.session.sample.nets[0].closed);

    BMBond *secondA = a.session.sample.nets[0].bonds.lastObject;
    BMBond *secondB = b.session.sample.nets[0].bonds.lastObject;
    BMBond *secondC = c.session.sample.nets[0].bonds.lastObject;
    XCTAssertEqualWithAccuracy(secondA.quality, secondB.quality, 1e-9, @"Same RNG sequence, same quality");
    XCTAssertEqualWithAccuracy(secondB.strengthGF, secondA.strengthGF * 0.85, 1e-9);
    XCTAssertEqualWithAccuracy(secondC.strengthGF, secondA.strengthGF, 1e-9, @"80%% is not above the threshold");
    // The first bond is unaffected.
    BMBond *firstA = a.session.sample.nets[0].bonds.firstObject;
    BMBond *firstB = b.session.sample.nets[0].bonds.firstObject;
    XCTAssertEqualWithAccuracy(firstA.strengthGF, firstB.strengthGF, 1e-9);
}

#pragma mark - Pull test, resistance, ultrasonic test

- (void)testPullTestModesAndVerdicts {
    // Wire break, pass.
    BMSimulationEngine *e = BMTestEngineWithClosedNets(@"SQ-01", nil, 3);
    BMBond *bond = e.session.bonds[0];
    XCTAssertFalse(bond.pulled);
    CGFloat original = bond.strengthGF;
    BMBond *pulled = [e pullTestBond:bond];
    XCTAssertEqual(pulled, bond);
    XCTAssertTrue(bond.pulled);
    XCTAssertEqual(bond.breakMode, BMBreakModeWire);
    XCTAssertGreaterThanOrEqual(bond.strengthGF, original * 0.96 - 1e-9);
    XCTAssertLessThanOrEqual(bond.strengthGF, original * 1.04 + 1e-9);
    XCTAssertEqualObjects([bond breakModeText], @"Wire break");
    XCTAssertFalse(e.session.sample.nets[bond.netIndex].damaged);
    XCTAssertTrue(e.session.sample.nets[bond.netIndex].closed);
    XCTAssertEqual(e.state, BMMachineStateReady);
    BMLogEntry *log = e.session.log.lastObject;
    NSString *expectedPullLog = [NSString stringWithFormat:@"Pull test · %.1f gf · Wire break · pass", bond.strengthGF];
    XCTAssertEqualObjects(log.message, expectedPullLog);
    XCTAssertEqualObjects(log.netLabel, @"Q1.DRV");
    XCTAssertEqual(log.kind, BMLogKindInfo);

    // Pulling an already pulled bond is a no-op.
    CGFloat measured = bond.strengthGF;
    NSInteger logs = (NSInteger)e.session.log.count;
    BMBond *again = [e pullTestBond:bond];
    XCTAssertEqual(again, bond);
    XCTAssertEqualWithAccuracy(bond.strengthGF, measured, 1e-12);
    XCTAssertEqual(e.session.log.count, logs);
    XCTAssertNil([e pullTestBond:(BMBond *)nil]);

    // Heel break, pass.
    BMSimulationEngine *heelE = BMTestEngineWithClosedNets(@"SQ-01", nil, 1);
    BMBond *heel = heelE.session.bonds[0];
    heel.quality = 55.0;
    heel.strengthGF = 7.5;
    heel.damage = 0.1;
    [heelE pullTestBond:heel];
    XCTAssertEqual(heel.breakMode, BMBreakModeHeel);
    XCTAssertTrue([heelE.session.log.lastObject.message hasSuffix:@"· Heel break · pass"]);
    XCTAssertFalse(heelE.session.sample.nets[0].damaged);
    XCTAssertTrue(heelE.session.sample.nets[0].closed);
    XCTAssertEqual(heelE.state, BMMachineStateReady);

    // Bond lift, marginal (3.0–5.0 gf) → fault and damaged net.
    BMSimulationEngine *liftE = BMTestEngineWithClosedNets(@"SQ-01", nil, 1);
    BMBond *lift = liftE.session.bonds[0];
    lift.quality = 40.0;
    lift.damage = 0.2;
    lift.strengthGF = 4.0;
    [liftE pullTestBond:lift];
    XCTAssertEqual(lift.breakMode, BMBreakModeLift);
    XCTAssertGreaterThanOrEqual(lift.strengthGF, 3.84);
    XCTAssertLessThanOrEqual(lift.strengthGF, 4.16);
    XCTAssertTrue([liftE.session.log.lastObject.message hasSuffix:@"· Bond lift · marginal"]);
    XCTAssertTrue(liftE.session.sample.nets[0].damaged);
    XCTAssertFalse(liftE.session.sample.nets[0].closed);
    XCTAssertTrue((liftE.faults & BMFaultCodeBond) != 0);
    XCTAssertEqual(liftE.state, BMMachineStateFault);
    XCTAssertEqualObjects(liftE.hintMessage, @"Bond fault · inspect pad and retry");

    // Pad crater, fail (< 3.0 gf).
    BMSimulationEngine *craterE = BMTestEngineWithClosedNets(@"SQ-01", nil, 1);
    BMBond *crater = craterE.session.bonds[0];
    crater.quality = 80.0;
    crater.damage = 0.9;
    crater.strengthGF = 2.5;
    [craterE pullTestBond:crater];
    XCTAssertEqual(crater.breakMode, BMBreakModeCrater);
    XCTAssertTrue([craterE.session.log.lastObject.message hasSuffix:@"· Pad crater · fail"]);
    XCTAssertTrue(craterE.session.sample.nets[0].damaged);
    XCTAssertFalse(craterE.session.sample.nets[0].closed);
    XCTAssertEqual(craterE.state, BMMachineStateFault);
    XCTAssertTrue((craterE.faults & BMFaultCodeBond) != 0);

    // Verdict boundaries: 5.0 gf passes, 3.0 gf is marginal.
    BMSimulationEngine *v = BMTestEngineWithClosedNets(@"SQ-01", nil, 1);
    BMBond *b1 = v.session.bonds[0];
    b1.strengthGF = 5.0 / 0.96; // minimum measured value = 5.0
    [v pullTestBond:b1];
    XCTAssertGreaterThanOrEqual(b1.strengthGF, 5.0);
    XCTAssertTrue([v.session.log.lastObject.message hasSuffix:@"· pass"]);
    BMSimulationEngine *v2 = BMTestEngineWithClosedNets(@"SQ-01", nil, 1);
    BMBond *b2 = v2.session.bonds[0];
    b2.strengthGF = 2.5; // measured ≤ 2.6 → fail
    [v2 pullTestBond:b2];
    XCTAssertTrue([v2.session.log.lastObject.message hasSuffix:@"· fail"]);
}

- (void)testMeasureResistance {
    BMSimulationEngine *e = BMTestEngineWithClosedNets(@"SQ-01", nil, 3);
    BMSession *s = e.session;
    XCTAssertEqualWithAccuracy(e.resistanceMeasureProgress, 0.0, 1e-9);
    [e measureResistance];
    XCTAssertEqualWithAccuracy(e.resistanceMeasureProgress, 0.001, 1e-9);
    BMTestAdvance(e, 0.5);
    XCTAssertNil(BMLogContaining(s.log, @"4-wire resistance"));
    XCTAssertGreaterThan(e.resistanceMeasureProgress, 0.4);
    BMTestAdvance(e, 0.6);
    XCTAssertEqualWithAccuracy(e.resistanceMeasureProgress, 0.0, 1e-9);
    BMLogEntry *log = BMLogContaining(s.log, @"4-wire resistance");
    XCTAssertNotNil(log);
    XCTAssertEqual(log.kind, BMLogKindInfo);
    NSString *expectedResLog = [NSString stringWithFormat:@"4-wire resistance · %.1f mΩ · 3 nets continuous", s.totalResistanceMOhm];
    XCTAssertEqualObjects(log.message, expectedResLog);

    // A second measurement logs again.
    [e measureResistance];
    BMTestAdvance(e, 1.1);
    XCTAssertEqual(BMLogsWithPrefix(s.log, @"4-wire resistance").count, 2);

    // Refused while no sample is loaded or while bonding.
    BMSimulationEngine *idle = [[BMSimulationEngine alloc] initWithSession:BMFreshSession()];
    [idle measureResistance];
    XCTAssertEqualWithAccuracy(idle.resistanceMeasureProgress, 0.0, 1e-9);
    XCTAssertTrue([e beginBond]);
    [e measureResistance];
    XCTAssertEqualWithAccuracy(e.resistanceMeasureProgress, 0.0, 1e-9);
    [e abortBond];
}

- (void)testRunUltrasonicTest {
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:BMFreshSession()];
    [e runUltrasonicTest];
    XCTAssertEqualWithAccuracy(e.ultrasonicTestProgress, 0.0, 1e-9);
    XCTAssertFalse(e.pllLocked);

    [e powerKey];
    [e runUltrasonicTest];
    XCTAssertEqualWithAccuracy(e.ultrasonicTestProgress, 0.001, 1e-9);
    XCTAssertTrue(e.pllLocked);
    XCTAssertEqualObjects(e.session.log.lastObject.message, @"U/S test · PLL locked · 62.5 kHz");
    XCTAssertEqual(e.session.log.lastObject.kind, BMLogKindInfo);
    BMTestAdvance(e, 0.1);
    XCTAssertGreaterThan(e.ultrasonicTestProgress, 0.3);
    BMTestAdvance(e, 0.2);
    XCTAssertEqualWithAccuracy(e.ultrasonicTestProgress, 0.0, 1e-9);
    XCTAssertEqual(BMLogsWithPrefix(e.session.log, @"U/S test").count, 1);

    // Refused during a bond and during E-stop.
    BMSimulationEngine *ready = BMTestEngineReady(@"SQ-01");
    XCTAssertTrue([ready beginBond]);
    [ready runUltrasonicTest];
    XCTAssertEqualWithAccuracy(ready.ultrasonicTestProgress, 0.0, 1e-9);
    XCTAssertEqual(BMLogsWithPrefix(ready.session.log, @"U/S test").count, 0);
    [ready abortBond];
    [ready emergencyStop];
    [ready runUltrasonicTest];
    XCTAssertEqual(BMLogsWithPrefix(ready.session.log, @"U/S test").count, 0);
}

#pragma mark - Emergency stop

- (void)testEmergencyStopAndReset {
    BMSimulationEngine *e = BMTestEngineReady(@"SQ-01");
    BMSession *s = e.session;
    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 0.2);
    XCTAssertTrue(e.ultrasonicOn);

    [e emergencyStop];
    XCTAssertTrue(e.estop);
    XCTAssertFalse(e.powerOn);
    XCTAssertFalse(e.vacuumOn);
    XCTAssertFalse(e.heaterOn);
    XCTAssertFalse(e.lampOn);
    XCTAssertFalse(e.bonding);
    XCTAssertFalse(e.ultrasonicOn);
    XCTAssertEqualWithAccuracy(e.toolZ, 1.0, 1e-9);
    XCTAssertTrue((e.faults & BMFaultCodeEmergency) != 0);
    XCTAssertEqual(e.state, BMMachineStateEmergencyStop);
    XCTAssertEqualObjects([e stateText], @"E-STOP");
    XCTAssertEqualObjects(e.statusMessage, @"EMERGENCY STOP");
    XCTAssertEqualObjects(e.hintMessage, @"Release E-stop and reset the machine");
    XCTAssertEqualObjects(s.log.lastObject.message, @"EMERGENCY STOP · outputs disabled");
    XCTAssertEqual(s.log.lastObject.kind, BMLogKindFault);
    XCTAssertEqual(s.bonds.count, 0);

    // Everything is locked out while the E-stop is engaged.
    NSInteger logs = (NSInteger)s.log.count;
    [e powerKey];
    [e toggleVacuum];
    [e toggleHeater];
    [e toggleLamp];
    [e runUltrasonicTest];
    [e clearFault];
    XCTAssertFalse([e loadSample:[BMSampleLibrary cryostatSample]]);
    XCTAssertFalse([e beginBond]);
    XCTAssertEqualObjects(s.log.lastObject.message, @"Interlock · Emergency stop engaged");
    XCTAssertEqual(s.log.count, logs + 1, @"Only the refused beginBond logs an entry");
    XCTAssertFalse(e.powerOn);
    XCTAssertEqual(e.state, BMMachineStateEmergencyStop);
    [e advanceBy:0.5];
    XCTAssertEqual(e.state, BMMachineStateEmergencyStop);
    XCTAssertTrue(e.estop);

    // Reset clears the emergency and bond fault bits and leaves the machine powered off.
    e.faults |= BMFaultCodeBond;
    [e resetEmergencyStop];
    XCTAssertFalse(e.estop);
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertFalse(e.powerOn);
    XCTAssertEqual(e.state, BMMachineStateOff);
    XCTAssertEqualObjects(e.statusMessage, @"POWER OFF");
    XCTAssertEqualObjects(e.hintMessage, @"Turn the power key to start");
    XCTAssertEqualObjects(s.log.lastObject.message, @"E-stop reset · power off");
    XCTAssertEqual(s.log.lastObject.kind, BMLogKindInfo);

    // Resetting again is a no-op.
    logs = (NSInteger)s.log.count;
    [e resetEmergencyStop];
    XCTAssertEqual(s.log.count, logs);

    // The machine can be powered and used again.
    [e powerKey];
    BMTestAdvance(e, 1.3);
    XCTAssertEqual(e.state, BMMachineStateIdle);
    XCTAssertTrue(e.pllLocked);
    [e toggleVacuum];
    BMTestAdvance(e, 5.0);
    XCTAssertTrue([e loadSample:[BMSampleLibrary demoSample]]);
    BMAdvanceToReady(e);
    XCTAssertEqual(e.state, BMMachineStateReady);
}

#pragma mark - Selection and recipes

- (void)testSelectNetAndSelectPad {
    BMSimulationEngine *e = BMTestEngineReady(@"SQ-01");
    BMSession *s = e.session;
    XCTAssertEqual(e.selectedNetIndex, 0);

    [e selectNetAtIndex:1];
    XCTAssertEqual(e.selectedNetIndex, 1);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · Q1.RO");
    XCTAssertEqual([e currentTargetPad], s.sample.nets[1].chipPad);
    XCTAssertEqualWithAccuracy(e.toolTargetMM.x, s.sample.nets[1].chipPad.stagePoint.x, 1e-9);

    // Out-of-range selections are ignored.
    [e selectNetAtIndex:-1];
    [e selectNetAtIndex:12];
    [e selectNetAtIndex:500];
    XCTAssertEqual(e.selectedNetIndex, 1);

    // A partly bonded net resumes at the next bond.
    XCTAssertTrue(BMTestRunBond(e)); // bond 1 of net 1
    BMTestAdvance(e, 0.45);
    XCTAssertEqual(e.currentOrdinal, 1);
    [e selectNetAtIndex:2];
    XCTAssertEqual(e.selectedNetIndex, 2);
    XCTAssertEqual(e.currentOrdinal, 0);
    [e selectNetAtIndex:1];
    XCTAssertEqual(e.selectedNetIndex, 1);
    XCTAssertEqual(e.currentOrdinal, 1);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 2ND BOND · Q1.RO");
    XCTAssertEqual([e currentTargetPad], s.sample.nets[1].linePad);

    // Selection is ignored while bonding.
    XCTAssertTrue([e beginBond]);
    [e selectNetAtIndex:5];
    XCTAssertEqual(e.selectedNetIndex, 1);
    [e abortBond];

    // selectPad.
    XCTAssertFalse([e selectPad:(BMPad *)nil]);
    BMPad *pad = s.sample.nets[4].linePad;
    XCTAssertTrue([e selectPad:pad]);
    XCTAssertEqual(e.selectedNetIndex, 4);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · Q2.RO");

    // A pad with an out-of-range net index still reports success but leaves the selection alone.
    BMPad *stray = [[BMPad alloc] init];
    stray.netIndex = 99;
    XCTAssertTrue([e selectPad:stray]);
    XCTAssertEqual(e.selectedNetIndex, 4);

    // Refused while bonding or when no sample is loaded.
    XCTAssertTrue([e beginBond]);
    XCTAssertFalse([e selectPad:s.sample.nets[6].chipPad]);
    XCTAssertEqual(e.selectedNetIndex, 4);
    [e abortBond];

    BMSimulationEngine *idle = [[BMSimulationEngine alloc] initWithSession:BMFreshSession()];
    [idle selectNetAtIndex:3];
    XCTAssertEqual(idle.selectedNetIndex, 0);
    XCTAssertFalse([idle selectPad:pad]);
    XCTAssertEqual(idle.selectedNetIndex, 0);

    // Closed nets reset the ordinal to 0.
    [e selectNetAtIndex:4];
    XCTAssertTrue(BMTestCloseCurrentNet(e));
    XCTAssertEqual(e.selectedNetIndex, 0, @"Advances to the first open net, which is still net 0");
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · Q1.DRV");
    [e selectNetAtIndex:4];
    XCTAssertEqual(e.selectedNetIndex, 4);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqualObjects([e interlockReason], @"Net already closed");

    // Stitch recipes resume on the stitch pad.
    BMRecipe *st = [BMRecipeLibrary defaultRecipe];
    st.stitchEnabled = YES;
    st.stitchMode = @"1-2-2";
    BMSimulationEngine *es = BMTestEngineReadyWithRecipe(@"SQ-01", st);
    XCTAssertTrue(BMTestRunBond(es));
    BMTestAdvance(es, 0.45);
    [es selectNetAtIndex:3];
    XCTAssertEqual(es.selectedNetIndex, 3);
    XCTAssertEqual(es.currentOrdinal, 0);
    [es selectNetAtIndex:0];
    XCTAssertEqual(es.currentOrdinal, 1);
    XCTAssertEqualObjects(es.statusMessage, @"READY · STITCH · Q1.DRV");
    XCTAssertEqualObjects(es.hintMessage, @"Hold the bond lever (Space) over Q1.DRV");
    XCTAssertEqual([es currentTargetPad], es.session.sample.nets[0].stitchPad);
    XCTAssertEqualWithAccuracy(es.toolTargetMM.x, es.session.sample.nets[0].stitchPad.stagePoint.x, 1e-9);
}

- (void)testApplyRecipe {
    BMSimulationEngine *e = BMTestEngineReady(@"SQ-01");
    BMSession *s = e.session;
    BMRecipe *original = s.recipe;

    [e applyRecipe:(BMRecipe *)nil];
    XCTAssertEqual(s.recipe, original);
    NSInteger logs = (NSInteger)s.log.count;

    // Out-of-range values are clamped and the recipe is copied.
    BMRecipe *r = [BMRecipeLibrary defaultRecipe];
    r.identifier = @"CUSTOM-CLAMP";
    r.power1 = 5.0;
    r.power2 = -1.0;
    r.time1 = 1.0;
    r.time2 = 999.0;
    r.force1 = 1.0;
    r.force2 = 999.0;
    r.stageTempC = 140.0;
    r.wireDiameterUM = 30.0;
    r.tailMil = 7.0;
    r.highPower = NO;
    [e applyRecipe:r];
    XCTAssertNotEqual(s.recipe, r, @"applyRecipe stores a copy");
    XCTAssertEqualObjects(s.recipe.identifier, @"CUSTOM-CLAMP");
    XCTAssertEqualWithAccuracy(s.recipe.power1, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(s.recipe.power2, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(s.recipe.time1, 10.0, 1e-9);
    XCTAssertEqualWithAccuracy(s.recipe.time2, 400.0, 1e-9);
    XCTAssertEqualWithAccuracy(s.recipe.force1, 15.0, 1e-9);
    XCTAssertEqualWithAccuracy(s.recipe.force2, 150.0, 1e-9);
    // Mutating the caller's recipe afterwards has no effect.
    r.stageTempC = 30.0;
    XCTAssertEqualWithAccuracy(s.recipe.stageTempC, 140.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.stageTempSet, 140.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.wireTailMil, 7.0, 1e-9);
    XCTAssertTrue(e.heaterOn);
    XCTAssertEqual(e.state, BMMachineStateHeating, @"Setpoint moved more than 5 °C from the stage temperature");
    XCTAssertEqual(s.log.count, logs + 1);
    XCTAssertEqualObjects(s.log.lastObject.message, @"Recipe applied · CUSTOM-CLAMP · Al 30.0 µm");
    XCTAssertEqual(s.log.lastObject.kind, BMLogKindInfo);
    XCTAssertEqualObjects(e.statusMessage, @"HEATING");

    // Once stabilized, re-applying the same recipe keeps the machine Ready.
    BMAdvanceToReady(e);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertGreaterThanOrEqual(e.stageTempActual, 135.0);
    XCTAssertLessThanOrEqual(e.stageTempActual, 140.0);
    BMRecipe *same = [s.recipe copy];
    [e applyRecipe:same];
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · Q1.DRV");

    // applyRecipe is ignored while bonding.
    XCTAssertTrue([e beginBond]);
    BMRecipe *during = [BMRecipeLibrary recipeWithIdentifier:@"AL-50-PWR"];
    [e applyRecipe:during];
    XCTAssertEqualObjects(s.recipe.identifier, @"CUSTOM-CLAMP");
    XCTAssertEqualWithAccuracy(e.stageTempSet, 140.0, 1e-9);
    [e abortBond];

    // Without a loaded sample the recipe is still stored and logged, but the heater stays off.
    BMSimulationEngine *idle = [[BMSimulationEngine alloc] initWithSession:BMFreshSession()];
    BMRecipe *idleRecipe = [BMRecipeLibrary recipeWithIdentifier:@"AU-25-GOLD"];
    [idle applyRecipe:idleRecipe];
    XCTAssertEqualObjects(idle.session.recipe.identifier, @"AU-25-GOLD");
    XCTAssertEqualWithAccuracy(idle.stageTempSet, 150.0, 1e-9);
    XCTAssertEqualWithAccuracy(idle.wireTailMil, 6.0, 1e-9);
    XCTAssertFalse(idle.heaterOn);
    XCTAssertEqual(idle.state, BMMachineStateOff);
    XCTAssertEqualObjects(idle.session.log.lastObject.message, @"Recipe applied · AU-25-GOLD · Au 25.0 µm");
    XCTAssertEqualWithAccuracy(idle.predictedQuality, [BMBondPhysics predictedQualityForRecipe:idle.session.recipe sample:idle.session.sample], 1e-9);
}

#pragma mark - Cryostat

- (void)testCryostatGateRefusals {
    // Non-superconducting die: refused with an explanatory log.
    BMSimulationEngine *ph = BMTestEngineWithClosedNets(@"PH-05", nil, 10);
    XCTAssertTrue([ph allNetsClosed]);
    XCTAssertGreaterThanOrEqual(ph.session.yieldPercent, 90.0);
    NSInteger logs = (NSInteger)ph.session.log.count;
    XCTAssertFalse([ph startCooldown]);
    XCTAssertFalse(ph.cryostatRunning);
    XCTAssertEqual(ph.state, BMMachineStateReady);
    XCTAssertEqual(ph.session.log.count, logs + 1);
    XCTAssertEqualObjects(ph.session.log.lastObject.message, @"Sample is not a superconducting device · cryostat disabled");
    XCTAssertEqual(ph.session.log.lastObject.kind, BMLogKindInfo);
    // fastCool also refuses to start.
    [ph fastCool];
    XCTAssertFalse(ph.cryostatRunning);
    XCTAssertFalse(ph.cryostatAtBase);
    XCTAssertEqual(ph.state, BMMachineStateReady);
    XCTAssertEqual(BMLogsWithPrefix(ph.session.log, @"Cryostat cooldown started").count, 0);

    // Yield below 90 %: refused silently.
    BMSimulationEngine *lowYield = BMTestEngineWithClosedNets(@"SQ-01", nil, 12);
    XCTAssertTrue([lowYield allNetsClosed]);
    for (NSInteger i = 0; i < 3; i++) lowYield.session.bonds[i].grade = BMBondGradeB;
    XCTAssertLessThan(lowYield.session.yieldPercent, 90.0);
    logs = (NSInteger)lowYield.session.log.count;
    XCTAssertFalse([lowYield startCooldown]);
    XCTAssertEqual(lowYield.session.log.count, logs);
    XCTAssertFalse(lowYield.cryostatRunning);
    XCTAssertEqual(lowYield.state, BMMachineStateReady);

    // Not all nets closed.
    BMSimulationEngine *open = BMTestEngineReady(@"SQ-01");
    logs = (NSInteger)open.session.log.count;
    XCTAssertFalse([open startCooldown]);
    XCTAssertEqual(open.session.log.count, logs);
    XCTAssertFalse(open.cryostatRunning);

    // Bonding in progress.
    BMSimulationEngine *ok = BMTestEngineWithClosedNets(@"SQ-01", nil, 12);
    ok.bonding = YES;
    XCTAssertFalse([ok startCooldown]);
    ok.bonding = NO;

    // Fault, E-stop, power off, not loaded.
    ok.faults = BMFaultCodeBond;
    XCTAssertFalse([ok startCooldown]);
    ok.faults = BMFaultCodeNone;
    ok.powerOn = NO;
    XCTAssertFalse([ok startCooldown]);
    ok.powerOn = YES;
    ok.estop = YES;
    XCTAssertFalse([ok startCooldown]);
    ok.estop = NO;
    ok.sampleLoaded = NO;
    XCTAssertFalse([ok startCooldown]);
    ok.sampleLoaded = YES;
    ok.state = BMMachineStateFault;
    XCTAssertFalse([ok startCooldown]);
    ok.state = BMMachineStateReady;

    // All conditions satisfied → cooldown starts.
    XCTAssertTrue([ok startCooldown]);
    XCTAssertTrue(ok.cryostatRunning);
    XCTAssertEqual(ok.state, BMMachineStateCooling);
    XCTAssertEqualObjects(ok.session.log.lastObject.message, @"Cryostat cooldown started · 300 K → base");
    XCTAssertEqualObjects(ok.statusMessage, @"COOLING");
    XCTAssertEqualObjects(ok.hintMessage, @"Cryostat ramping · 300.00 K");
    XCTAssertEqualObjects([ok stateText], @"COOLING");
    // A second start while cooling is refused.
    XCTAssertFalse([ok startCooldown]);

    // The gate opens for a closed superconducting MK-02 lot as well.
    BMSimulationEngine *mk = BMTestEngineWithClosedNets(@"MK-02", nil, 16);
    XCTAssertTrue([mk startCooldown]);
}

- (void)testCooldownCurveAndCompletionForMK02 {
    BMSimulationEngine *e = BMTestEngineWithClosedNets(@"MK-02", nil, 16);
    BMSession *s = e.session;
    XCTAssertTrue([e startCooldown]);
    XCTAssertEqual(e.state, BMMachineStateCooling);
    XCTAssertTrue(e.cryostatRunning);
    XCTAssertFalse(e.cryostatAtBase);
    XCTAssertEqualWithAccuracy(e.cryostatProgress, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 300.0, 1e-9);
    XCTAssertEqual(e.cryostatRTemperatures.count, 0);
    XCTAssertEqual(e.cryostatRValues.count, 0);
    XCTAssertEqual(e.experimentX.count, 0);
    XCTAssertFalse(e.experimentComplete);
    XCTAssertEqualObjects(e.experimentStatus, @"Cooling");

    // 8-second piecewise ramp: 300 → 77 (0–20 %), 77 → 4.2 (20–45 %), 4.2 → 0.8 (45–70 %), 0.8 → base (70–100 %).
    [e advanceBy:0.8]; // p = 0.10
    XCTAssertEqualWithAccuracy(e.cryostatProgress, 0.10, 1e-9);
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 188.5, 1e-6);
    XCTAssertEqualObjects(e.hintMessage, @"Cryostat ramping · 188.50 K");

    [e advanceBy:0.8]; // p = 0.20
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 77.0, 1e-6);

    [e advanceBy:0.8]; // p = 0.30
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 47.88, 1e-6);

    [e advanceBy:0.8]; // p = 0.40
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 18.76, 1e-6);

    [e advanceBy:0.4]; // p = 0.45
    XCTAssertEqualWithAccuracy(e.cryostatProgress, 0.45, 1e-9);
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 4.2, 1e-6);

    [e advanceBy:0.8]; // p = 0.55
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 2.84, 1e-6);

    [e advanceBy:0.8]; // p = 0.65
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 1.48, 1e-6);

    [e advanceBy:0.4]; // p = 0.70
    XCTAssertEqualWithAccuracy(e.cryostatProgress, 0.70, 1e-9);
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 0.8, 1e-6);

    [e advanceBy:0.8]; // p = 0.80
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 0.8 + (0.1 - 0.8) * (0.10 / 0.30), 1e-6);

    [e advanceBy:0.8]; // p = 0.90
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 0.8 + (0.1 - 0.8) * (0.20 / 0.30), 1e-6);
    XCTAssertTrue(e.cryostatRunning);
    XCTAssertEqual(e.cryostatRTemperatures.count, 0, @"Data is generated only at base temperature");

    // Final step completes the ramp.
    [e advanceBy:0.8]; // p = 1.0
    XCTAssertEqualWithAccuracy(e.cryostatProgress, 1.0, 1e-9);
    XCTAssertFalse(e.cryostatRunning);
    XCTAssertTrue(e.cryostatAtBase);
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 0.1, 1e-9);
    XCTAssertEqual(e.state, BMMachineStateMeasuring);
    XCTAssertEqualObjects([e stateText], @"MEASURING");
    XCTAssertEqualObjects(e.statusMessage, @"BASE TEMPERATURE");
    XCTAssertEqualObjects(e.hintMessage, @"Experiment complete · review results");

    // R(T) curve: 96 log-spaced points from 10 mK to 300 K, low at base and rising to Rn.
    XCTAssertEqual(e.cryostatRTemperatures.count, 96);
    XCTAssertEqual(e.cryostatRValues.count, 96);
    XCTAssertEqualWithAccuracy(e.cryostatRTemperatures.firstObject.doubleValue, 0.01, 1e-9);
    XCTAssertEqualWithAccuracy(e.cryostatRTemperatures.lastObject.doubleValue, 300.0, 1e-6);
    XCTAssertEqualWithAccuracy(e.cryostatRValues.firstObject.doubleValue, 1.0e-5, 1e-4);
    XCTAssertEqualWithAccuracy(e.cryostatRValues.lastObject.doubleValue, 0.14501, 1e-4);
    for (NSUInteger i = 1; i < e.cryostatRValues.count; i++) {
        XCTAssertGreaterThanOrEqual(e.cryostatRValues[i].doubleValue, e.cryostatRValues[i - 1].doubleValue - 1e-12,
                                    @"R(T) rises monotonically with temperature at index %lu", (unsigned long)i);
    }

    // MK-02 experiment data: 80 points of resonance shift vs optical power.
    XCTAssertEqual(e.experimentX.count, 80);
    XCTAssertEqual(e.experimentY.count, 80);
    XCTAssertEqual(e.experimentY2.count, 80);
    XCTAssertEqualWithAccuracy(e.experimentX.firstObject.doubleValue, 0.1, 1e-9);
    XCTAssertEqualWithAccuracy(e.experimentX.lastObject.doubleValue, 100.0, 1e-6);
    XCTAssertEqualWithAccuracy(e.experimentY.firstObject.doubleValue, -2.4e-4 * sqrt(0.1 / 12.0) / (1.0 + 0.10 * (0.1 / 100.0)), 1e-12);
    XCTAssertEqualWithAccuracy(e.experimentY2.lastObject.doubleValue, e.experimentY.lastObject.doubleValue * 0.42, 1e-12);
    XCTAssertTrue(e.experimentComplete);
    XCTAssertEqualObjects(e.experimentTitle, @"Resonance shift vs optical power");
    XCTAssertEqualObjects(e.experimentXUnit, @"nW");
    XCTAssertEqualObjects(e.experimentYUnit, @"Δf/f");
    XCTAssertEqualWithAccuracy(e.experimentResult, -2.4e-4, 1e-12);
    XCTAssertEqualObjects(e.experimentResultText, @"Δf/f = −2.4 × 10⁻⁴ at 12 nW · η = 0.62 · 1550 nm");
    XCTAssertEqualObjects(e.experimentStatus, @"Illumination on · 1550 nm · 12 nW");

    // Base-temperature logs are appended exactly once.
    NSArray<BMLogEntry *> *baseLogs = BMLogsWithPrefix(s.log, @"Base temperature reached · ");
    XCTAssertEqual(baseLogs.count, 1);
    XCTAssertEqualObjects(baseLogs.firstObject.message, @"Base temperature reached · 100 mK · R(10 mK) 10.00 µΩ");
    XCTAssertEqual(baseLogs.firstObject.kind, BMLogKindExperiment);
    NSArray<BMLogEntry *> *resultLogs = BMLogsWithPrefix(s.log, @"Δf/f = −2.4");
    XCTAssertEqual(resultLogs.count, 1);
    XCTAssertEqual(resultLogs.firstObject.kind, BMLogKindExperiment);

    // Extra time at base does not duplicate logs.
    BMTestAdvance(e, 1.0);
    XCTAssertEqual(BMLogsWithPrefix(s.log, @"Base temperature reached").count, 1);
    XCTAssertEqual(e.state, BMMachineStateMeasuring);
}

- (void)testCooldownCurveForSQ01AndSN03 {
    // SQ-01 → 10 mK base, resonator transmission experiment with 180 points.
    BMSimulationEngine *sq = BMTestEngineWithClosedNets(@"SQ-01", nil, 12);
    XCTAssertTrue([sq startCooldown]);
    BMTestAdvance(sq, 8.1);
    XCTAssertTrue(sq.cryostatAtBase);
    XCTAssertEqualWithAccuracy(sq.cryostatTemperatureK, 0.010, 1e-9);
    XCTAssertEqual(sq.experimentX.count, 180);
    XCTAssertEqual(sq.experimentY.count, 180);
    XCTAssertEqual(sq.experimentY2.count, 180);
    XCTAssertEqualWithAccuracy(sq.experimentX.firstObject.doubleValue, 6.0, 1e-9);
    XCTAssertEqualWithAccuracy(sq.experimentX.lastObject.doubleValue, 7.0, 1e-9);
    // The dip sits at f0 = 6.72 GHz (index 128.9 → nearest sample 129).
    XCTAssertEqualWithAccuracy(sq.experimentX[129].doubleValue, 6.0 + 129.0 / 179.0, 1e-9);
    XCTAssertEqualWithAccuracy(sq.experimentX[130].doubleValue, 6.0 + 130.0 / 179.0, 1e-9);
    XCTAssertLessThan(sq.experimentY[129].doubleValue, 0.20);
    XCTAssertLessThan(sq.experimentY2[129].doubleValue, 0.35);
    XCTAssertGreaterThan(sq.experimentY.firstObject.doubleValue, 0.9999);
    XCTAssertLessThan(sq.experimentY.firstObject.doubleValue, 1.0001);
    XCTAssertGreaterThan(sq.experimentY2.firstObject.doubleValue, 0.9999);
    XCTAssertLessThan(sq.experimentY2.firstObject.doubleValue, 1.0001);
    // Illumination shifts the dip toward higher frequency: y2 is higher on the left shoulder and lower on the right.
    XCTAssertGreaterThan(sq.experimentY2[127].doubleValue, sq.experimentY[127].doubleValue);
    XCTAssertLessThan(sq.experimentY2[131].doubleValue, sq.experimentY[131].doubleValue);
    XCTAssertTrue(sq.experimentComplete);
    XCTAssertEqualObjects(sq.experimentTitle, @"Resonator transmission |S21|");
    XCTAssertEqualObjects(sq.experimentXUnit, @"GHz");
    XCTAssertEqualObjects(sq.experimentYUnit, @"norm.");
    XCTAssertEqualWithAccuracy(sq.experimentResult, 12400.0, 1e-9);
    XCTAssertEqualObjects(sq.experimentResultText, @"Q = 1.24 × 10⁴ · f₀ = 6.720 GHz · +1.8 MHz shift under 1550 nm");
    XCTAssertEqualObjects(sq.experimentStatus, @"Illumination on · 1550 nm · 12 nW");
    XCTAssertEqualObjects(BMLogsWithPrefix(sq.session.log, @"Base temperature reached").firstObject.message,
                          @"Base temperature reached · 10 mK · R(10 mK) 10.00 µΩ");

    // SN-03 → 1.5 K base, count rate vs bias current with 90 points and no second trace.
    BMSimulationEngine *sn = BMTestEngineWithClosedNets(@"SN-03", nil, 8);
    XCTAssertTrue([sn startCooldown]);
    BMTestAdvance(sn, 8.1);
    XCTAssertTrue(sn.cryostatAtBase);
    XCTAssertEqualWithAccuracy(sn.cryostatTemperatureK, 1.5, 1e-9);
    XCTAssertEqual(sn.experimentX.count, 90);
    XCTAssertEqual(sn.experimentY.count, 90);
    XCTAssertEqual(sn.experimentY2.count, 0);
    XCTAssertEqualWithAccuracy(sn.experimentX.firstObject.doubleValue, 2.0, 1e-9);
    XCTAssertEqualWithAccuracy(sn.experimentX.lastObject.doubleValue, 12.0, 1e-9);
    XCTAssertTrue(sn.experimentComplete);
    XCTAssertEqualObjects(sn.experimentTitle, @"Count rate vs bias current");
    XCTAssertEqualObjects(sn.experimentXUnit, @"µA");
    XCTAssertEqualObjects(sn.experimentYUnit, @"kcps");
    XCTAssertEqualWithAccuracy(sn.experimentResult, 820.0, 1e-9);
    XCTAssertEqualObjects(sn.experimentResultText, @"Plateau 820 kcps · QE 0.71 at 1550 nm · 1.5 K");
    XCTAssertEqualObjects(sn.experimentStatus, @"Illumination on · 1550 nm · single-photon regime");
    XCTAssertEqualObjects(BMLogsWithPrefix(sn.session.log, @"Base temperature reached").firstObject.message,
                          @"Base temperature reached · 1.5 K · R(10 mK) 10.00 µΩ");
    // At high bias the count rate latches down from its plateau.
    XCTAssertGreaterThan(sn.experimentY[55].doubleValue, 700.0);
    XCTAssertLessThan(sn.experimentY.lastObject.doubleValue, 300.0);
}

- (void)testFastCoolAndStopCooldown {
    BMSimulationEngine *e = BMTestEngineWithClosedNets(@"MK-02", nil, 16);
    BMSession *s = e.session;

    // Stop before anything starts is a no-op.
    [e stopCooldown];
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertNil(BMLogContaining(s.log, @"Cooldown aborted"));

    // Start then abort.
    XCTAssertTrue([e startCooldown]);
    [e advanceBy:0.8];
    XCTAssertTrue(e.cryostatRunning);
    [e stopCooldown];
    XCTAssertFalse(e.cryostatRunning);
    XCTAssertFalse(e.cryostatAtBase);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqualObjects(s.log.lastObject.message, @"Cooldown aborted");
    XCTAssertEqualObjects(e.statusMessage, @"ALL NETS CLOSED");
    NSInteger logs = (NSInteger)s.log.count;
    [e stopCooldown];
    XCTAssertEqual(s.log.count, logs);

    // fastCool without an active cooldown starts one and finishes it immediately.
    [e fastCool];
    XCTAssertFalse(e.cryostatRunning);
    XCTAssertTrue(e.cryostatAtBase);
    XCTAssertEqualWithAccuracy(e.cryostatProgress, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 0.1, 1e-9);
    XCTAssertEqual(e.state, BMMachineStateMeasuring);
    XCTAssertEqual(e.cryostatRTemperatures.count, 96);
    XCTAssertEqual(e.experimentX.count, 80);
    XCTAssertTrue(e.experimentComplete);
    XCTAssertEqual(BMLogsWithPrefix(s.log, @"Base temperature reached").count, 1);
    XCTAssertEqual(BMLogsWithPrefix(s.log, @"Cryostat cooldown started").count, 2);

    // fastCool while running finishes the active run.
    BMSimulationEngine *e2 = BMTestEngineWithClosedNets(@"SQ-01", nil, 12);
    XCTAssertTrue([e2 startCooldown]);
    [e2 advanceBy:0.8];
    [e2 fastCool];
    XCTAssertTrue(e2.cryostatAtBase);
    XCTAssertEqual(e2.state, BMMachineStateMeasuring);
    XCTAssertEqualWithAccuracy(e2.cryostatTemperatureK, 0.01, 1e-9);

    // fastCool on a non-superconducting die cannot start and does nothing.
    BMSimulationEngine *ph = BMTestEngineWithClosedNets(@"PH-05", nil, 10);
    [ph fastCool];
    XCTAssertFalse(ph.cryostatRunning);
    XCTAssertFalse(ph.cryostatAtBase);
    XCTAssertEqual(ph.state, BMMachineStateReady);
    XCTAssertEqual(ph.cryostatRTemperatures.count, 0);
}

- (void)testExperimentDataForNonSuperconductingAndRunExperiment {
    // Non-superconducting dies report that the experiment is unavailable.
    NSArray<NSString *> *nonSC = @[@"GA-04", @"PH-05", @"TC-06", @"FF-01"];
    for (NSString *sid in nonSC) {
        BMSimulationEngine *e = BMTestEngineReady(sid);
        [e generateExperimentData];
        XCTAssertFalse(e.experimentComplete, @"%@", sid);
        XCTAssertEqualObjects(e.experimentStatus, @"Not a superconducting device", @"%@", sid);
        XCTAssertEqualObjects(e.experimentTitle, @"No cryogenic light–matter experiment", @"%@", sid);
        XCTAssertEqualObjects(e.experimentXUnit, @"", @"%@", sid);
        XCTAssertEqualObjects(e.experimentYUnit, @"", @"%@", sid);
        XCTAssertEqualObjects(e.experimentResultText, @"This die is not superconducting; cryogenic photoresponse is unavailable.", @"%@", sid);
        XCTAssertEqual(e.experimentX.count, 0);
        XCTAssertEqual(e.experimentY.count, 0);
        XCTAssertEqual(e.experimentY2.count, 0);

        // generateCryostatData still produces the 96-point R(T) trace for a normal metal.
        [e generateCryostatData];
        XCTAssertEqual(e.cryostatRTemperatures.count, 96, @"%@", sid);
        XCTAssertEqual(e.cryostatRValues.count, 96, @"%@", sid);
        double rLow = e.cryostatRValues.firstObject.doubleValue;
        double rHigh = e.cryostatRValues.lastObject.doubleValue;
        XCTAssertEqualWithAccuracy(rLow, 0.145 * 0.15 + 0.02, 1e-3, @"%@", sid);
        XCTAssertEqualWithAccuracy(rHigh, 0.145 + 0.02, 1e-3, @"%@", sid);
        XCTAssertGreaterThan(rHigh, rLow, @"%@", sid);
    }

    // runExperiment before reaching base does nothing.
    BMSimulationEngine *e = BMTestEngineWithClosedNets(@"MK-02", nil, 16);
    NSInteger logs = (NSInteger)e.session.log.count;
    [e runExperiment];
    XCTAssertEqual(e.session.log.count, logs);
    XCTAssertEqual(e.experimentX.count, 0);

    // prepareCryostatDemo places the engine at base with data and logs.
    [e prepareCryostatDemo];
    XCTAssertTrue(e.cryostatAtBase);
    XCTAssertFalse(e.cryostatRunning);
    XCTAssertEqualWithAccuracy(e.cryostatProgress, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.cryostatTemperatureK, 0.1, 1e-9);
    XCTAssertEqual(e.state, BMMachineStateMeasuring);
    XCTAssertEqual(e.cryostatRValues.count, 96);
    XCTAssertEqual(e.experimentX.count, 80);
    XCTAssertTrue(e.experimentComplete);
    XCTAssertEqualObjects(e.statusMessage, @"BASE TEMPERATURE");
    XCTAssertEqualObjects(e.hintMessage, @"Experiment complete · review results");
    NSArray<BMLogEntry *> *complete = BMLogsWithPrefix(e.session.log, @"Cooldown complete · ");
    XCTAssertEqual(complete.count, 1);
    XCTAssertEqualObjects(complete.firstObject.message, @"Cooldown complete · 100 mK · R = 10.00 µΩ");
    XCTAssertEqual(complete.firstObject.kind, BMLogKindExperiment);
    XCTAssertEqualObjects(e.session.log.lastObject.message, e.experimentResultText);

    // runExperiment at base regenerates the data and logs the result.
    logs = (NSInteger)e.session.log.count;
    [e runExperiment];
    XCTAssertEqual(e.session.log.count, logs + 1);
    XCTAssertEqualObjects(e.session.log.lastObject.message, e.experimentResultText);
    XCTAssertEqual(e.session.log.lastObject.kind, BMLogKindExperiment);
    XCTAssertEqual(e.experimentX.count, 80);

    // runExperiment on a non-superconducting die at base is ignored.
    BMSimulationEngine *ph = BMTestEngineReady(@"PH-05");
    ph.cryostatAtBase = YES;
    logs = (NSInteger)ph.session.log.count;
    [ph runExperiment];
    XCTAssertEqual(ph.session.log.count, logs);

    // Demo helper for SQ-01.
    BMSimulationEngine *sq = BMTestEngineWithClosedNets(@"SQ-01", nil, 12);
    [sq prepareCryostatDemo];
    XCTAssertEqualObjects(BMLogsWithPrefix(sq.session.log, @"Cooldown complete").firstObject.message,
                          @"Cooldown complete · 10 mK · R = 10.00 µΩ");
    XCTAssertEqual(sq.experimentX.count, 180);

    // No session: helpers are safe no-ops.
    BMSimulationEngine *empty = [[BMSimulationEngine alloc] initWithSession:nil];
    [empty prepareCryostatDemo];
    [empty generateCryostatData];
    [empty generateExperimentData];
    [empty runExperiment];
    XCTAssertFalse(empty.cryostatAtBase);
    XCTAssertEqual(empty.cryostatRTemperatures.count, 0);
    XCTAssertEqual(empty.experimentX.count, 0);
}

#pragma mark - Demo scene helpers

- (void)testPrepareFocusScene {
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary demoSession]];
    BMSession *s = e.session;
    BMNet *net9 = s.sample.nets[9];
    XCTAssertEqual(net9.bonds.count, 0);
    XCTAssertEqual(s.bonds.count, 18);

    [e prepareFocusScene];
    XCTAssertEqual(e.selectedNetIndex, 9);
    XCTAssertEqual(net9.bonds.count, 1);
    XCTAssertEqual(s.bonds.count, 19);
    XCTAssertEqual(net9.chipPad.bonded, YES);
    XCTAssertEqualWithAccuracy(net9.chipPad.bondQuality, 96.8, 1e-9);
    XCTAssertFalse(net9.linePad.bonded);
    BMBond *bond = net9.bonds.firstObject;
    XCTAssertEqual(bond.netIndex, 9);
    XCTAssertEqual(bond.ordinal, 0);
    XCTAssertEqualWithAccuracy(bond.power, s.recipe.power1, 1e-9);
    XCTAssertEqualWithAccuracy(bond.timeMS, s.recipe.time1, 1e-9);
    XCTAssertEqualWithAccuracy(bond.forceG, s.recipe.force1, 1e-9);
    XCTAssertEqualWithAccuracy(bond.temperatureC, 120.0, 1e-9);
    XCTAssertEqualWithAccuracy(bond.quality, 96.8, 1e-9);
    XCTAssertEqualWithAccuracy(bond.damage, 0.05, 1e-9);
    XCTAssertEqualWithAccuracy(bond.strengthGF, 10.4, 1e-9);
    XCTAssertEqualWithAccuracy(bond.resistanceMOhm, 16.0, 1e-9);
    XCTAssertEqual(bond.grade, BMBondGradeA);
    XCTAssertEqualObjects(bond.defect, @"—");
    XCTAssertEqual(e.currentOrdinal, 1);
    XCTAssertEqual(e.state, BMMachineStateSecondBond);
    XCTAssertTrue(e.bonding);
    XCTAssertTrue(e.ultrasonicOn);
    XCTAssertEqualWithAccuracy(e.toolZ, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(e.bondProgress, 0.32, 1e-9);
    XCTAssertEqualWithAccuracy(e.scrubPhase, 1.4, 1e-9);
    XCTAssertEqual([e currentTargetPad], net9.linePad);
    XCTAssertEqualWithAccuracy(e.toolTargetMM.x, net9.linePad.stagePoint.x, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolPointMM.x, net9.linePad.stagePoint.x, 1e-9);
    XCTAssertEqualObjects(e.statusMessage, @"BONDING · BUS.A · ULTRASONIC");
    XCTAssertEqualObjects(e.hintMessage, @"Ultrasonic energy on · hold steady");

    // Idempotent: the synthetic bond is only added when the net is empty.
    [e prepareFocusScene];
    XCTAssertEqual(net9.bonds.count, 1);
    XCTAssertEqual(s.bonds.count, 19);

    // A fresh, non-demo session gains its first bond on net 9.
    BMSimulationEngine *fresh = BMTestEngineReady(@"SQ-01");
    [fresh prepareFocusScene];
    XCTAssertEqual(fresh.selectedNetIndex, 9);
    XCTAssertEqual(fresh.session.sample.nets[9].bonds.count, 1);
    XCTAssertEqual(fresh.session.bonds.count, 1);
    XCTAssertEqual(fresh.currentOrdinal, 1);

    // A net that already has bonds is left untouched.
    BMSimulationEngine *insp = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary inspectionSession]];
    [insp prepareFocusScene];
    XCTAssertEqual(insp.selectedNetIndex, 9);
    XCTAssertEqual(insp.session.sample.nets[9].bonds.count, 2);
    XCTAssertEqual(insp.session.bonds.count, 24);
    XCTAssertEqual(insp.currentOrdinal, 1);

    // No sample or no nets: safe no-op.
    BMSimulationEngine *empty = [[BMSimulationEngine alloc] initWithSession:nil];
    [empty prepareFocusScene];
    XCTAssertEqual(empty.selectedNetIndex, 0);
    XCTAssertFalse(empty.bonding);
    BMSimulationEngine *ff = BMTestEngineReady(@"FF-01");
    [ff prepareFocusScene];
    XCTAssertFalse(ff.bonding);
    XCTAssertEqual(ff.session.sample.nets.count, 0);
    XCTAssertTrue([ff addFreeformContactAtPointMM:CGPointMake(0, 0)]);
    [ff prepareFocusScene];
    XCTAssertEqual(ff.selectedNetIndex, 0);
    XCTAssertEqual(ff.session.sample.nets[0].bonds.count, 1);
    XCTAssertTrue(ff.bonding);
}

- (void)testStateTextAndGradeColorKeys {
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:nil];
    NSDictionary<NSNumber *, NSString *> *states = @{
        @(BMMachineStateOff): @"OFF",
        @(BMMachineStateBoot): @"SELF-TEST",
        @(BMMachineStateIdle): @"IDLE",
        @(BMMachineStateStandby): @"STANDBY",
        @(BMMachineStateHeating): @"HEATING",
        @(BMMachineStateReady): @"READY",
        @(BMMachineStateFirstBond): @"1ST BOND",
        @(BMMachineStateLooping): @"INDEXING",
        @(BMMachineStateSecondBond): @"2ND BOND",
        @(BMMachineStateStitchBond): @"STITCH",
        @(BMMachineStateComplete): @"COMPLETE",
        @(BMMachineStateFault): @"FAULT",
        @(BMMachineStateEmergencyStop): @"E-STOP",
        @(BMMachineStateCooling): @"COOLING",
        @(BMMachineStateMeasuring): @"MEASURING",
    };
    XCTAssertEqual(states.count, 15);
    for (NSNumber *st in states) {
        e.state = st.integerValue;
        XCTAssertEqualObjects([e stateText], states[st], @"state %@", st);
    }

    BMBond *b = [[BMBond alloc] init];
    b.grade = BMBondGradeA; XCTAssertEqualObjects([e gradeColorKeyForBond:b], @"green");
    b.grade = BMBondGradeB; XCTAssertEqualObjects([e gradeColorKeyForBond:b], @"cyan");
    b.grade = BMBondGradeC; XCTAssertEqualObjects([e gradeColorKeyForBond:b], @"amber");
    b.grade = BMBondGradeD; XCTAssertEqualObjects([e gradeColorKeyForBond:b], @"orange");
    b.grade = BMBondGradeF; XCTAssertEqualObjects([e gradeColorKeyForBond:b], @"red");
}

#pragma mark - Delegate, logging and misc

- (void)testDelegateCallbacksAndLogCap {
    BMSession *s = BMFreshSession();
    for (NSInteger i = 0; i < 198; i++) {
        BMLogEntry *e = [[BMLogEntry alloc] init];
        e.message = [NSString stringWithFormat:@"seed %ld", (long)i];
        [s.log addObject:e];
    }
    XCTAssertEqual(s.log.count, 199);
    XCTAssertEqualObjects(s.log.firstObject.message, @"Session started · Superconducting transmon qubit");

    BMSimulationEngine *engine = [[BMSimulationEngine alloc] initWithSession:s];
    BMTestEngineObserver *obs = [[BMTestEngineObserver alloc] init];
    __block NSInteger updatesDuringLog = -1;
    obs.onUpdate = ^(BMSimulationEngine *en) {
        updatesDuringLog = (NSInteger)en.session.log.count;
    };
    engine.delegate = obs;

    [engine powerKey];
    XCTAssertEqual(obs.updateCount, 1);
    XCTAssertEqual(obs.logCount, 1);
    XCTAssertEqual(obs.appended.count, 1);
    XCTAssertEqualObjects(obs.appended.lastObject.message, @"Power on · self-test");
    XCTAssertEqual(updatesDuringLog, 200, @"Log is appended before the update callback");
    XCTAssertEqual(s.log.count, 200);
    XCTAssertEqualObjects(s.log.firstObject.message, @"Session started · Superconducting transmon qubit");
    XCTAssertEqualObjects(s.log.lastObject.message, @"Power on · self-test");

    // Next log entry pushes the count over the cap and drops the oldest entry.
    [engine powerKey];
    XCTAssertEqual(obs.updateCount, 2);
    XCTAssertEqual(obs.logCount, 2);
    XCTAssertEqual(s.log.count, 200);
    XCTAssertEqualObjects(s.log.firstObject.message, @"seed 0");
    XCTAssertEqualObjects(s.log.lastObject.message, @"Power off");
    XCTAssertEqualObjects(obs.appended.lastObject.message, @"Power off");
    XCTAssertEqual(obs.appended.count, 2);

    // Delegates are optional and weak.
    __weak BMTestEngineObserver *weakObs = nil;
    @autoreleasepool {
        BMTestEngineObserver *temp = [[BMTestEngineObserver alloc] init];
        weakObs = temp;
        engine.delegate = temp;
        [engine powerKey];
        XCTAssertEqual(temp.updateCount, 1);
    }
    XCTAssertNil(weakObs);
    XCTAssertNoThrow([engine powerKey]);
    XCTAssertNoThrow([engine advanceBy:0.1]);

    // Without any delegate the engine still runs.
    BMSimulationEngine *solo = BMTestEngineReady(@"SQ-01");
    XCTAssertNoThrow([solo beginBond]);
    XCTAssertNoThrow(BMTestAdvance(solo, 0.5));
    XCTAssertEqual(solo.session.bonds.count, 1);

    // Freeform contact helpers are safe with no session.
    BMSimulationEngine *empty = [[BMSimulationEngine alloc] initWithSession:nil];
    XCTAssertEqualObjects([empty freeformPlacementIssueAtPointMM:CGPointZero], @"No sample loaded");
    XCTAssertFalse([empty canAddFreeformContactAtPointMM:CGPointZero]);
    XCTAssertFalse([empty addFreeformContactAtPointMM:CGPointZero]);
    XCTAssertFalse([empty removeFreeformContactAtIndex:0]);
}

@end
