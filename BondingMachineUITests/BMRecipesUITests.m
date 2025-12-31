#import "BMUITestSupport.h"

@interface BMRecipesUITests : BMUITestCase
@end

@implementation BMRecipesUITests

- (void)setUp {
    [super setUp];
    [self launchCleanApp];
}

#pragma mark - Library state

- (void)testAppliedBuiltInShowsReadOnlyAndAppliedState {
    [self selectTab:@"recipes"];
    [self assertValue:@"AL-25-SC · Al 25 µm · APPLIED TO SQ-01" ident:@"recipes.header"];
    [self assertValueContains:@"READ-ONLY" ident:@"recipes.editorState"];
    [self assertValueContains:@"BUILT-IN · APPLIED · Selected · Al 25 µm" ident:@"recipes.row.0"];
    [self assertEnabled:NO ident:@"recipes.save"];
    [self assertEnabled:NO ident:@"recipes.revert"];

    // Editing a built-in bounces back to the source with a throttled toast.
    [self nudgeKnob:@"recipes.p1" key:XCUIKeyboardKeyUpArrow times:3];
    XCTAssertTrue([self waitForToastContaining:@"Built-in recipe is read-only · duplicate it to edit" timeout:4.0],
                  @"Read-only guard toast missing");
    [self assertValueContains:@"READ-ONLY" ident:@"recipes.editorState"];
}

- (void)testDuplicateEditSaveAndApplyRoundTrip {
    [self selectTab:@"recipes"];
    [self click:@"recipes.duplicate"];
    XCTAssertTrue([self waitForToastContaining:@"Duplicated as AL-25-SC-COPY · editable" timeout:4.0],
                  @"Duplicate toast missing");
    [self assertValueContains:@"USER · EDITABLE" ident:@"recipes.editorState"];
    XCTAssertFalse([[self valueOf:@"recipes.editorState"] containsString:@"EDITED"],
                   @"Fresh duplicate must not be dirty");
    [self assertValueContains:@"USER · Selected" ident:@"recipes.row.6"];

    // Any edit marks the copy dirty and enables Save/Revert.
    [self nudgeKnob:@"recipes.p1" key:XCUIKeyboardKeyUpArrow times:2];
    [self assertValueContains:@"EDITED" ident:@"recipes.editorState"];
    [self assertEnabled:YES ident:@"recipes.save"];
    [self assertEnabled:YES ident:@"recipes.revert"];

    [self click:@"recipes.save"];
    XCTAssertTrue([self waitForToastContaining:@"Recipe AL-25-SC-COPY saved to Application Support" timeout:4.0],
                  @"Save toast missing");
    XCTAssertFalse([[self valueOf:@"recipes.editorState"] containsString:@"EDITED"],
                   @"Saved recipe must be clean again");

    // Applying the clean copy switches the header and marks it applied.
    [self click:@"recipes.apply"];
    XCTAssertTrue([self waitForToastContaining:@"Recipe AL-25-SC-COPY applied to SQ-01" timeout:4.0],
                  @"Apply toast missing");
    [self assertValueContains:@"APPLIED TO SQ-01" ident:@"recipes.header"];
    [self assertValueContains:@"USER · EDITABLE · APPLIED" ident:@"recipes.editorState"];
}

- (void)testRevertRestoresTheSourceRecipe {
    [self selectTab:@"recipes"];
    [self click:@"recipes.duplicate"];
    XCTAssertTrue([self waitForToastContaining:@"Duplicated as AL-25-SC-COPY · editable" timeout:4.0],
                  @"Duplicate toast missing");
    double before = [self numericValueOf:@"recipes.p1"];
    [self nudgeKnob:@"recipes.p1" key:XCUIKeyboardKeyUpArrow times:4];
    XCTAssertNotEqual([self numericValueOf:@"recipes.p1"], before, @"Knob edit should change the value");
    [self assertValueContains:@"EDITED" ident:@"recipes.editorState"];

    [self click:@"recipes.revert"];
    [self pause:0.3];
    XCTAssertEqualWithAccuracy([self numericValueOf:@"recipes.p1"], before, 0.001,
                               @"Revert should restore the source value");
    XCTAssertFalse([[self valueOf:@"recipes.editorState"] containsString:@"EDITED"],
                   @"Reverted recipe must be clean");
}

#pragma mark - Persistence

- (void)testUserRecipeSurvivesRelaunch {
    [self selectTab:@"recipes"];
    [self click:@"recipes.duplicate"];
    XCTAssertTrue([self waitForToastContaining:@"Duplicated as AL-25-SC-COPY · editable" timeout:4.0],
                  @"Duplicate toast missing");
    [self terminateApp];

    // Relaunch without --reset-store so the persisted recipe library survives.
    XCUIApplication *app = [[XCUIApplication alloc] init];
    app.launchArguments = @[@"-ApplePersistenceIgnoreState", @"YES", @"--reset-window-frame"];
    [app launch];
    self.app = app;
    XCTAssertTrue([app.buttons[@"sidebar.demo"] waitForExistenceWithTimeout:12.0], @"Relaunched window missing");

    [self selectTab:@"recipes"];
    // The row label carries "<name> · <identifier>"; the value carries the
    // BUILT-IN/USER state parts.
    BOOL rowFound = [self waitUntil:^BOOL{
        return [[self labelOf:@"recipes.row.6"] containsString:@"AL-25-SC-COPY"];
    } timeout:6.0];
    XCTAssertTrue(rowFound, @"User recipe did not persist across relaunch (row 6 label = '%@')",
                  [self labelOf:@"recipes.row.6"]);
    [self assertValueContains:@"USER" ident:@"recipes.row.6"];

    // Leave the machine as we found it for the next suite run.
    [self terminateApp];
    NSError *error = nil;
    NSString *store = [@"~/Library/Application Support/Bonding Machine/recipes.json"
                       stringByExpandingTildeInPath];
    [[NSFileManager defaultManager] removeItemAtPath:store error:&error];
}

@end
