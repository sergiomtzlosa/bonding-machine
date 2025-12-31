#import "BMUITestSupport.h"

@interface BMFreeformUITests : BMUITestCase
@end

@implementation BMFreeformUITests

- (void)setUp {
    [super setUp];
    [self launchCleanApp];
}

/// Swaps the demo die for the freeform practice chip and waits for the toast.
- (void)loadFreeformDie {
    // Calibrate against the SQ-01 pads while they are still on the stage; the
    // view geometry survives the sample swap, so the mapping stays valid.
    XCTAssertTrue([self calibrateMicroscope], @"Microscope calibration failed on SQ-01");
    [self click:@"sidebar.sample.FF-01"];
    [self clickSheetButton:YES];
    XCTAssertTrue([self waitForToastContaining:@"FF-01 loaded · press P or pick PLACE to add contacts" timeout:6.0],
                  @"FF-01 load toast missing");
    [self assertValue:@"0 / 20 CONTACTS" ident:@"microscope.contactCount"];
}

#pragma mark - Loading and placement

- (void)testLoadFreeformDieAndPlaceFirstContact {
    [self loadFreeformDie];
    // The blank Al die falls through to the default Al 25 recipe.
    [self assertValueContains:@"AL-25-SC" ident:@"microscope.recipeInfo"];
    [self assertValue:@"Selected" ident:@"microscope.tool.select"];

    [self click:@"microscope.tool.place"];
    [self assertValue:@"Selected" ident:@"microscope.tool.place"];
    [self clickCalibratedMicroscopeAtMMX:1.0 y:1.0];
    // The toast reports the exact click point, so only match the prefix;
    // pixel rounding can shift the last decimal.
    XCTAssertTrue([self waitForToastContaining:@"P1 placed" timeout:4.0],
                  @"Placement toast missing");
    [self assertValue:@"1 / 20 CONTACTS" ident:@"microscope.contactCount"];
}

- (void)testPlacementGuardsSpacingAndDieEdge {
    [self loadFreeformDie];
    [self click:@"microscope.tool.place"];
    [self clickCalibratedMicroscopeAtMMX:0.0 y:0.0];
    XCTAssertTrue([self waitForToastContaining:@"P1 placed" timeout:4.0], @"First placement missing");

    // Inside the 0.45 mm keep-out around the existing contact.
    [self clickCalibratedMicroscopeAtMMX:0.1 y:0.0];
    XCTAssertTrue([self waitForToastContaining:@"Too close to P1 · keep 0.45 mm spacing" timeout:4.0],
                  @"Spacing guard toast missing");
    [self assertValue:@"1 / 20 CONTACTS" ident:@"microscope.contactCount"];

    // Beyond the 0.30 mm die inset (die is 4.0 × 4.0 mm).
    [self clickCalibratedMicroscopeAtMMX:1.9 y:1.9];
    XCTAssertTrue([self waitForToastContaining:@"Place contacts inside the die" timeout:4.0],
                  @"Die-edge guard toast missing");
    [self assertValue:@"1 / 20 CONTACTS" ident:@"microscope.contactCount"];
}

#pragma mark - Tools and removal

- (void)testKeyboardToolShortcutsAndRemoveTool {
    [self loadFreeformDie];

    // Keyboard shortcuts switch the freeform tool.
    [self pressKey:@"v" modifiers:0];
    [self assertValue:@"Selected" ident:@"microscope.tool.select"];
    [self pressKey:@"r" modifiers:0];
    [self assertValue:@"Selected" ident:@"microscope.tool.remove"];
    [self pressKey:@"p" modifiers:0];
    [self assertValue:@"Selected" ident:@"microscope.tool.place"];

    [self clickCalibratedMicroscopeAtMMX:-1.0 y:-1.0];
    XCTAssertTrue([self waitForToastContaining:@"P1 placed" timeout:4.0], @"Placement missing");

    // The remove tool deletes the contact under the cursor.
    [self click:@"microscope.tool.remove"];
    [self assertValue:@"Selected" ident:@"microscope.tool.remove"];
    [self clickCalibratedMicroscopeAtMMX:-1.0 y:-1.0];
    XCTAssertTrue([self waitForToastContaining:@"P1 removed · switch to Place (P) to add another" timeout:4.0],
                  @"Removal toast missing");
    [self assertValue:@"0 / 20 CONTACTS" ident:@"microscope.contactCount"];
}

#pragma mark - Bonding a placed contact

- (void)testPlaceThenBondSingleContactClosesTheNet {
    [self loadFreeformDie];
    // The freshly loaded die has to reach temperature before the interlock opens.
    XCTAssertTrue([self waitForState:@"READY" timeout:30.0],
                  @"FF-01 stage never stabilized (state=%@)", [self valueOf:@"status.state"]);

    [self click:@"microscope.tool.place"];
    [self clickCalibratedMicroscopeAtMMX:1.0 y:1.0];
    XCTAssertTrue([self waitForToastContaining:@"P1 placed" timeout:4.0], @"Placement missing");
    [self assertValue:@"0/1 contacts" ident:@"sidebar.nets"];

    // The 1-2 pattern needs two holds; the second (final) bond severs the
    // wire and closes the freshly placed contact's net.
    [self holdLever];
    [self holdLever];
    XCTAssertTrue([self waitForValue:@"2" ident:@"sidebar.bonds" timeout:5.0],
                  @"Two holds should add two bonds (got %@)", [self valueOf:@"sidebar.bonds"]);
    [self assertValue:@"1/1 contacts" ident:@"sidebar.nets"];
    [self assertValue:@"100.0%" ident:@"sidebar.yield"];
}

@end
