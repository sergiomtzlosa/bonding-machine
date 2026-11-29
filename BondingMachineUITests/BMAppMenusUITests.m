#import "BMUITestSupport.h"

@interface BMAppMenusUITests : BMUITestCase
@end

@implementation BMAppMenusUITests

- (void)setUp {
    [super setUp];
    [self launchCleanApp];
}

/// AppKit titles the first menu bar item with the app name; resolve which
/// spelling this build actually exposes.
- (NSString *)appMenuTitle {
    [self pause:0.4];
    for (NSString *title in @[@"Bonding Machine", @"BondingMachine"]) {
        if (self.app.menuBars.menuBarItems[title].exists) return title;
    }
    return @"Bonding Machine";
}

#pragma mark - File menu

- (void)testFileMenuNewSessionAndDemoLot {
    [self clickMenu:@[@"File", @"New Session"]];
    XCTAssertTrue([self waitForToastContaining:@"New session · power on, then load a sample" timeout:4.0],
                  @"New-session toast missing");
    XCTAssertTrue([self waitForState:@"OFF" timeout:4.0], @"New session should power down (state=%@)",
                  [self valueOf:@"status.state"]);
    [self assertValue:@"0" ident:@"sidebar.bonds"];

    [self clickMenu:@[@"File", @"Load Demo Lot"]];
    XCTAssertTrue([self waitForToastContaining:@"Demo lot loaded · SQ-01 · 9 of 12 nets closed" timeout:4.0],
                  @"Demo-lot toast missing");
    XCTAssertTrue([self waitForState:@"READY" timeout:6.0], @"Demo lot did not reach READY");
    [self assertValue:@"18" ident:@"sidebar.bonds"];
    [self assertValue:@"94.4%" ident:@"sidebar.yield"];
}

#pragma mark - View menu

- (void)testViewMenuSwitchesWorkspaces {
    [self clickMenu:@[@"View", @"Cryostat"]];
    [self assertValue:@"Selected" ident:@"tab.cryostat"];
    [self assertExists:@"cryostat.header"];

    [self clickMenu:@[@"View", @"Recipes"]];
    [self assertValue:@"Selected" ident:@"tab.recipes"];
    [self assertExists:@"recipes.header"];

    [self clickMenu:@[@"View", @"Bonder"]];
    [self assertValue:@"Selected" ident:@"tab.bonder"];
    [self assertExists:@"console.lever"];
}

#pragma mark - Help menu

- (void)testHelpMenuShortcutsAndSimulationGuideWindows {
    // Keyboard Shortcuts opens a dedicated table window, not an alert.
    [self clickMenu:@[@"Help", @"Keyboard Shortcuts"]];
    XCUIElement *shortcuts = [self windowEl:@"Keyboard Shortcuts"];
    XCTAssertTrue([shortcuts waitForExistenceWithTimeout:4.0], @"Shortcuts window did not appear");
    XCUIElement *table = shortcuts.tables[@"shortcuts.table"];
    XCTAssertTrue([table waitForExistenceWithTimeout:3.0], @"Shortcuts table missing");
    // Spot-check that section and cell content rendered into the table.
    NSPredicate *value = [NSPredicate predicateWithFormat:@"value CONTAINS %@", @"Power key"];
    XCUIElement *powerRow = [shortcuts.staticTexts matchingPredicate:value].firstMatch;
    XCTAssertTrue([powerRow waitForExistenceWithTimeout:3.0], @"Power key row missing from shortcuts table");
    [self click:@"shortcuts.done"];
    XCTAssertTrue([self waitUntil:^BOOL{ return !shortcuts.exists; } timeout:4.0], @"Shortcuts window did not close");

    // Simulation Guide opens a dedicated step-table window, not an alert.
    [self clickMenu:@[@"Help", @"Simulation Guide"]];
    XCUIElement *guide = [self windowEl:@"Simulation Guide"];
    XCTAssertTrue([guide waitForExistenceWithTimeout:4.0], @"Guide window did not appear");
    XCUIElement *guideTable = guide.tables[@"guide.table"];
    XCTAssertTrue([guideTable waitForExistenceWithTimeout:3.0], @"Guide table missing");
    NSPredicate *stepValue = [NSPredicate predicateWithFormat:@"value CONTAINS %@", @"vacuum pump"];
    XCUIElement *powerRow2 = [guide.staticTexts matchingPredicate:stepValue].firstMatch;
    XCTAssertTrue([powerRow2 waitForExistenceWithTimeout:3.0], @"Power-up row missing from guide table");
    [self click:@"guide.done"];
    XCTAssertTrue([self waitUntil:^BOOL{ return !guide.exists; } timeout:4.0], @"Guide window did not close");
}

#pragma mark - App menu windows

- (void)testAboutPanelAndPreferencesWindow {
    NSString *appMenu = [self appMenuTitle];

    [self clickMenu:@[appMenu, @"About Bonding Machine"]];
    XCUIElement *about = [self windowEl:@"About Bonding Machine"];
    XCTAssertTrue([about waitForExistenceWithTimeout:4.0], @"About window did not open");
    XCTAssertTrue([self waitForExists:@"about.title" timeout:3.0], @"About title missing");
    XCTAssertTrue([self waitForExists:@"about.version" timeout:3.0], @"About version missing");
    [self click:@"about.close"];
    XCTAssertTrue([self waitUntil:^BOOL{ return !about.exists; } timeout:4.0], @"About window did not close");

    // macOS 13+ renames the app-menu "Preferences…" item to "Settings…"
    // automatically, so click the title as it appears at runtime.
    [self clickMenu:@[appMenu, @"Settings…"]];
    XCUIElement *prefs = [self windowEl:@"Preferences"];
    XCTAssertTrue([prefs waitForExistenceWithTimeout:4.0], @"Preferences window did not open");
    [self assertExists:@"prefs.guidedHints"];
    [self assertExists:@"prefs.reduceMotion"];
    [self assertExists:@"prefs.interfaceSounds"];
    [self assertExists:@"prefs.imperial"];
    [self click:@"prefs.done"];
    XCTAssertTrue([self waitUntil:^BOOL{ return !prefs.exists; } timeout:4.0], @"Preferences did not close");
}

#pragma mark - Structure and validation

- (void)testMenuStructureAndExportValidation {
    XCTAssertTrue([self menuHasItem:@"New Session" inMenu:@"File"]);
    XCTAssertTrue([self menuHasItem:@"Load Demo Lot" inMenu:@"File"]);
    XCTAssertTrue([self menuHasItem:@"Export Bond Log…" inMenu:@"File"]);
    XCTAssertTrue([self menuItemEnabled:@"Export Bond Log…" inMenu:@"File"],
                  @"Export should be enabled with a live session");

    XCTAssertTrue([self menuHasItem:@"Machine" inMenu:@"View"]);
    XCTAssertTrue([self menuHasItem:@"Bonder" inMenu:@"View"]);
    XCTAssertTrue([self menuHasItem:@"Inspection" inMenu:@"View"]);
    XCTAssertTrue([self menuHasItem:@"Cryostat" inMenu:@"View"]);
    XCTAssertTrue([self menuHasItem:@"Recipes" inMenu:@"View"]);
    XCTAssertTrue([self menuHasItem:@"Focus Mode" inMenu:@"View"]);
    // Menu validation renames this item to Hide/Show Run Log; with the log
    // visible by default it reads "Hide Run Log".
    XCTAssertTrue([self menuHasItem:@"Hide Run Log" inMenu:@"View"]);

    XCTAssertTrue([self menuHasItem:@"Power" inMenu:@"Machine"]);
    XCTAssertTrue([self menuHasItem:@"Vacuum" inMenu:@"Machine"]);
    XCTAssertTrue([self menuHasItem:@"Stage Heater" inMenu:@"Machine"]);
    XCTAssertTrue([self menuHasItem:@"Ultrasonic Test" inMenu:@"Machine"]);
    XCTAssertTrue([self menuHasItem:@"Abort Bond" inMenu:@"Machine"]);

    XCTAssertTrue([self menuHasItem:@"Bonding Machine Help" inMenu:@"Help"]);
    XCTAssertTrue([self menuHasItem:@"Keyboard Shortcuts" inMenu:@"Help"]);
    XCTAssertTrue([self menuHasItem:@"Simulation Guide" inMenu:@"Help"]);
}

@end
