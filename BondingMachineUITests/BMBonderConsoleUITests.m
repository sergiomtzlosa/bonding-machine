#import "BMUITestSupport.h"

@interface BMBonderConsoleUITests : BMUITestCase
@end

@implementation BMBonderConsoleUITests

- (void)setUp {
    [super setUp];
    [self launchCleanApp];
}

#pragma mark - Power and safety

- (void)testPowerBootSelfTestAndUltrasonicTest {
    [self click:@"sidebar.newSession"];
    XCTAssertTrue([self waitForToastContaining:@"New session · power on, then load a sample" timeout:4.0],
                  @"New-session toast missing");
    XCTAssertTrue([self waitForState:@"OFF" timeout:4.0], @"Session should start powered off");

    [self click:@"console.power"];
    XCTAssertTrue([self waitForState:@"IDLE" timeout:8.0], @"Boot did not reach IDLE (state=%@)", [self valueOf:@"status.state"]);
    // The self-test result lands in the run log; there is no boot toast.
    __block BOOL bootLogged = NO;
    BOOL bootFound = [self waitUntil:^BOOL{
        for (NSInteger i = 0; i < 24; i++) {
            NSString *ident = [NSString stringWithFormat:@"runlog.row.%ld", (long)i];
            NSString *label = [self labelOf:ident];
            if (label.length > 0 && [label containsString:@"Self-test passed · PLL locked · 62.5 kHz"]) { bootLogged = YES; return YES; }
        }
        return NO;
    } timeout:4.0];
    XCTAssertTrue(bootFound && bootLogged, @"Self-test log entry missing");
    [self assertValue:@"On" ident:@"console.pll"];

    [self click:@"console.usTest"];
    // The sweep lasts ~0.25 s, so verify the logged result rather than the transient waveform.
    __block BOOL usLogged = NO;
    BOOL usFound = [self waitUntil:^BOOL{
        for (NSInteger i = 0; i < 24; i++) {
            NSString *ident = [NSString stringWithFormat:@"runlog.row.%ld", (long)i];
            NSString *label = [self labelOf:ident];
            if (label.length > 0 && [label containsString:@"U/S test · PLL locked · 62.5 kHz"]) { usLogged = YES; return YES; }
        }
        return NO;
    } timeout:5.0];
    XCTAssertTrue(usFound && usLogged, @"U/S test log entry missing");

    [self click:@"console.power"];
    XCTAssertTrue([self waitForState:@"OFF" timeout:5.0], @"Power-off did not reach OFF");
}

- (void)testEmergencyStopEngageAndReset {
    [self click:@"console.estop"];
    XCTAssertTrue([self waitForState:@"E-STOP" timeout:4.0], @"E-stop did not engage");
    XCTAssertTrue([self waitForToastContaining:@"EMERGENCY STOP · outputs disabled" timeout:3.0], @"E-stop toast missing");
    [self assertValue:@"Engaged" ident:@"console.estop"];
    [self assertLabel:@"Reset emergency stop" ident:@"console.estop"];

    [self click:@"console.estop"];
    XCTAssertTrue([self waitForState:@"OFF" timeout:4.0], @"Reset did not power the machine off");
    XCTAssertTrue([self waitForToastContaining:@"E-stop reset · power off" timeout:3.0], @"Reset toast missing");
    [self assertValue:@"Ready" ident:@"console.estop"];
    [self assertLabel:@"Emergency stop" ident:@"console.estop"];
}

#pragma mark - Lever and abort

- (void)testShortHoldAbortsBeforeContact {
    [self shortHoldLever];
    __block BOOL found = NO;
    BOOL abortFound = [self waitUntil:^BOOL{
        for (NSInteger i = 0; i < 24; i++) {
            NSString *ident = [NSString stringWithFormat:@"runlog.row.%ld", (long)i];
            NSString *label = [self labelOf:ident];
            if (label.length > 0 && [label containsString:@"Sequence aborted before contact"]) { found = YES; return YES; }
        }
        return NO;
    } timeout:5.0];
    XCTAssertTrue(abortFound && found, @"Abort log entry missing");
    [self assertValue:@"READY" ident:@"status.state"];
    [self assertValue:@"18" ident:@"sidebar.bonds"];
}

- (void)testLeverBondAddsOneBond {
    [self assertValue:@"18" ident:@"sidebar.bonds"];
    [self holdLever];
    [self assertValue:@"19" ident:@"sidebar.bonds"];
    [self assertValue:@"READY" ident:@"status.state"];
}

#pragma mark - Knobs and rotary switches

- (void)testKnobArrowKeysAdjustPullback {
    XCTAssertEqualWithAccuracy([self numericValueOf:@"console.wire.pull"], 35.0, 0.01, @"Pull-back should start at 35 %%");
    // Each arrow press on the 0–100 % knob moves it by the 1 % step.
    [self nudgeKnob:@"console.wire.pull" key:XCUIKeyboardKeyLeftArrow times:21];
    XCTAssertTrue([self waitForNumericValue:14.0 ident:@"console.wire.pull" tolerance:0.01 timeout:4.0],
                  @"21 left presses should drop pull-back 35 %% → 14 %% (got %.2f)", [self numericValueOf:@"console.wire.pull"]);
    [self nudgeKnob:@"console.wire.pull" key:XCUIKeyboardKeyRightArrow times:5];
    XCTAssertTrue([self waitForNumericValue:19.0 ident:@"console.wire.pull" tolerance:0.01 timeout:4.0],
                  @"5 right presses should raise pull-back 14 %% → 19 %% (got %.2f)", [self numericValueOf:@"console.wire.pull"]);
}

- (void)testRotarySwitchesCyclePositions {
    [self click:@"console.range"];
    [self assertValue:@"HIGH 2 W" ident:@"console.range"];
    [self click:@"console.range"];
    [self assertValue:@"LOW 1 W" ident:@"console.range"];

    [self click:@"console.stitchMode"];
    [self assertValue:@"1-1-2" ident:@"console.stitchMode"];
    [self click:@"console.stitchMode"];
    [self assertValue:@"1-2-1" ident:@"console.stitchMode"];
    [self click:@"console.stitchMode"];
    [self assertValue:@"1-2-2" ident:@"console.stitchMode"];

    // Wire diameter rotary: demo recipe runs 25 µm (middle position), cycling 25 → 50 → 12.7 → 25.
    [self click:@"console.spool"];
    [self assertValue:@"50 µm" ident:@"console.spool"];
    [self click:@"console.spool"];
    [self assertValue:@"12.7 µm" ident:@"console.spool"];
    [self click:@"console.spool"];
    [self assertValue:@"25 µm" ident:@"console.spool"];
}

- (void)testTogglesFlipState {
    // The console toggles are native checkboxes: AX value is 1 (on) / 0 (off).
    [self assertValue:@"1" ident:@"console.vacuum"];
    [self click:@"console.vacuum"];
    XCTAssertTrue([self waitForValue:@"0" ident:@"console.vacuum" timeout:3.0], @"Vacuum toggle did not flip off");
    [self click:@"console.vacuum"];
    XCTAssertTrue([self waitForValue:@"1" ident:@"console.vacuum" timeout:6.0], @"Vacuum did not repump");

    [self click:@"console.lamp"];
    XCTAssertTrue([self waitForValue:@"0" ident:@"console.lamp" timeout:3.0], @"Lamp toggle did not flip off");
    [self click:@"console.lamp"];
    [self assertValue:@"1" ident:@"console.lamp"];
}

@end