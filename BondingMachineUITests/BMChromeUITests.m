#import "BMUITestSupport.h"

@interface BMChromeUITests : BMUITestCase
@end

@implementation BMChromeUITests

- (void)setUp {
    [super setUp];
    [self launchCleanApp];
}

#pragma mark - Top bar

- (void)testTopBarTabsClockOperatorFocusAndHelp {
    NSArray<NSString *> *tabs = @[@"machine", @"bonder", @"inspection", @"cryostat", @"recipes"];
    NSArray<NSString *> *titles = @[@"Machine", @"Bonder", @"Inspection", @"Cryostat", @"Recipes"];
    for (NSUInteger i = 0; i < tabs.count; i++) {
        NSString *ident = [NSString stringWithFormat:@"tab.%@", tabs[i]];
        [self assertExists:ident];
        [self assertLabel:titles[i] ident:ident];
        [self assertValue:(i == 1 ? @"Selected" : @"Not selected") ident:ident];
    }

    NSString *clock = [self valueOf:@"topbar.clock"];
    XCTAssertEqual(clock.length, (NSUInteger)8, @"Clock should be HH:mm:ss, got %@", clock);
    if (clock.length == 8) {
        XCTAssertEqual([clock characterAtIndex:2], (unichar)':');
        XCTAssertEqual([clock characterAtIndex:5], (unichar)':');
        NSCharacterSet *digits = [NSCharacterSet decimalDigitCharacterSet];
        for (NSUInteger i = 0; i < 8; i++) {
            if (i == 2 || i == 5) continue;
            XCTAssertTrue([digits characterIsMember:[clock characterAtIndex:i]], @"Clock digit at %lu", (unsigned long)i);
        }
    }

    [self assertLabel:@"Operator · LAB-OP" ident:@"topbar.operator"];
    [self assertLabel:@"Focus" ident:@"topbar.focus"];
    [self assertValue:@"Off" ident:@"topbar.focus"];
    [self assertLabel:@"Help" ident:@"topbar.help"];
    [self assertExists:@"topbar.operator"];
}

#pragma mark - Tab switching and workspace visibility

- (void)testSwitchingTabsRevealsOnlyTheSelectedWorkspace {
    // Default tab is Bonder: live microscope, run log and console are visible.
    [self assertExists:@"microscope.sampleInfo"];
    [self assertExists:@"runlog.header"];
    [self assertExists:@"console.power"];
    [self assertGone:@"machine.title"];
    [self assertGone:@"inspection.header"];
    [self assertGone:@"cryostat.header"];
    [self assertGone:@"recipes.header"];

    [self selectTab:@"machine"];
    [self assertExists:@"machine.title"];
    [self assertValue:@"BM-01 · ULTRASONIC WEDGE BONDER · LIVE 3D MODEL" ident:@"machine.title"];
    [self assertExists:@"machine.scene"];
    [self assertGone:@"microscope.sampleInfo"];
    [self assertGone:@"runlog.header"];
    [self assertExists:@"console.power"];
    [self assertExists:@"sidebar.sampleId"];
    [self assertGone:@"inspection.header"];

    [self selectTab:@"inspection"];
    [self assertExists:@"inspection.header"];
    [self assertGone:@"machine.title"];
    [self assertGone:@"microscope.sampleInfo"];
    [self assertGone:@"recipes.header"];

    [self selectTab:@"cryostat"];
    [self assertExists:@"cryostat.header"];
    [self assertGone:@"inspection.header"];
    [self assertExists:@"cryostat.fastCool"];
    [self assertGone:@"machine.title"];

    [self selectTab:@"recipes"];
    [self assertExists:@"recipes.header"];
    [self assertGone:@"cryostat.header"];
    [self assertExists:@"recipes.p1"];
    [self assertGone:@"inspection.header"];

    [self selectTab:@"bonder"];
    [self assertExists:@"microscope.sampleInfo"];
    [self assertExists:@"runlog.header"];
    [self assertGone:@"recipes.header"];
    [self assertGone:@"cryostat.header"];
    [self assertGone:@"machine.title"];

    for (NSUInteger i = 0; i < 5; i++) {
        NSString *ident = [NSString stringWithFormat:@"tab.%@", @[@"machine", @"bonder", @"inspection", @"cryostat", @"recipes"][i]];
        NSString *expected = (i == 1) ? @"Selected" : @"Not selected";
        [self assertValue:expected ident:ident];
    }
}

#pragma mark - Sidebar

- (void)testSidebarDemoSessionValuesAndRail {
    [self assertValue:@"LOT SC-2026-014" ident:@"sidebar.lot"];
    [self assertValue:@"9/12 nets" ident:@"sidebar.nets"];
    [self assertValue:@"SQ-01" ident:@"sidebar.sampleId"];
    [self assertValue:@"SUPERCONDUCTING" ident:@"sidebar.kind"];
    [self assertValue:@"Superconducting transmon qubit" ident:@"sidebar.sampleName"];
    [self assertValue:@"LOT SC-2026-014" ident:@"sidebar.sampleLot"];

    NSDictionary<NSString *, NSString *> *rail = @{
        @"sidebar.sample.SQ-01": @"SQ-01 · Transmon qubit",
        @"sidebar.sample.MK-02": @"MK-02 · MKID array",
        @"sidebar.sample.SN-03": @"SN-03 · Nanowire SNSPD",
        @"sidebar.sample.GA-04": @"GA-04 · GaAs MMIC",
        @"sidebar.sample.PH-05": @"PH-05 · Si photonic",
        @"sidebar.sample.TC-06": @"TC-06 · Calibration coupon",
        @"sidebar.sample.FF-01": @"FF-01 · Freeform practice"
    };
    for (NSString *ident in rail) {
        [self assertExists:ident];
        [self assertLabel:rail[ident] ident:ident];
        BOOL loaded = [ident isEqualToString:@"sidebar.sample.SQ-01"];
        [self assertValue:(loaded ? @"Loaded" : @"Not selected") ident:ident];
        [self assertEnabled:YES ident:ident];
    }

    [self assertValue:@"Aluminium 25.0 µm" ident:@"sidebar.spool"];
    [self assertValue:@"82% remaining" ident:@"sidebar.remaining"];
    [self assertValue:@"FEED READY" ident:@"sidebar.feed"];
    [self assertValue:@"Life 91%" ident:@"sidebar.toolLife"];
    [self assertValue:@"4550 / 50,000 bonds" ident:@"sidebar.toolBonds"];
    [self assertValue:@"18" ident:@"sidebar.bonds"];
    [self assertValue:@"94.4%" ident:@"sidebar.yield"];
    [self assertValue:@"0" ident:@"sidebar.faults"];

    [self assertLabel:@"Unload Sample" ident:@"sidebar.load"];
    [self assertLabel:@"New Session" ident:@"sidebar.newSession"];
    [self assertLabel:@"Demo Lot" ident:@"sidebar.demo"];
    [self assertEnabled:YES ident:@"sidebar.load"];
    [self assertEnabled:YES ident:@"sidebar.newSession"];
    [self assertEnabled:YES ident:@"sidebar.demo"];
}

#pragma mark - Status strip and run log

- (void)testStatusStripValuesMatchEngineState {
    [self assertValue:@"READY" ident:@"status.state"];
    [self assertLabel:@"READY" ident:@"status.state"];
    [self assertLabel:@"VACUUM" ident:@"status.vacuum"];
    [self assertValue:@"26.4 inHg" ident:@"status.vacuum"];
    [self assertLabel:@"STAGE" ident:@"status.stage"];
    [self assertValueContains:@"120 °C" ident:@"status.stage"];
    [self assertLabel:@"WIRE" ident:@"status.wire"];
    [self assertValue:@"Al 25 µm" ident:@"status.wire"];
    [self assertLabel:@"NETS" ident:@"status.nets"];
    [self assertValue:@"9/12" ident:@"status.nets"];
    [self assertLabel:@"Hint" ident:@"status.hint"];
    [self assertValueContains:@"Hold the bond lever" ident:@"status.hint"];
    [self assertValueContains:@"BUS.A" ident:@"status.hint"];

    // Top bar and status strip clocks tick together (allow for a second
    // boundary between the two AX queries).
    NSString *topClock = [self valueOf:@"topbar.clock"];
    NSString *statusClock = [self valueOf:@"status.clock"];
    XCTAssertEqual(topClock.length, (NSUInteger)8);
    XCTAssertEqual(statusClock.length, (NSUInteger)8);
    NSArray<NSString *> *a = [topClock componentsSeparatedByString:@":"];
    NSArray<NSString *> *b = [statusClock componentsSeparatedByString:@":"];
    XCTAssertEqual(a.count, (NSUInteger)3);
    XCTAssertEqual(b.count, (NSUInteger)3);
    if (a.count == 3 && b.count == 3) {
        NSInteger ta = a[0].integerValue * 3600 + a[1].integerValue * 60 + a[2].integerValue;
        NSInteger tb = b[0].integerValue * 3600 + b[1].integerValue * 60 + b[2].integerValue;
        XCTAssertLessThanOrEqual(labs(ta - tb), 2, @"Clocks should agree: top=%@ status=%@", topClock, statusClock);
    }
}

- (void)testRunLogShowsInitialDemoBondsNewestFirst {
    [self assertLabel:@"RUN LOG" ident:@"runlog.header"];
    NSArray<NSString *> *nets = @[@"Q3.FLUX", @"Q3.RO", @"Q3.DRV", @"Q2.FLUX", @"Q2.RO", @"Q2.DRV"];
    for (NSUInteger i = 0; i < nets.count; i++) {
        NSString *ident = [NSString stringWithFormat:@"runlog.row.%lu", (unsigned long)i];
        [self assertExists:ident];
        [self assertValue:nets[i] ident:ident];
        [self assertLabelContaining:@"Net closed" ident:ident];
    }
    [self assertGone:@"runlog.row.6"];

    NSString *row0 = [self labelOf:@"runlog.row.0"];
    XCTAssertEqualObjects(row0, @"Q3.FLUX · Net closed · 2 bonds · 13.2 gf · 75.8 mΩ · A");
    NSString *row5 = [self labelOf:@"runlog.row.5"];
    XCTAssertEqualObjects(row5, @"Q2.DRV · Net closed · 2 bonds · 11.5 gf · 77.8 mΩ · B");
    XCTAssertTrue([[self labelOf:@"runlog.row.1"] containsString:@"75.6 mΩ"]);
    XCTAssertTrue([[self labelOf:@"runlog.row.4"] containsString:@"75.8 mΩ"]);
}

- (void)testRunLogRowJumpsToThatBondInInspection {
    [self click:@"runlog.row.0"];
    XCTAssertTrue([self waitForValue:@"Selected" ident:@"tab.inspection" timeout:4.0], @"Run log row should open Inspection");
    XCTAssertTrue([self waitForExists:@"inspection.detail" timeout:4.0]);
    XCTAssertTrue([self waitForValue:@"Bond 18 · Q3.FLUX · 2nd · Selected" ident:@"inspection.row.17" timeout:4.0]);
    [self assertValueContains:@"Q3.FLUX · 2ND BOND · GRADE A" ident:@"inspection.detail"];

    // Return and click a different row: the latest bond for Q2.RO is bond #10 (row 9).
    [self selectTab:@"bonder"];
    XCTAssertTrue([self waitForExists:@"runlog.row.4" timeout:4.0]);
    [self click:@"runlog.row.4"];
    XCTAssertTrue([self waitForValue:@"Selected" ident:@"tab.inspection" timeout:4.0]);
    XCTAssertTrue([self waitForValue:@"Bond 10 · Q2.RO · 2nd · Selected" ident:@"inspection.row.9" timeout:4.0]);
    [self assertValueContains:@"Q2.RO · 2ND BOND" ident:@"inspection.detail"];
}

#pragma mark - Console defaults

- (void)testConsoleDefaultsLabelsAndEnabledStates {
    [self assertLabel:@"BOND CONSOLE" ident:@"console.header"];
    [self assertValue:@"82% left" ident:@"console.spoolLeft"];

    [self assertLabel:@"POWER ON" ident:@"console.power"];
    [self assertValue:@"On" ident:@"console.pll"];
    [self assertLabel:@"PLL lock" ident:@"console.pll"];
    [self assertLabel:@"Emergency stop" ident:@"console.estop"];
    [self assertValue:@"Ready" ident:@"console.estop"];
    [self assertLabel:@"U/S TEST" ident:@"console.usTest"];
    [self assertLabel:@"Transducer waveform" ident:@"console.waveform"];
    [self assertValue:@"Standby" ident:@"console.waveform"];
    [self assertLabel:@"Power range" ident:@"console.range"];
    [self assertValue:@"LOW 1 W" ident:@"console.range"];

    NSDictionary<NSString *, NSNumber *> *knobs = @{
        @"console.bond1.power": @0.55, @"console.bond1.time": @45, @"console.bond1.force": @45,
        @"console.bond2.power": @0.48, @"console.bond2.time": @40, @"console.bond2.force": @40,
        @"console.wire.tail": @6, @"console.wire.loop": @8, @"console.wire.pull": @35,
        @"console.rampKnob": @60
    };
    for (NSString *ident in knobs) {
        [self assertExists:ident];
        [self assertEnabled:YES ident:ident];
        double actual = [self numericValueOf:ident];
        XCTAssertEqualWithAccuracy(actual, knobs[ident].doubleValue, 0.001, @"%@ default", ident);
    }
    XCTAssertTrue([self waitForNumericValue:120.0 ident:@"console.tempKnob" tolerance:2.0 timeout:5.0], @"Console temperature knob should settle at 120");
    [self assertEnabled:YES ident:@"console.tempKnob"];

    [self assertLabel:@"1st bond power" ident:@"console.bond1.power"];
    [self assertLabel:@"1st bond time" ident:@"console.bond1.time"];
    [self assertLabel:@"1st bond force" ident:@"console.bond1.force"];
    [self assertLabel:@"2nd bond power" ident:@"console.bond2.power"];
    [self assertLabel:@"2nd bond time" ident:@"console.bond2.time"];
    [self assertLabel:@"2nd bond force" ident:@"console.bond2.force"];
    [self assertLabel:@"Stage temperature" ident:@"console.tempKnob"];
    [self assertLabel:@"Tail length" ident:@"console.wire.tail"];
    [self assertLabel:@"Loop height" ident:@"console.wire.loop"];
    [self assertLabel:@"Pull-back" ident:@"console.wire.pull"];
    [self assertLabel:@"Ramp rate" ident:@"console.rampKnob"];

    [self assertValue:@"0.55 W" ident:@"console.bond1.powerLED"];
    [self assertValue:@"45 ms" ident:@"console.bond1.timeLED"];
    [self assertValue:@"45 g" ident:@"console.bond1.forceLED"];
    [self assertValue:@"0.48 W" ident:@"console.bond2.powerLED"];
    [self assertValue:@"40 ms" ident:@"console.bond2.timeLED"];
    [self assertValue:@"40 g" ident:@"console.bond2.forceLED"];
    [self assertValueContains:@"120 °C" ident:@"console.tempLED"];
    [self assertValue:@"6.0 mil" ident:@"console.wire.tailLED"];
    [self assertValue:@"8.0 mil" ident:@"console.wire.loopLED"];
    [self assertValue:@"35 %" ident:@"console.wire.pullLED"];
    [self assertValue:@"60 ms" ident:@"console.rampLED"];

    NSDictionary<NSString *, NSString *> *checkLabels = @{
        @"console.heater": @"Stage heater", @"console.vacuum": @"Vacuum pump", @"console.lamp": @"Ring illuminator",
        @"console.stitchToggle": @"Stitch enabled", @"console.rampToggle": @"Force ramp", @"console.assistToggle": @"Assisted staging"
    };
    for (NSString *ident in checkLabels) {
        [self assertExists:ident];
        [self assertLabel:checkLabels[ident] ident:ident];
        [self assertEnabled:YES ident:ident];
    }
    [self assertValue:@"1" ident:@"console.heater"];
    [self assertValue:@"1" ident:@"console.vacuum"];
    [self assertValue:@"1" ident:@"console.lamp"];
    [self assertValue:@"0" ident:@"console.stitchToggle"];
    [self assertValue:@"1" ident:@"console.rampToggle"];
    [self assertValue:@"1" ident:@"console.assistToggle"];

    [self assertLabel:@"Vacuum gauge" ident:@"console.vacuumGauge"];
    [self assertValue:@"26.4 inHg" ident:@"console.vacuumGauge"];
    [self assertLabel:@"FEED JOG" ident:@"console.jog"];
    [self assertLabel:@"Wire diameter" ident:@"console.spool"];
    [self assertValue:@"25 µm" ident:@"console.spool"];
    [self assertLabel:@"Stitch pattern" ident:@"console.stitchMode"];
    [self assertValue:@"1-2-2" ident:@"console.stitchMode"];

    [self assertLabel:@"HOLD TO BOND" ident:@"console.lever"];
    [self assertLabel:@"ABORT" ident:@"console.abort"];
    [self assertEnabled:YES ident:@"console.lever"];
    [self assertEnabled:NO ident:@"console.abort"];
    [self assertEnabled:YES ident:@"console.usTest"];
    [self assertEnabled:YES ident:@"console.jog"];
    [self assertEnabled:YES ident:@"console.spool"];
    [self assertEnabled:YES ident:@"console.stitchMode"];
    [self assertEnabled:YES ident:@"console.range"];
    [self assertEnabled:YES ident:@"console.estop"];
    [self assertEnabled:NO ident:@"console.clearFault"];

    NSDictionary<NSString *, NSString *> *lamps = @{
        @"console.fault.wire": @"Wire fault", @"console.fault.bond": @"Bond fault", @"console.fault.vacuum": @"Vacuum fault",
        @"console.fault.temp": @"Temperature fault", @"console.fault.tool": @"Tool fault", @"console.fault.estop": @"E-stop fault"
    };
    for (NSString *ident in lamps) {
        [self assertLabel:lamps[ident] ident:ident];
        [self assertValue:@"Off" ident:ident];
    }
    [self assertLabel:@"CLEAR FAULT" ident:@"console.clearFault"];
    [self assertValueContains:@"SET 120°" ident:@"console.stageTemp"];
    XCTAssertTrue([self waitForValueContaining:@"ACT 120°" ident:@"console.stageTemp" timeout:5.0], @"Stage should report actual 120 °C once READY");
}

#pragma mark - Focus mode

- (void)testFocusModeHidesChromeAndShowsFullBleedMicroscopeWithFilmstrip {
    [self click:@"topbar.focus"];
    XCTAssertTrue([self waitForValue:@"On" ident:@"topbar.focus" timeout:3.0], @"Focus mode did not engage");
    [self assertLabel:@"Exit Focus" ident:@"topbar.focus"];

    // Chrome hidden.
    [self assertGone:@"status.state"];
    [self assertGone:@"sidebar.sampleId"];
    [self assertGone:@"console.power"];
    [self assertGone:@"runlog.header"];
    [self assertGone:@"sidebar.load"];

    // Focus microscope at 90×.
    [self assertExists:@"microscope.sampleInfo"];
    [self assertValue:@"SQ-01 · SC-2026-014" ident:@"microscope.sampleInfo"];
    XCTAssertTrue([self waitForValue:@"90×" ident:@"microscope.magnification" timeout:3.0], @"Focus mode should force 90× zoom");
    [self assertValueContains:@"90×" ident:@"microscope.camera"];
    [self assertExists:@"microscope.pad.0.chip"];
    [self assertExists:@"microscope.pad.11.line"];

    // Filmstrip: all 12 nets, selected net is BUS.A (open).
    [self assertExists:@"filmstrip.net.0"];
    [self assertLabel:@"Q1.DRV" ident:@"filmstrip.net.0"];
    [self assertValue:@"Closed" ident:@"filmstrip.net.0"];
    [self assertLabel:@"BUS.A" ident:@"filmstrip.net.9"];
    [self assertValue:@"Open · Selected" ident:@"filmstrip.net.9"];
    [self assertValue:@"Open" ident:@"filmstrip.net.10"];
    [self assertValue:@"Open" ident:@"filmstrip.net.11"];
    [self assertGone:@"filmstrip.net.12"];

    // Selecting a closed net through the filmstrip moves the Selected marker.
    [self click:@"filmstrip.net.1"];
    XCTAssertTrue([self waitForValue:@"Closed · Selected" ident:@"filmstrip.net.1" timeout:3.0], @"Filmstrip click should select Q1.RO");
    [self assertValue:@"Open" ident:@"filmstrip.net.9"];

    // F exits focus and restores chrome.
    [self pressKey:@"f" modifiers:0];
    XCTAssertTrue([self waitForValue:@"Off" ident:@"topbar.focus" timeout:3.0], @"F should exit focus mode");
    [self assertLabel:@"Focus" ident:@"topbar.focus"];
    [self assertExists:@"sidebar.sampleId"];
    [self assertExists:@"console.power"];
    [self assertExists:@"runlog.header"];
    [self assertExists:@"status.state"];
}

- (void)testFocusFromNonBonderTabReturnsToBonderAndEscapeAndTabSwitchExitFocus {
    [self selectTab:@"inspection"];
    [self click:@"topbar.focus"];
    XCTAssertTrue([self waitForValue:@"On" ident:@"topbar.focus" timeout:3.0], @"Focus mode did not engage from Inspection");
    XCTAssertTrue([self waitForValue:@"Selected" ident:@"tab.bonder" timeout:3.0], @"Focus should force the Bonder tab");
    [self assertValue:@"Not selected" ident:@"tab.inspection"];
    [self assertExists:@"filmstrip.net.0"];

    // Escape exits focus.
    [self pressKey:XCUIKeyboardKeyEscape modifiers:0];
    XCTAssertTrue([self waitForValue:@"Off" ident:@"topbar.focus" timeout:3.0], @"Escape should exit focus");
    [self assertValue:@"Selected" ident:@"tab.bonder"];
    [self assertExists:@"console.power"];

    // F does not toggle focus from a non-Bonder tab.
    [self selectTab:@"recipes"];
    [self pressKey:@"f" modifiers:0];
    [self pause:0.3];
    [self assertValue:@"Off" ident:@"topbar.focus"];
    [self assertValue:@"Selected" ident:@"tab.recipes"];
    [self assertGone:@"filmstrip.net.0"];

    // Entering focus and then switching to another tab exits focus and shows that workspace.
    [self selectTab:@"bonder"];
    [self click:@"topbar.focus"];
    XCTAssertTrue([self waitForValue:@"On" ident:@"topbar.focus" timeout:3.0], @"Focus mode did not re-engage");
    [self selectTab:@"cryostat"];
    XCTAssertTrue([self waitForValue:@"Off" ident:@"topbar.focus" timeout:3.0], @"Switching tabs should exit focus");
    [self assertExists:@"cryostat.header"];
    [self assertGone:@"filmstrip.net.0"];
}

#pragma mark - Top bar utility buttons

- (void)testOperatorOpensPreferencesAndHelpButtonOpensHelpWindow {
    [self click:@"topbar.operator"];
    XCUIElement *prefs = [self windowEl:@"Preferences"];
    XCTAssertTrue([prefs waitForExistenceWithTimeout:4.0], @"Operator button should open Preferences");
    [self assertExists:@"prefs.guidedHints"];
    [self assertExists:@"prefs.reset"];
    [self assertExists:@"prefs.done"];
    [self click:@"prefs.done"];
    XCTAssertTrue([self waitUntil:^BOOL{ return !prefs.exists; } timeout:3.0], @"Done should close Preferences");

    [self click:@"topbar.help"];
    XCUIElement *help = [self windowEl:@"Bonding Machine Help"];
    XCTAssertTrue([help waitForExistenceWithTimeout:4.0], @"Help button should open the Help window");
    XCTAssertTrue([self waitForExists:@"help.topicTitle" timeout:3.0]);
    [self assertValue:@"Quick Start" ident:@"help.topicTitle"];
    XCUIElement *close = help.buttons[XCUIIdentifierCloseWindow];
    XCTAssertTrue([close waitForExistenceWithTimeout:3.0], @"Help close button missing");
    [close click];
    XCTAssertTrue([self waitUntil:^BOOL{ return !help.exists; } timeout:3.0], @"Help window should close");
    [self assertValue:@"Selected" ident:@"tab.bonder"];
}

@end
