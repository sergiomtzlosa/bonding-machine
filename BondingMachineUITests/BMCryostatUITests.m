#import "BMUITestSupport.h"

@interface BMCryostatUITests : BMUITestCase
@end

@implementation BMCryostatUITests

- (void)setUp {
    [super setUp];
    [self launchCleanApp];
}

#pragma mark - Gates and cooldown flow

- (void)testGatesLockCooldownWhileNetsOpen {
    [self selectTab:@"cryostat"];
    [self assertValue:@"SQ-01 · SUPERCONDUCTING · BASE 10 mK · IDLE" ident:@"cryostat.header"];
    [self assertValue:@"300 K" ident:@"cryostat.temperature"];
    [self assertValue:@"STANDBY · 300 K" ident:@"cryostat.cooldownState"];
    [self assertValue:@"0%" ident:@"cryostat.progress"];
    [self assertValueContains:@"TARGET 10 mK" ident:@"cryostat.target"];
    [self assertValue:@"Start cooldown to record R(T)" ident:@"cryostat.rtPlot"];

    [self assertValue:@"9/12" ident:@"cryostat.gate.nets"];
    [self assertValue:@"CLEAR" ident:@"cryostat.gate.faults"];
    [self assertValue:@"94.4 %" ident:@"cryostat.gate.yield"];
    [self assertValue:@"YES" ident:@"cryostat.gate.superconducting"];
    [self assertValue:@"INTERLOCK LOCKED" ident:@"cryostat.interlock"];
    [self assertValueContains:@"9 of 12 nets closed" ident:@"cryostat.interlockDetail"];
    [self assertValueContains:@"open: BUS.A BUS.B GND" ident:@"cryostat.interlockDetail"];

    // With the interlock locked the cooldown controls are disabled, so a click
    // cannot start a cooldown and the stage stays at ambient.
    [self assertEnabled:NO ident:@"cryostat.fastCool"];
    [self assertEnabled:NO ident:@"cryostat.run"];
    [self click:@"cryostat.fastCool"];
    [self pause:0.5];
    [self assertValue:@"STANDBY · 300 K" ident:@"cryostat.cooldownState"];
}

- (void)testCloseAllNetsThenFastCoolAndRunExperiment {
    [self selectTab:@"bonder"];
    // Each open net needs its full 1-2 sequence (two holds), so six holds
    // close BUS.A, BUS.B and GND → 24 bonds and all 12 nets closed.
    for (NSInteger i = 0; i < 6; i++) [self holdLever];
    XCTAssertTrue([self waitForValue:@"24" ident:@"sidebar.bonds" timeout:6.0],
                  @"Six lever holds should add six bonds (got %@)", [self valueOf:@"sidebar.bonds"]);

    [self selectTab:@"cryostat"];
    XCTAssertTrue([self waitForValue:@"INTERLOCK RELEASED" ident:@"cryostat.interlock" timeout:5.0],
                  @"Interlock should release once all nets are closed (got %@)",
                  [self valueOf:@"cryostat.interlock"]);
    [self assertValue:@"12/12" ident:@"cryostat.gate.nets"];

    [self click:@"cryostat.fastCool"];
    XCTAssertTrue([self waitForToastContaining:@"Cooldown complete · 10 mK" timeout:6.0],
                  @"Fast-cool toast missing");
    [self assertValue:@"10 mK" ident:@"cryostat.temperature"];
    [self assertValue:@"AT BASE · 10 mK" ident:@"cryostat.cooldownState"];
    [self assertValue:@"100%" ident:@"cryostat.progress"];
    XCTAssertTrue([self waitForValueContaining:@"points" ident:@"cryostat.rtPlot" timeout:4.0],
                  @"R(T) plot should hold data points after cooldown (got %@)", [self valueOf:@"cryostat.rtPlot"]);

    // Running the experiment needs base temperature and a superconducting die.
    [self click:@"cryostat.run"];
    XCTAssertTrue([self waitForToastContaining:@"Experiment complete · data set refreshed" timeout:5.0],
                  @"Experiment toast missing");
    XCTAssertTrue([self waitForValueContaining:@"Q = 1.24" ident:@"cryostat.log" timeout:4.0],
                  @"Experiment result missing from the log");
    [self assertValueContains:@"AT BASE" ident:@"cryostat.header"];
    [self assertValueContains:@"1.24 × 10⁴" ident:@"cryostat.result"];
}

#pragma mark - Non-superconducting die

- (void)testNonSuperconductingDieDisablesCryostat {
    [self click:@"sidebar.sample.GA-04"];
    [self clickSheetButton:YES];
    XCTAssertTrue([self waitForToastContaining:@"GA-04 loaded · heating to 80 °C" timeout:6.0],
                  @"GA-04 load toast missing");

    [self selectTab:@"cryostat"];
    [self assertValue:@"NO" ident:@"cryostat.gate.superconducting"];
    [self assertValueContains:@"Not a superconducting die" ident:@"cryostat.interlockDetail"];
    [self assertValue:@"NOT SUPERCONDUCTING" ident:@"cryostat.cooldownState"];
    [self assertValue:@"300 K" ident:@"cryostat.temperature"];

    // Both cryogenic controls stay disabled for a non-superconducting die.
    [self assertEnabled:NO ident:@"cryostat.run"];
    [self assertEnabled:NO ident:@"cryostat.fastCool"];
    [self click:@"cryostat.run"];
    [self pause:0.5];
    [self assertValue:@"AWAITING RUN — This die is not superconducting; cryogenic photoresponse is unavailable." ident:@"cryostat.result"];
}

@end