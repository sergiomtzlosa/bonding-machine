#import "BMUITestSupport.h"

@interface BMInspectionUITests : BMUITestCase
@end

@implementation BMInspectionUITests

- (void)setUp {
    [super setUp];
    [self launchCleanApp];
}

#pragma mark - Table, filters and selection

- (void)testHeaderRowsSelectionAndFilters {
    [self selectTab:@"inspection"];
    [self assertValue:@"SQ-01 · SC-2026-014 · 18 BONDS · YIELD 94.4%" ident:@"inspection.header"];
    [self assertValue:@"18 BONDS · 18 SHOWN · FILTER All · ROW OFFSET 0" ident:@"inspection.table"];
    [self assertValue:@"Selected" ident:@"inspection.filter.all"];
    [self assertValueContains:@"Selected" ident:@"inspection.row.0"];

    [self click:@"inspection.row.3"];
    [self assertValueContains:@"Selected" ident:@"inspection.row.3"];
    XCTAssertFalse([[self valueOf:@"inspection.row.0"] containsString:@"Selected"],
                   @"Row 0 should no longer be selected");

    [self click:@"inspection.filter.a"];
    [self assertValue:@"Selected" ident:@"inspection.filter.a"];
    [self assertValue:@"Not selected" ident:@"inspection.filter.all"];
    [self assertValueContains:@"17 SHOWN" ident:@"inspection.table"];

    [self click:@"inspection.filter.issues"];
    [self assertValueContains:@"FILTER Issues" ident:@"inspection.table"];

    [self click:@"inspection.filter.all"];
    [self assertValue:@"18 BONDS · 18 SHOWN · FILTER All · ROW OFFSET 0" ident:@"inspection.table"];
}

#pragma mark - Pull test

- (void)testPullTestIsDestructiveAndGuardsRepeat {
    [self selectTab:@"inspection"];
    [self click:@"inspection.row.2"];
    [self assertEnabled:YES ident:@"inspection.pull"];
    [self click:@"inspection.pull"];
    // The destructive-action confirmation sheet: first button pulls, second cancels.
    [self clickSheetButton:YES];
    XCTAssertTrue([self waitForToastContaining:@"Pull test · force ramp 0 → failure" timeout:4.0],
                  @"Ramp toast missing");
    // The 1.2 s force ramp ends with a "Pull test · N.N gf · mode" result toast.
    XCTAssertTrue([self waitForToastContaining:@"gf ·" timeout:8.0], @"Pull result toast missing");
    [self assertValueContains:@"gf" ident:@"inspection.pullReadout"];

    // A pulled bond cannot be tested again — the pull button disables itself
    // and the demo lot keeps all 18 bonds.
    [self assertEnabled:NO ident:@"inspection.pull"];
    [self assertValue:@"18" ident:@"sidebar.bonds"];
}

#pragma mark - Resistance measurement

- (void)testResistanceMeasureRunsProgressAndKeepsValue {
    [self selectTab:@"inspection"];
    NSString *before = [self valueOf:@"inspection.resistance"];
    XCTAssertTrue([before hasSuffix:@"mΩ"], @"Resistance readout malformed: %@", before);
    [self click:@"inspection.measure"];
    XCTAssertTrue([self waitForExists:@"inspection.resistanceProgress" timeout:3.0],
                  @"Resistance progress never appeared");
    XCTAssertTrue([self waitForGone:@"inspection.resistanceProgress" timeout:8.0],
                  @"Resistance progress never finished");
    [self assertValue:before ident:@"inspection.resistance"];
}

#pragma mark - CSV export

- (void)testExportBondLogWritesCSVToDocuments {
    // Best-effort cleanup; when the runner cannot delete it, a leftover file
    // makes the save panel pop a "replace existing document?" sheet, which the
    // retry loop below clicks through.
    [self removeDocumentsFileNamed:@"SQ-01-bond-log.csv"];
    [self selectTab:@"inspection"];
    [self click:@"inspection.export"];
    XCUIElement *save = self.app.buttons[@"Save"];
    XCTAssertTrue([save waitForExistenceWithTimeout:6.0], @"Save panel did not appear");
    // Let the sheet finish animating in before pressing Save.
    [self pause:0.8];

    // The CSV write can hold the main thread for a couple of seconds, so the
    // confirmation toast lands late; poll for it and retry the Save click in
    // case the sheet swallowed it. A leftover file from a previous run makes
    // the panel pop a "replace existing document?" sheet — click through it.
    __block NSString *toastSeen = @"";
    BOOL gotToast = NO;
    for (NSInteger attempt = 0; attempt < 5 && !gotToast; attempt++) {
        XCUIElement *replace = self.app.buttons[@"Replace"];
        if (replace.exists) {
            [replace click];
        } else {
            XCUIElement *s = self.app.buttons[@"Save"];
            if (s.exists) [s click];
        }
        gotToast = [self waitUntil:^BOOL{
            NSString *t = [self textOf:@"toast"];
            if (t.length > 0) toastSeen = t;
            return [toastSeen containsString:@"Exported"];
        } timeout:6.0];
        if (!gotToast) [self pause:0.4]; // let the sheet and main thread settle
    }
    XCTAssertTrue(gotToast, @"Export toast never appeared (last seen '%@')", toastSeen);
    XCTAssertTrue([toastSeen containsString:@"Exported 18 bonds · SQ-01-bond-log.csv"],
                  @"Export toast text mismatch (seen '%@')", toastSeen);
    NSString *path = [self documentsFileNamed:@"SQ-01-bond-log.csv"];
    XCTAssertTrue([self fileExistsAtPath:path], @"CSV not found at %@", path);
    XCTAssertEqual([self lineCountAtPath:path], 19, @"CSV should hold a header plus 18 bond rows");
}

@end