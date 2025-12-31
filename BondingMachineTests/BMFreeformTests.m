#import <XCTest/XCTest.h>
#import "BMTestSupport.h"
#import "BMMicroscopeView.h"
#import "BMToastView.h"
#import "BMStatusStripView.h"
#import "BMUIKit.h"

@interface BMMicroscopeView (BMTestPrivate)
@property (nonatomic, assign) CGFloat panX;
@property (nonatomic, assign) CGFloat panY;
- (CGFloat)scale;
- (NSPoint)stageCenter;
- (NSPoint)viewPointForMM:(CGPoint)mm;
- (CGPoint)mmForViewPoint:(NSPoint)p;
- (NSRect)rectForPad:(BMPad *)pad;
- (BMPad *)padAtViewPoint:(NSPoint)p;
@end

static BMLogEntry *BMFFLastLogContaining(NSArray<BMLogEntry *> *log, NSString *needle) {
    BMLogEntry *found = nil;
    for (BMLogEntry *e in log) if ([e.message containsString:needle]) found = e;
    return found;
}

static BMSimulationEngine *BMFFEngine(void) {
    return BMTestEngineReady(@"FF-01");
}

static void BMFFWaitReady(BMSimulationEngine *engine) {
    NSInteger guard = 0;
    while (engine.state != BMMachineStateReady && guard++ < 1000) [engine advanceBy:0.05];
}

/// Starts a bond and advances until the bond finishes, leaving the engine in
/// Looping (for non-final bonds) or Ready/Fault (for final bonds).
static void BMFFRunBondToLooping(BMSimulationEngine *engine) {
    XCTAssertTrue([engine beginBond]);
    NSInteger guard = 0;
    while (engine.bonding && guard++ < 3000) [engine advanceBy:0.02];
}

/// Bonds every bond of the currently selected contact until it closes.
static void BMFFCloseCurrentContact(BMSimulationEngine *engine) {
    BMNet *net = [engine currentNet];
    XCTAssertNotNil(net);
    NSInteger guard = 0;
    while (net && !net.closed && guard++ < 8) {
        XCTAssertTrue([engine beginBond]);
        NSInteger g = 0;
        while (engine.bonding && g++ < 3000) [engine advanceBy:0.02];
        g = 0;
        while (engine.state == BMMachineStateLooping && g++ < 500) [engine advanceBy:0.02];
    }
}

static BMRootViewController *BMFFRootReady(void) {
    BMRootViewController *root = BMTestMakeRoot(YES);
    [root startNewSession];
    [root powerKey:nil];
    BMTestAdvance(root.engine, 1.3);
    [root toggleVacuum:nil];
    BMTestAdvance(root.engine, 5.0);
    [root loadSampleFromSidebar:[BMSampleLibrary freeformSample]];
    BMFFWaitReady(root.engine);
    return root;
}

@interface BMSimulationEngine (BMFreeformTestPrivate)
@property (nonatomic, assign) BOOL looping;
@end

@interface BMFreeformTests : XCTestCase
@end

@implementation BMFreeformTests

#pragma mark - Sample definition

- (void)testFreeformSampleDefinitionAndLimits {
    XCTAssertEqual([BMMachineLimits maxFreeformContacts], 20);
    XCTAssertEqualWithAccuracy([BMMachineLimits freeformDieInsetMM], 0.30, 1e-9);
    XCTAssertEqualWithAccuracy([BMMachineLimits freeformMinSpacingMM], 0.45, 1e-9);
    XCTAssertEqualWithAccuracy([BMMachineLimits freeformChipPadWidthMM], 0.22, 1e-9);
    XCTAssertEqualWithAccuracy([BMMachineLimits freeformChipPadHeightMM], 0.28, 1e-9);
    XCTAssertEqualWithAccuracy([BMMachineLimits freeformStitchOffsetMM], 0.55, 1e-9);
    XCTAssertEqualWithAccuracy([BMMachineLimits freeformLineOffsetMM], 1.05, 1e-9);

    NSArray<BMSample *> *all = [BMSampleLibrary allSamples];
    XCTAssertEqual(all.count, 7);
    XCTAssertEqualObjects([all.lastObject identifier], @"FF-01");

    BMSample *ff = [BMSampleLibrary freeformSample];
    XCTAssertEqualObjects(ff.identifier, @"FF-01");
    XCTAssertEqualObjects(ff.lot, @"PRAC-2026-001");
    XCTAssertEqual(ff.kind, BMSampleKindFreeform);
    XCTAssertTrue(ff.freeform);
    XCTAssertEqualWithAccuracy(ff.dieWidthMM, 4.0, 1e-9);
    XCTAssertEqualWithAccuracy(ff.dieHeightMM, 4.0, 1e-9);
    XCTAssertEqualObjects(ff.padMetal, @"Al");
    XCTAssertEqualWithAccuracy(ff.maxStageTempC, 200.0, 1e-9);
    XCTAssertFalse(ff.fragile);
    XCTAssertFalse(ff.superconducting);
    XCTAssertEqualObjects(ff.structure, @"freeform");
    XCTAssertEqualObjects(ff.accentHex, @"#FF8A65");
    XCTAssertEqual(ff.nets.count, 0);
    XCTAssertEqualObjects([ff kindText], @"FREEFORM");
    XCTAssertEqualObjects([BMRecipeLibrary recipeForSample:ff].identifier, @"AL-25-SC");

    // The library hands out a fresh copy each time.
    BMSample *again = [BMSampleLibrary freeformSample];
    XCTAssertTrue(ff != again);
    XCTAssertEqual(again.nets.count, 0);
}

#pragma mark - Placement guards

- (void)testFreeformPlacementGuardsWithoutValidSample {
    // No session at all.
    BMSimulationEngine *empty = [[BMSimulationEngine alloc] initWithSession:nil];
    XCTAssertFalse([empty isFreeformSample]);
    XCTAssertEqualObjects([empty nextFreeformLabel], @"P1");
    XCTAssertEqualObjects([empty freeformPlacementIssueAtPointMM:CGPointZero], @"No sample loaded");
    XCTAssertFalse([empty canAddFreeformContactAtPointMM:CGPointZero]);
    XCTAssertFalse([empty addFreeformContactAtPointMM:CGPointZero]);
    XCTAssertFalse([empty removeFreeformContactAtIndex:0]);
    XCTAssertEqual(empty.session.bonds.count, 0u);

    // A fixed die does not accept freeform contacts.
    BMSimulationEngine *fixed = BMTestEngineReady(@"SQ-01");
    XCTAssertFalse([fixed isFreeformSample]);
    XCTAssertEqualObjects([fixed freeformPlacementIssueAtPointMM:CGPointZero], @"This die does not accept freeform contacts");
    XCTAssertFalse([fixed canAddFreeformContactAtPointMM:CGPointZero]);
    XCTAssertFalse([fixed addFreeformContactAtPointMM:CGPointZero]);
    XCTAssertEqual(fixed.session.sample.nets.count, 12u);
    XCTAssertFalse([fixed removeFreeformContactAtIndex:0]);
    XCTAssertEqual(fixed.session.sample.nets.count, 12u);

    // Freeform contact helpers on a fixed die never mutate the nets.
    XCTAssertEqualObjects([fixed nextFreeformLabel], @"P1");
}

- (void)testFreeformInitialStateAndPlacementIssues {
    BMSimulationEngine *e = BMFFEngine();
    XCTAssertTrue([e isFreeformSample]);
    BMSample *sample = e.session.sample;
    XCTAssertEqualObjects(sample.identifier, @"FF-01");
    XCTAssertEqual(sample.nets.count, 0u);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertNil([e currentNet]);
    XCTAssertFalse([e allNetsClosed], @"An empty freeform chip has no closed contacts");
    XCTAssertEqualObjects(e.statusMessage, @"FREEFORM · NO CONTACTS");
    XCTAssertEqualObjects(e.hintMessage, @"Place a contact on the die (P), then hold Space to bond");
    XCTAssertEqualObjects([e interlockReason], @"Place a contact on the chip first");
    XCTAssertFalse([e canBond]);
    XCTAssertFalse([e beginBond]);
    XCTAssertEqualObjects([e nextFreeformLabel], @"P1");
    XCTAssertTrue([e canAddFreeformContactAtPointMM:CGPointMake(0.0, 0.0)]);
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(0.0, 0.0)], @"");

    // Non-finite coordinates are rejected before any geometry checks.
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(NAN, 0.0)], @"Invalid contact position");
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(0.0, INFINITY)], @"Invalid contact position");
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(-INFINITY, NAN)], @"Invalid contact position");
    XCTAssertFalse([e canAddFreeformContactAtPointMM:CGPointMake(NAN, NAN)]);

    // Die is 4.0 mm wide, inset 0.30 mm → usable half-extent 1.70 mm.
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(1.71, 0.0)], @"Place contacts inside the die");
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(0.0, -1.71)], @"Place contacts inside the die");
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(-2.5, 0.5)], @"Place contacts inside the die");
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(1.70, 1.70)], @"");
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(-1.70, -1.70)], @"");

    // A rejected add does not change the sample and is logged.
    XCTAssertFalse([e addFreeformContactAtPointMM:CGPointMake(1.9, 0.0)]);
    XCTAssertEqual(sample.nets.count, 0u);
    BMLogEntry *rejected = BMFFLastLogContaining(e.session.log, @"Contact not placed");
    XCTAssertNotNil(rejected);
    XCTAssertEqualObjects(rejected.message, @"Contact not placed · Place contacts inside the die");
    XCTAssertEqual(rejected.kind, BMLogKindInfo);
    XCTAssertEqualObjects(e.statusMessage, @"FREEFORM · NO CONTACTS");
}

#pragma mark - Adding contacts

- (void)testFreeformAddContactGeometryAndLabels {
    BMSimulationEngine *e = BMFFEngine();
    BMSample *sample = e.session.sample;

    // First contact at the die centre: positive side pads (x == 0 → right).
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.0, 0.0)]);
    XCTAssertEqual(sample.nets.count, 1u);
    BMNet *n1 = sample.nets[0];
    XCTAssertEqualObjects(n1.label, @"P1");
    XCTAssertEqualObjects(n1.identifier, @"N01");
    XCTAssertEqual(n1.index, 0);
    XCTAssertEqualWithAccuracy(n1.chipPad.stagePoint.x, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(n1.chipPad.stagePoint.y, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(n1.chipPad.widthMM, 0.22, 1e-9);
    XCTAssertEqualWithAccuracy(n1.chipPad.heightMM, 0.28, 1e-9);
    XCTAssertEqualObjects(n1.chipPad.metal, @"Al");
    XCTAssertFalse(n1.chipPad.lineSide);
    XCTAssertEqual(n1.chipPad.netIndex, 0);
    XCTAssertEqualObjects(n1.linePad.metal, @"Au");
    XCTAssertTrue(n1.linePad.lineSide);
    XCTAssertEqualWithAccuracy(n1.linePad.stagePoint.x, 3.05, 1e-9);
    XCTAssertEqualWithAccuracy(n1.linePad.stagePoint.y, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(n1.linePad.widthMM, 0.20, 1e-9);
    XCTAssertEqualWithAccuracy(n1.linePad.heightMM, 0.26, 1e-9);
    XCTAssertEqualObjects(n1.stitchPad.metal, @"Au");
    XCTAssertTrue(n1.stitchPad.lineSide);
    XCTAssertEqualWithAccuracy(n1.stitchPad.stagePoint.x, 2.55, 1e-9);
    XCTAssertEqualWithAccuracy(n1.stitchPad.stagePoint.y, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(n1.stitchPad.widthMM, 0.16, 1e-9);
    XCTAssertEqualWithAccuracy(n1.stitchPad.heightMM, 0.22, 1e-9);
    XCTAssertEqual(n1.stitchPad.netIndex, 0);
    XCTAssertFalse(n1.closed);
    XCTAssertEqual(n1.bonds.count, 0u);
    XCTAssertEqualObjects(n1.chipPad.label, @"P1");

    BMLogEntry *placed = BMFFLastLogContaining(e.session.log, @"Contact P1 placed");
    XCTAssertNotNil(placed);
    XCTAssertEqualObjects(placed.message, @"Contact P1 placed · X +0.00 · Y +0.00 mm");
    XCTAssertEqualObjects(placed.netLabel, @"P1");

    // Selection moves to the new contact when nothing is in progress.
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · P1");
    XCTAssertEqualObjects(e.hintMessage, @"Hold the bond lever (Space) over P1");
    XCTAssertEqualObjects([e interlockReason], @"");

    // Second contact on the left side mirrors the line and stitch pads.
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(-1.0, 0.5)]);
    XCTAssertEqual(sample.nets.count, 2u);
    BMNet *n2 = sample.nets[1];
    XCTAssertEqualObjects(n2.label, @"P2");
    XCTAssertEqualObjects(n2.identifier, @"N02");
    XCTAssertEqual(n2.index, 1);
    XCTAssertEqualWithAccuracy(n2.chipPad.stagePoint.x, -1.0, 1e-9);
    XCTAssertEqualWithAccuracy(n2.chipPad.stagePoint.y, 0.5, 1e-9);
    XCTAssertEqualWithAccuracy(n2.linePad.stagePoint.x, -3.05, 1e-9);
    XCTAssertEqualWithAccuracy(n2.linePad.stagePoint.y, 0.5, 1e-9);
    XCTAssertEqualWithAccuracy(n2.stitchPad.stagePoint.x, -2.55, 1e-9);
    XCTAssertEqualWithAccuracy(n2.stitchPad.stagePoint.y, 0.5, 1e-9);
    XCTAssertEqual(n2.linePad.netIndex, 1);
    XCTAssertEqual(n2.stitchPad.netIndex, 1);
    XCTAssertEqual(e.selectedNetIndex, 1, @"Selects the newly added contact");
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · P2");

    // Minimum spacing is 0.45 mm between chip pads.
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(0.30, 0.0)],
                          @"Too close to P1 · keep 0.45 mm spacing");
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(-0.70, 0.55)],
                          @"Too close to P2 · keep 0.45 mm spacing");
    XCTAssertFalse([e addFreeformContactAtPointMM:CGPointMake(0.30, 0.0)]);
    XCTAssertEqual(sample.nets.count, 2u);
    BMLogEntry *tooClose = BMFFLastLogContaining(e.session.log, @"Contact not placed");
    XCTAssertEqualObjects(tooClose.message, @"Contact not placed · Too close to P1 · keep 0.45 mm spacing");
    // Exactly 0.45 mm away is allowed.
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(0.45, 0.0)], @"");
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.45, 0.0)]);
    XCTAssertEqual(sample.nets.count, 3u);
    XCTAssertEqualObjects([sample.nets[2] label], @"P3");
    XCTAssertEqualObjects([sample.nets[2] identifier], @"N03");
    XCTAssertEqualObjects([e nextFreeformLabel], @"P4");
}

- (void)testFreeformAddKeepsSelectionWhileBondInProgress {
    BMSimulationEngine *e = BMFFEngine();
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(-1.0, -0.5)]);
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.0, 0.5)]);
    XCTAssertEqual(e.selectedNetIndex, 1);
    // Move back to P1 and lay down only its first bond.
    [e selectNetAtIndex:0];
    XCTAssertEqual(e.selectedNetIndex, 0);
    BMFFRunBondToLooping(e);
    NSInteger guard = 0;
    while (e.state == BMMachineStateLooping && guard++ < 200) [e advanceBy:0.02];
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual(e.currentOrdinal, 1);
    XCTAssertEqual(e.selectedNetIndex, 0);

    // P1 is mid-sequence, so a new contact must not steal the selection.
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(1.0, -0.5)]);
    XCTAssertEqual(e.session.sample.nets.count, 3u);
    XCTAssertEqual(e.selectedNetIndex, 0, @"Selection stays on the open net with one bond");
    XCTAssertEqual(e.currentOrdinal, 1);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 2ND BOND · P1");
    XCTAssertEqualObjects([e.session.sample.nets[2] label], @"P3");
    XCTAssertEqual([e.session.sample.nets[2] index], 2);
}

- (void)testFreeformLabelReuseAndReindexing {
    BMSimulationEngine *e = BMFFEngine();
    BMSample *sample = e.session.sample;
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(-1.0, -0.5)]); // P1
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.0, 0.5)]);   // P2
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(1.0, -0.5)]);  // P3
    XCTAssertEqualObjects([e nextFreeformLabel], @"P4");

    XCTAssertTrue([e removeFreeformContactAtIndex:1]); // P2
    XCTAssertEqualObjects([e nextFreeformLabel], @"P2", @"Lowest unused label is reused");
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.0, -1.0)]);
    XCTAssertEqual(sample.nets.count, 3u);
    XCTAssertEqualObjects([sample.nets[0] label], @"P1");
    XCTAssertEqualObjects([sample.nets[1] label], @"P3");
    XCTAssertEqualObjects([sample.nets[2] label], @"P2");
    XCTAssertEqualObjects([sample.nets[0] identifier], @"N01");
    XCTAssertEqualObjects([sample.nets[1] identifier], @"N02");
    XCTAssertEqualObjects([sample.nets[2] identifier], @"N03");
    for (NSInteger i = 0; i < 3; i++) {
        BMNet *net = sample.nets[(NSUInteger)i];
        XCTAssertEqual(net.index, i);
        XCTAssertEqual(net.chipPad.netIndex, i);
        XCTAssertEqual(net.linePad.netIndex, i);
        XCTAssertEqual(net.stitchPad.netIndex, i);
    }
    XCTAssertEqual(e.selectedNetIndex, 2, @"Newly added contact at the end is selected");

    // Removing the first contact shifts every identifier down.
    XCTAssertTrue([e removeFreeformContactAtIndex:0]);
    XCTAssertEqualObjects([sample.nets[0] label], @"P3");
    XCTAssertEqualObjects([sample.nets[0] identifier], @"N01");
    XCTAssertEqual([sample.nets[0] index], 0);
    XCTAssertEqual([[sample.nets[0] chipPad] netIndex], 0);
    XCTAssertEqualObjects([sample.nets[1] label], @"P2");
    XCTAssertEqualObjects([sample.nets[1] identifier], @"N02");
    XCTAssertEqual([sample.nets[1] index], 1);
    XCTAssertEqual([[sample.nets[1] stitchPad] netIndex], 1);
    XCTAssertEqual(e.selectedNetIndex, 0, @"Selection clamps to the same slot");
    XCTAssertEqualObjects([e nextFreeformLabel], @"P1");
}

- (void)testFreeformContactLimit {
    BMSimulationEngine *e = BMFFEngine();
    BMSample *sample = e.session.sample;
    NSInteger added = 0;
    for (NSInteger row = 0; row < 4; row++) {
        for (NSInteger col = 0; col < 5; col++) {
            CGFloat x = -1.6 + 0.8 * (CGFloat)col;
            CGFloat y = -1.5 + 1.0 * (CGFloat)row;
            XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(x, y)], @"contact %ld", (long)(added + 1));
            added++;
        }
    }
    XCTAssertEqual(added, 20);
    XCTAssertEqual(sample.nets.count, 20u);
    XCTAssertEqualObjects([sample.nets[19] label], @"P20");
    XCTAssertEqualObjects([sample.nets[19] identifier], @"N20");
    XCTAssertEqualObjects([e nextFreeformLabel], @"P21");

    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(0.0, 0.0)], @"Contact limit reached (20 max)");
    XCTAssertFalse([e canAddFreeformContactAtPointMM:CGPointMake(0.0, 0.0)]);
    XCTAssertFalse([e addFreeformContactAtPointMM:CGPointMake(0.0, 0.0)]);
    XCTAssertEqual(sample.nets.count, 20u);
    BMLogEntry *limitLog = BMFFLastLogContaining(e.session.log, @"Contact not placed");
    XCTAssertEqualObjects(limitLog.message, @"Contact not placed · Contact limit reached (20 max)");

    // Removing a contact frees a slot and its label for reuse.
    XCTAssertTrue([e removeFreeformContactAtIndex:5]);
    XCTAssertEqual(sample.nets.count, 19u);
    XCTAssertEqualObjects([e nextFreeformLabel], @"P6");
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(0.0, 0.0)], @"");
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.0, 0.0)]);
    XCTAssertEqual(sample.nets.count, 20u);
    XCTAssertEqualObjects([sample.nets.lastObject label], @"P6");
    XCTAssertEqualObjects([sample.nets.lastObject identifier], @"N20");
}

#pragma mark - Bonding

- (void)testFreeformBondingClosesAllContacts {
    BMSimulationEngine *e = BMFFEngine();
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(-0.8, 0.4)]);
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.8, -0.4)]);
    // Adding the second contact selected it; go back to P1.
    [e selectNetAtIndex:0];
    XCTAssertEqual(e.selectedNetIndex, 0);
    BMNet *p1 = e.session.sample.nets[0];
    BMNet *p2 = e.session.sample.nets[1];

    // First bond of P1: chip pad → Looping → second bond on the line pad.
    XCTAssertTrue(BMTestRunBond(e));
    XCTAssertEqual(p1.bonds.count, 1u);
    XCTAssertFalse(p1.closed);
    XCTAssertEqual(e.currentOrdinal, 1);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 2ND BOND · P1");
    XCTAssertEqualObjects(e.hintMessage, @"Hold the bond lever (Space) over P1");
    XCTAssertTrue(e.lastBond != nil);
    XCTAssertEqual([e.lastBond netIndex], 0);
    XCTAssertEqual([e.lastBond ordinal], 0);
    XCTAssertTrue(p1.chipPad.bonded);
    XCTAssertFalse(p1.linePad.bonded);

    // Second bond closes P1 and advances to P2.
    XCTAssertTrue(BMTestRunBond(e));
    XCTAssertTrue(p1.closed);
    XCTAssertEqual(p1.bonds.count, 2u);
    XCTAssertTrue(p1.linePad.bonded);
    XCTAssertGreaterThan(p1.resistanceMOhm, 0.0);
    XCTAssertEqual(e.selectedNetIndex, 1);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · P2");
    BMLogEntry *netClosed = BMFFLastLogContaining(e.session.log, @"Net closed · ");
    XCTAssertNotNil(netClosed);
    XCTAssertTrue([netClosed.message hasSuffix:@"next P2"]);
    XCTAssertEqualObjects(netClosed.netLabel, @"P1");
    XCTAssertFalse([e allNetsClosed]);
    XCTAssertEqualObjects([e interlockReason], @"");

    // Close P2 as well.
    XCTAssertTrue(BMTestRunBond(e));
    XCTAssertEqual(e.selectedNetIndex, 1);
    XCTAssertEqual(e.currentOrdinal, 1);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 2ND BOND · P2");
    XCTAssertTrue(BMTestRunBond(e));
    XCTAssertTrue(p2.closed);
    XCTAssertEqual(p2.bonds.count, 2u);
    XCTAssertEqual(e.session.bonds.count, 4u);
    XCTAssertTrue([e allNetsClosed]);
    XCTAssertEqualObjects(e.statusMessage, @"ALL CONTACTS CLOSED");
    XCTAssertEqualObjects(e.hintMessage, @"Place another contact (P) or remove one (R) to rework");
    XCTAssertEqualWithAccuracy(e.session.yieldPercent, 100.0, 1e-9);

    BMLogEntry *allClosed = BMFFLastLogContaining(e.session.log, @"All contacts closed");
    XCTAssertNotNil(allClosed);
    NSString *expected = [NSString stringWithFormat:@"All contacts closed · yield %.1f%% · cryostat interlock released", e.session.yieldPercent];
    XCTAssertEqualObjects(allClosed.message, expected);

    // FF-01 is not superconducting: the cryostat stays gated even with every contact closed.
    XCTAssertFalse(e.session.sample.superconducting);
    XCTAssertFalse([e startCooldown]);
    BMLogEntry *gate = BMFFLastLogContaining(e.session.log, @"not a superconducting device");
    XCTAssertNotNil(gate);
    XCTAssertFalse(e.cryostatRunning);
    XCTAssertNotEqual(e.state, BMMachineStateCooling);
}

#pragma mark - Removal and rework

- (void)testFreeformRemoveReindexesAndDiscardsBonds {
    BMSimulationEngine *e = BMFFEngine();
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(-1.0, -0.5)]); // P1
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.0, 0.5)]);   // P2
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(1.0, -0.5)]);  // P3
    BMSample *sample = e.session.sample;
    BMNet *p1 = sample.nets[0];
    BMNet *p2 = sample.nets[1];
    BMNet *p3 = sample.nets[2];
    XCTAssertEqualObjects(p3.label, @"P3");

    // Close P1 completely, then lay down only P2's first bond.
    [e selectNetAtIndex:0];
    BMFFCloseCurrentContact(e);
    XCTAssertTrue(p1.closed);
    XCTAssertEqual(p1.bonds.count, 2u);
    XCTAssertEqual(e.selectedNetIndex, 1, @"Closing P1 advanced to P2");
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertTrue(BMTestRunBond(e));
    XCTAssertEqual(p2.bonds.count, 1u);
    XCTAssertEqual(e.currentOrdinal, 1);
    XCTAssertEqual(e.session.bonds.count, 3u);
    BMBond *p2First = e.lastBond;
    XCTAssertNotNil(p2First);
    XCTAssertEqual([p2First netIndex], 1);
    XCTAssertEqual([p1.bonds[0] netIndex], 0);
    XCTAssertEqual([p1.bonds[1] netIndex], 0);

    // Invalid indices are rejected without touching the sample.
    XCTAssertFalse([e removeFreeformContactAtIndex:-1]);
    XCTAssertFalse([e removeFreeformContactAtIndex:3]);
    XCTAssertFalse([e removeFreeformContactAtIndex:NSIntegerMax]);
    XCTAssertEqual(sample.nets.count, 3u);

    // Removing P1 discards both of its bonds, shifts P2's bond down, and keeps selection on P2 mid-sequence.
    XCTAssertTrue([e removeFreeformContactAtIndex:0]);
    XCTAssertEqual(sample.nets.count, 2u);
    XCTAssertEqualObjects([sample.nets[0] label], @"P2");
    XCTAssertEqualObjects([sample.nets[0] identifier], @"N01");
    XCTAssertEqual([sample.nets[0] index], 0);
    XCTAssertEqual([[sample.nets[0] chipPad] netIndex], 0);
    XCTAssertEqualObjects([sample.nets[1] label], @"P3");
    XCTAssertEqualObjects([sample.nets[1] identifier], @"N02");
    XCTAssertEqual([sample.nets[1] index], 1);
    XCTAssertEqual([[sample.nets[1] chipPad] netIndex], 1);
    XCTAssertEqual(e.session.bonds.count, 1u);
    XCTAssertEqual(e.session.bonds.firstObject, p2First);
    XCTAssertEqual([p2First netIndex], 0, @"Later bond is re-indexed");
    XCTAssertTrue(e.lastBond == p2First, @"Unrelated lastBond is kept");
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 1);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 2ND BOND · P2");
    BMLogEntry *firstRemove = BMFFLastLogContaining(e.session.log, @"Contact P1 removed");
    XCTAssertNotNil(firstRemove);
    XCTAssertEqualObjects(firstRemove.message, @"Contact P1 removed · 2 bonds discarded");
    XCTAssertEqualObjects(firstRemove.netLabel, @"P1");

    // Removing P2 clears lastBond (it belonged to the removed contact) and selects P3.
    XCTAssertTrue([e removeFreeformContactAtIndex:0]);
    XCTAssertEqual(sample.nets.count, 1u);
    XCTAssertEqual(e.session.bonds.count, 0u);
    XCTAssertNil(e.lastBond);
    XCTAssertEqualObjects([sample.nets[0] label], @"P3");
    XCTAssertEqualObjects([sample.nets[0] identifier], @"N01");
    XCTAssertEqual([sample.nets[0] index], 0);
    XCTAssertEqual([[sample.nets[0] linePad] netIndex], 0);
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · P3");
    BMLogEntry *secondRemove = BMFFLastLogContaining(e.session.log, @"Contact P2 removed");
    XCTAssertEqualObjects(secondRemove.message, @"Contact P2 removed · 1 bond discarded");

    // Removing the final, unbonded contact empties the die and returns to the no-contact state.
    XCTAssertTrue([e removeFreeformContactAtIndex:0]);
    XCTAssertEqual(sample.nets.count, 0u);
    XCTAssertEqual(e.session.bonds.count, 0u);
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertFalse([e allNetsClosed]);
    XCTAssertEqualObjects(e.statusMessage, @"FREEFORM · NO CONTACTS");
    XCTAssertEqualObjects(e.hintMessage, @"Place a contact on the die (P), then hold Space to bond");
    XCTAssertEqualObjects([e interlockReason], @"Place a contact on the chip first");
    BMLogEntry *thirdRemove = BMFFLastLogContaining(e.session.log, @"Contact P3 removed");
    XCTAssertEqualObjects(thirdRemove.message, @"Contact P3 removed");
    XCTAssertFalse([e removeFreeformContactAtIndex:0]);
    XCTAssertFalse([e removeFreeformContactAtIndex:-1]);

    // A contact can be placed and bonded again after removal (rebond flow).
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.4, 0.4)]);
    XCTAssertEqualObjects([sample.nets[0] label], @"P1", @"Labels restart from P1 after clearing the chip");
    XCTAssertEqualObjects([sample.nets[0] identifier], @"N01");
    XCTAssertEqualObjects([e nextFreeformLabel], @"P2");
    BMFFCloseCurrentContact(e);
    XCTAssertTrue([sample.nets[0] closed]);
    XCTAssertEqualObjects(e.statusMessage, @"ALL CONTACTS CLOSED");
    XCTAssertTrue([e allNetsClosed]);
}

- (void)testFreeformRemoveBlockedWhileBonding {
    BMSimulationEngine *e = BMFFEngine();
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.0, 0.0)]);
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.8, 0.0)]);
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(-0.8, 0.0)], @"");
    XCTAssertTrue([e beginBond]);
    BMTestAdvance(e, 0.10);
    XCTAssertTrue(e.bonding);

    // Neither removing nor adding is allowed mid-bond.
    XCTAssertFalse([e removeFreeformContactAtIndex:0]);
    XCTAssertFalse([e removeFreeformContactAtIndex:1]);
    XCTAssertEqual(e.session.sample.nets.count, 2u);
    XCTAssertEqualObjects([e freeformPlacementIssueAtPointMM:CGPointMake(-0.8, 0.0)], @"Bond sequence in progress");
    XCTAssertFalse([e addFreeformContactAtPointMM:CGPointMake(-0.8, 0.0)]);
    XCTAssertEqual(e.session.sample.nets.count, 2u);
    BMLogEntry *rejected = BMFFLastLogContaining(e.session.log, @"Contact not placed");
    XCTAssertEqualObjects(rejected.message, @"Contact not placed · Bond sequence in progress");

    // Aborting restores removal.
    [e abortBond];
    XCTAssertFalse(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertTrue([e removeFreeformContactAtIndex:1]);
    XCTAssertEqual(e.session.sample.nets.count, 1u);
}

#pragma mark - Fault recovery and Looping

- (void)testFreeformRemoveRecoversContactFaultsOnly {
    // Bond-only fault: adding a contact clears it and returns to Ready.
    BMSimulationEngine *e = BMFFEngine();
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(-0.8, 0.0)]);
    e.state = BMMachineStateFault;
    e.faults = BMFaultCodeBond;
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.8, 0.0)]);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertEqual(e.session.sample.nets.count, 2u);
    XCTAssertEqual(e.selectedNetIndex, 1, @"Adding after a fault selects the new contact");

    // Wire-only fault: removal clears it too.
    e.state = BMMachineStateFault;
    e.faults = BMFaultCodeWire;
    XCTAssertTrue([e removeFreeformContactAtIndex:0]);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual(e.faults, BMFaultCodeNone);
    XCTAssertEqual(e.session.sample.nets.count, 1u);

    // A non-contact fault bit keeps the machine in Fault for both add and remove.
    BMSimulationEngine *f = BMFFEngine();
    XCTAssertTrue([f addFreeformContactAtPointMM:CGPointMake(-0.8, 0.0)]);
    f.state = BMMachineStateFault;
    f.faults = BMFaultCodeBond | BMFaultCodeTemperature;
    XCTAssertTrue([f addFreeformContactAtPointMM:CGPointMake(0.8, 0.0)]);
    XCTAssertEqual(f.state, BMMachineStateFault);
    XCTAssertEqual(f.faults, (BMFaultCode)(BMFaultCodeBond | BMFaultCodeTemperature));
    XCTAssertTrue([f removeFreeformContactAtIndex:0]);
    XCTAssertEqual(f.state, BMMachineStateFault);
    XCTAssertEqual(f.faults, (BMFaultCode)(BMFaultCodeBond | BMFaultCodeTemperature));
    XCTAssertEqual(f.session.sample.nets.count, 1u);

    // Outside Fault, contact bits are untouched.
    BMSimulationEngine *g = BMFFEngine();
    XCTAssertTrue([g addFreeformContactAtPointMM:CGPointMake(-0.8, 0.0)]);
    g.faults = BMFaultCodeBond;
    XCTAssertTrue([g addFreeformContactAtPointMM:CGPointMake(0.8, 0.0)]);
    XCTAssertEqual(g.state, BMMachineStateReady);
    XCTAssertEqual(g.faults, BMFaultCodeBond, @"Only a Fault state is recovered");
    XCTAssertTrue([g removeFreeformContactAtIndex:1]);
    XCTAssertEqual(g.faults, BMFaultCodeBond);
}

- (void)testFreeformRemoveDuringLoopingReturnsToReady {
    BMSimulationEngine *e = BMFFEngine();
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(-0.8, 0.0)]);
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.8, 0.0)]);
    [e selectNetAtIndex:0];

    // First bond finishes and the stage is indexing to the line pad.
    BMFFRunBondToLooping(e);
    XCTAssertEqual(e.state, BMMachineStateLooping);
    XCTAssertTrue(e.looping);
    XCTAssertEqual(e.currentOrdinal, 1);
    BMBond *firstBond = e.lastBond;
    XCTAssertNotNil(firstBond);
    XCTAssertEqual([firstBond netIndex], 0);
    XCTAssertEqual(e.session.bonds.count, 1u);
    XCTAssertEqualObjects(e.statusMessage, @"INDEXING");

    // Removing the bonding contact clears lastBond, discards its bond and stops indexing.
    XCTAssertTrue([e removeFreeformContactAtIndex:0]);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertFalse(e.looping);
    XCTAssertNil(e.lastBond);
    XCTAssertEqual(e.session.bonds.count, 0u);
    XCTAssertEqual(e.session.sample.nets.count, 1u);
    XCTAssertEqualObjects([e.session.sample.nets[0] label], @"P2");
    XCTAssertEqualObjects([e.session.sample.nets[0] identifier], @"N01");
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · P2");
    BMNet *remaining = e.session.sample.nets[0];
    XCTAssertEqualWithAccuracy(e.toolTargetMM.x, remaining.chipPad.stagePoint.x, 1e-9);
    XCTAssertEqualWithAccuracy(e.toolTargetMM.y, remaining.chipPad.stagePoint.y, 1e-9);
    BMLogEntry *removed = BMFFLastLogContaining(e.session.log, @"Contact P1 removed");
    XCTAssertEqualObjects(removed.message, @"Contact P1 removed · 1 bond discarded");

    // Removing a different contact mid-loop also stops indexing and resumes the open contact.
    BMSimulationEngine *e2 = BMFFEngine();
    XCTAssertTrue([e2 addFreeformContactAtPointMM:CGPointMake(-0.8, 0.0)]);
    XCTAssertTrue([e2 addFreeformContactAtPointMM:CGPointMake(0.8, 0.0)]);
    [e2 selectNetAtIndex:0];
    BMFFRunBondToLooping(e2);
    XCTAssertEqual(e2.state, BMMachineStateLooping);
    XCTAssertTrue([e2 removeFreeformContactAtIndex:1]);
    XCTAssertEqual(e2.state, BMMachineStateReady);
    XCTAssertFalse(e2.looping);
    XCTAssertEqual(e2.session.sample.nets.count, 1u);
    XCTAssertEqual(e2.selectedNetIndex, 0);
    XCTAssertEqual(e2.currentOrdinal, 1, @"P1 still has one bond on the tool");
    XCTAssertEqual(e2.session.bonds.count, 1u);
    XCTAssertNotNil(e2.lastBond);
    XCTAssertEqualObjects(e2.statusMessage, @"READY · 2ND BOND · P1");
}

#pragma mark - Persistence across unload / reload

- (void)testFreeformLoadCarriesContactsAndResetsBondState {
    BMSimulationEngine *e = BMFFEngine();
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.5, 0.5)]);
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(-0.5, -0.25)]);
    [e selectNetAtIndex:0];
    XCTAssertTrue(BMTestRunBond(e));
    XCTAssertEqual(e.session.bonds.count, 1u);

    // Unload: vacuum is released and the stage clears.
    [e unloadSample];
    XCTAssertFalse(e.sampleLoaded);
    XCTAssertFalse(e.vacuumOn);
    XCTAssertFalse(e.heaterOn);
    XCTAssertEqual(e.state, BMMachineStateIdle);
    [e toggleVacuum];
    BMTestAdvance(e, 5.0);
    XCTAssertGreaterThan(e.vacuumInHg, 20.0);

    // Loading a fresh FF-01 object carries the placed contacts from the current FF-01 session.
    BMSample *fresh = [BMSampleLibrary freeformSample];
    XCTAssertEqual(fresh.nets.count, 0u);
    XCTAssertTrue([e loadSample:fresh]);
    BMSample *loaded = e.session.sample;
    XCTAssertEqual(loaded, fresh);
    XCTAssertEqual(loaded.nets.count, 2u);
    XCTAssertEqualObjects([loaded.nets[0] label], @"P1");
    XCTAssertEqualWithAccuracy([[loaded.nets[0] chipPad] stagePoint].x, 0.5, 1e-9);
    XCTAssertEqualWithAccuracy([[loaded.nets[0] chipPad] stagePoint].y, 0.5, 1e-9);
    XCTAssertEqualObjects([loaded.nets[1] label], @"P2");
    XCTAssertEqualWithAccuracy([[loaded.nets[1] chipPad] stagePoint].x, -0.5, 1e-9);
    XCTAssertEqualWithAccuracy([[loaded.nets[1] chipPad] stagePoint].y, -0.25, 1e-9);
    XCTAssertEqualWithAccuracy([[loaded.nets[1] linePad] stagePoint].x, -3.05, 1e-9);
    XCTAssertEqual([loaded.nets[1] index], 1);
    XCTAssertEqualObjects([loaded.nets[1] identifier], @"N02");

    // Bond state is reset.
    XCTAssertTrue(e.sampleLoaded);
    XCTAssertEqual(e.state, BMMachineStateHeating);
    XCTAssertTrue(e.heaterOn);
    XCTAssertEqual(e.session.bonds.count, 0u);
    XCTAssertEqual(e.selectedNetIndex, 0);
    XCTAssertEqual(e.currentOrdinal, 0);
    XCTAssertNil(e.lastBond);
    for (BMNet *net in loaded.nets) {
        XCTAssertFalse(net.closed);
        XCTAssertEqual(net.bonds.count, 0u);
        XCTAssertFalse(net.chipPad.bonded);
        XCTAssertFalse(net.linePad.bonded);
        XCTAssertFalse(net.stitchPad.bonded);
    }
    BMFFWaitReady(e);
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · P1");
    XCTAssertTrue([e canBond]);

    // Reloading after a different die was on the stage starts from a blank chip.
    [e unloadSample];
    [e toggleVacuum];
    BMTestAdvance(e, 5.0);
    XCTAssertTrue([e loadSample:[BMSampleLibrary sampleWithIdentifier:@"SQ-01"]]);
    XCTAssertEqual(e.session.sample.nets.count, 12u);
    XCTAssertFalse(e.session.sample.freeform);
    [e unloadSample];
    [e toggleVacuum];
    BMTestAdvance(e, 5.0);
    XCTAssertTrue([e loadSample:[BMSampleLibrary freeformSample]]);
    XCTAssertEqual(e.session.sample.nets.count, 0u, @"Previous FF-01 contacts were not on the stage");
    BMFFWaitReady(e);
    XCTAssertEqualObjects(e.statusMessage, @"FREEFORM · NO CONTACTS");
}

- (void)testFreeformLoadSessionStartsBlank {
    BMSimulationEngine *e = BMFFEngine();
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.5, 0.5)]);
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(-0.5, -0.5)]);
    XCTAssertEqual(e.session.sample.nets.count, 2u);

    // Loading an explicit fresh session adopts it verbatim (no contact carry-over).
    BMSession *fresh = [BMSampleLibrary newSessionWithSample:[BMSampleLibrary freeformSample]
                                                      recipe:[BMRecipeLibrary defaultRecipe]];
    [e loadSession:fresh];
    XCTAssertEqual(e.session, fresh);
    XCTAssertEqual(e.session.sample.nets.count, 0u);
    XCTAssertTrue([e isFreeformSample]);
    XCTAssertEqualObjects([e nextFreeformLabel], @"P1");
    // The un-adopted library sample is untouched.
    XCTAssertEqual([BMSampleLibrary freeformSample].nets.count, 0u);
}

#pragma mark - Microscope freeform UI

- (void)testMicroscopeToolbarLayoutAndVisibility {
    BMMicroscopeView *m = [[BMMicroscopeView alloc] initWithFrame:NSMakeRect(0, 0, 600, 400)];
    BMSimulationEngine *fixed = BMTestEngineReady(@"SQ-01");
    m.engine = fixed;
    XCTAssertFalse([m isFreeformActive]);
    XCTAssertFalse([m toolbarVisible]);
    XCTAssertFalse([m handleFreeformClickAtViewPoint:NSMakePoint(300, 200)]);

    BMSimulationEngine *ff = BMFFEngine();
    m.engine = ff;
    XCTAssertTrue([m isFreeformActive]);
    XCTAssertTrue([m toolbarVisible]);
    NSRect bar = [m freeformToolbarRect];
    XCTAssertEqualWithAccuracy(bar.origin.x, 159.0, 1e-9);
    XCTAssertEqualWithAccuracy(bar.origin.y, 18.0, 1e-9);
    XCTAssertEqualWithAccuracy(bar.size.width, 282.0, 1e-9);
    XCTAssertEqualWithAccuracy(bar.size.height, 36.0, 1e-9);

    CGFloat segW = (282.0 - 10.0) / 3.0;
    for (NSInteger t = 0; t < 3; t++) {
        NSRect seg = [m toolbarRectForTool:(BMFreeformTool)t];
        XCTAssertEqualWithAccuracy(seg.origin.x, 159.0 + 5.0 + t * segW, 1e-9, @"segment %ld x", (long)t);
        XCTAssertEqualWithAccuracy(seg.origin.y, 23.0, 1e-9);
        XCTAssertEqualWithAccuracy(seg.size.width, segW, 1e-9);
        XCTAssertEqualWithAccuracy(seg.size.height, 26.0, 1e-9);
    }
    XCTAssertEqualWithAccuracy(NSMaxX([m toolbarRectForTool:BMFreeformToolSelect]), NSMinX([m toolbarRectForTool:BMFreeformToolPlace]), 1e-9);
    XCTAssertEqualWithAccuracy(NSMaxX([m toolbarRectForTool:BMFreeformToolPlace]), NSMinX([m toolbarRectForTool:BMFreeformToolRemove]), 1e-9);
    XCTAssertEqualWithAccuracy(NSMaxX([m toolbarRectForTool:BMFreeformToolRemove]), 159.0 + 282.0 - 5.0, 1e-9);

    // Hiding the HUD hides the toolbar but keeps freeform mode active.
    m.showHUD = NO;
    XCTAssertFalse([m toolbarVisible]);
    XCTAssertTrue([m isFreeformActive]);
    m.showHUD = YES;
    XCTAssertTrue([m toolbarVisible]);

    // A different toolbar width tracks the view bounds.
    m.frame = NSMakeRect(0, 0, 500, 400);
    NSRect bar2 = [m freeformToolbarRect];
    XCTAssertEqualWithAccuracy(bar2.origin.x, 109.0, 1e-9);
    XCTAssertEqualWithAccuracy(bar2.origin.y, 18.0, 1e-9);
    XCTAssertEqualWithAccuracy(bar2.size.width, 282.0, 1e-9);

    // Rendering the toolbar and die produces a varied image; hidden HUD changes the output.
    m.frame = NSMakeRect(0, 0, 600, 400);
    BMTestHostViewSized(m, NSMakeSize(600, 400));
    NSBitmapImageRep *withBar = BMTestRenderView(m);
    XCTAssertTrue(BMTestBitmapHasVariation(withBar));
    m.showHUD = NO;
    NSBitmapImageRep *noBar = BMTestRenderView(m);
    XCTAssertNotEqualObjects(BMTestBitmapDigest(withBar), BMTestBitmapDigest(noBar), @"Toolbar changes the rendered pixels");
    m.showHUD = YES;
    XCTAssertEqualObjects(BMTestBitmapDigest(withBar), BMTestBitmapDigest(BMTestRenderView(m)), @"Rendering is deterministic");
}

- (void)testMicroscopeFreeformClickPlacementAndRemoval {
    BMMicroscopeView *m = [[BMMicroscopeView alloc] initWithFrame:NSMakeRect(0, 0, 600, 400)];
    BMTestHostViewSized(m, NSMakeSize(600, 400));
    BMSimulationEngine *e = BMFFEngine();
    m.engine = e;

    // Coordinate helpers: default zoom 45 → base scale for a 600×400 view.
    CGFloat expectedScale = MIN((600.0 - 96.0) / 13.2, (400.0 - 104.0) / 9.2);
    XCTAssertEqualWithAccuracy([m scale], expectedScale, 1e-6);
    NSPoint c = [m stageCenter];
    XCTAssertEqualWithAccuracy(c.x, 300.0, 1e-9);
    XCTAssertEqualWithAccuracy(c.y, 196.0, 1e-9);

    NSMutableArray<NSString *> *messages = [NSMutableArray array];
    __block NSInteger messageCount = 0;
    m.onFreeformMessage = ^(NSString *message) {
        messageCount += 1;
        [messages addObject:message];
    };

    // Select mode never places or removes.
    XCTAssertEqual(m.freeformTool, BMFreeformToolSelect);
    XCTAssertFalse([m handleFreeformClickAtViewPoint:NSMakePoint(300, 196)]);
    XCTAssertEqual(messageCount, 0);
    XCTAssertEqual(e.session.sample.nets.count, 0u);

    // Place mode: a click at (+0.50, −0.25) mm adds P1.
    m.freeformTool = BMFreeformToolPlace;
    NSPoint p1 = [m viewPointForMM:CGPointMake(0.5, -0.25)];
    XCTAssertEqualWithAccuracy(p1.x, 300.0 + 0.5 * expectedScale, 1e-6);
    XCTAssertEqualWithAccuracy(p1.y, 196.0 - 0.25 * expectedScale, 1e-6);
    XCTAssertTrue([m handleFreeformClickAtViewPoint:p1]);
    XCTAssertEqual(e.session.sample.nets.count, 1u);
    BMNet *n1 = e.session.sample.nets[0];
    XCTAssertEqualObjects(n1.label, @"P1");
    XCTAssertEqualWithAccuracy(n1.chipPad.stagePoint.x, 0.5, 1e-3);
    XCTAssertEqualWithAccuracy(n1.chipPad.stagePoint.y, -0.25, 1e-3);
    XCTAssertEqualObjects(messages.lastObject, @"P1 placed · X +0.50 · Y -0.25 mm · hold Space to bond");
    XCTAssertEqual(messageCount, 1);

    // A duplicate click on the same spot is rejected with the spacing issue.
    XCTAssertFalse([m handleFreeformClickAtViewPoint:p1]);
    XCTAssertEqual(e.session.sample.nets.count, 1u);
    XCTAssertEqualObjects(messages.lastObject, @"Too close to P1 · keep 0.45 mm spacing");
    XCTAssertEqual(messageCount, 2);

    // Outside the usable die area.
    XCTAssertFalse([m handleFreeformClickAtViewPoint:[m viewPointForMM:CGPointMake(1.9, 0.0)]]);
    XCTAssertEqualObjects(messages.lastObject, @"Place contacts inside the die");
    XCTAssertEqual(e.session.sample.nets.count, 1u);

    // Placement issue helper mirrors the engine.
    XCTAssertEqualObjects([m placementIssueAtViewPoint:p1], @"Too close to P1 · keep 0.45 mm spacing");
    XCTAssertEqualObjects([m placementIssueAtViewPoint:[m viewPointForMM:CGPointMake(-0.9, 0.6)]], @"");

    // Second contact.
    NSPoint p2 = [m viewPointForMM:CGPointMake(-0.9, 0.6)];
    XCTAssertTrue([m handleFreeformClickAtViewPoint:p2]);
    XCTAssertEqual(e.session.sample.nets.count, 2u);
    XCTAssertEqualObjects([e.session.sample.nets[1] label], @"P2");
    XCTAssertEqualObjects(messages.lastObject, @"P2 placed · X -0.90 · Y +0.60 mm · hold Space to bond");
    XCTAssertEqual(messageCount, 4);

    // Removing requires Remove mode; clicking empty die space explains what to do.
    m.freeformTool = BMFreeformToolRemove;
    XCTAssertFalse([m handleFreeformClickAtViewPoint:[m viewPointForMM:CGPointMake(1.4, 1.4)]]);
    XCTAssertEqualObjects(messages.lastObject, @"Click a contact pad to remove it");
    XCTAssertEqual(e.session.sample.nets.count, 2u);

    // Clicking P1's chip pad removes P1 and reports it.
    NSRect r1 = [m rectForPad:n1.chipPad];
    XCTAssertEqualWithAccuracy(NSMidX(r1), p1.x, 1e-6);
    XCTAssertEqualWithAccuracy(NSMidY(r1), p1.y, 1e-6);
    XCTAssertEqualWithAccuracy(NSWidth(r1), 0.22 * expectedScale, 1e-6);
    XCTAssertEqualWithAccuracy(NSHeight(r1), 0.28 * expectedScale, 1e-6);
    XCTAssertTrue([m handleFreeformClickAtViewPoint:NSMakePoint(NSMidX(r1), NSMidY(r1))]);
    XCTAssertEqual(e.session.sample.nets.count, 1u);
    XCTAssertEqualObjects([e.session.sample.nets[0] label], @"P2");
    XCTAssertEqualObjects([e.session.sample.nets[0] identifier], @"N01");
    XCTAssertEqualObjects(messages.lastObject, @"P1 removed · switch to Place (P) to add another");

    // Hovering the P2 line pad and clicking removes it via its mirrored line pad.
    BMNet *remaining = e.session.sample.nets[0];
    BMPad *linePad = remaining.linePad;
    NSRect rLine = [m rectForPad:linePad];
    XCTAssertLessThan(NSMidX(rLine), 300.0, @"P2 sits on the left half so its line pad is mirrored to x = −3.05 mm");
    XCTAssertEqualWithAccuracy(NSMidX(rLine), 300.0 - 3.05 * expectedScale, 1e-6);
    BMPad *hit = [m padAtViewPoint:NSMakePoint(NSMidX(rLine), NSMidY(rLine))];
    XCTAssertTrue(hit == linePad);
    XCTAssertTrue([m handleFreeformClickAtViewPoint:NSMakePoint(NSMidX(rLine), NSMidY(rLine))]);
    XCTAssertEqual(e.session.sample.nets.count, 0u);
    XCTAssertEqualObjects(messages.lastObject, @"P2 removed · switch to Place (P) to add another");

    // padAtViewPoint returns nil away from any pad.
    XCTAssertNil([m padAtViewPoint:NSMakePoint(20, 380)]);
    XCTAssertEqualObjects([m placementIssueAtViewPoint:NSMakePoint(300, 196)], @"");
    // With no engine the placement issue reports no session.
    m.engine = nil;
    XCTAssertEqualObjects([m placementIssueAtViewPoint:NSMakePoint(300, 196)], @"No session");
    XCTAssertFalse([m handleFreeformClickAtViewPoint:NSMakePoint(300, 196)]);
}

- (void)testMicroscopeMouseDownToolbarPadSelectPanAndZoom {
    BMMicroscopeView *m = [[BMMicroscopeView alloc] initWithFrame:NSMakeRect(0, 0, 600, 400)];
    BMTestHostViewSized(m, NSMakeSize(600, 400));
    BMSimulationEngine *e = BMFFEngine();
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(-0.8, 0.3)]);
    XCTAssertTrue([e addFreeformContactAtPointMM:CGPointMake(0.8, -0.3)]);
    [e selectNetAtIndex:0];
    m.engine = e;

    NSMutableArray<NSNumber *> *changes = [NSMutableArray array];
    m.onFreeformToolChange = ^(BMFreeformTool tool) {
        [changes addObject:@(tool)];
    };

    // Clicking toolbar segments selects the tool and fires the change callback once.
    NSRect placeRect = [m toolbarRectForTool:BMFreeformToolPlace];
    [m mouseDown:BMFakeMouseInView(m, NSMakePoint(NSMidX(placeRect), NSMidY(placeRect)), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(m.freeformTool, BMFreeformToolPlace);
    XCTAssertEqual(changes.count, 1u);
    XCTAssertEqual([changes.lastObject integerValue], BMFreeformToolPlace);

    // Re-clicking the active segment does not fire the callback again.
    [m mouseDown:BMFakeMouseInView(m, NSMakePoint(NSMidX(placeRect), NSMidY(placeRect)), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(changes.count, 1u);

    NSRect removeRect = [m toolbarRectForTool:BMFreeformToolRemove];
    [m mouseDown:BMFakeMouseInView(m, NSMakePoint(NSMidX(removeRect), NSMidY(removeRect)), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(m.freeformTool, BMFreeformToolRemove);
    XCTAssertEqual(changes.count, 2u);
    XCTAssertEqual([changes.lastObject integerValue], BMFreeformToolRemove);

    NSRect selectRect = [m toolbarRectForTool:BMFreeformToolSelect];
    [m mouseDown:BMFakeMouseInView(m, NSMakePoint(NSMidX(selectRect), NSMidY(selectRect)), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(m.freeformTool, BMFreeformToolSelect);
    XCTAssertEqual(changes.count, 3u);
    XCTAssertEqual([changes.lastObject integerValue], BMFreeformToolSelect);

    // In Place mode, a mouseDown on the die places a contact.
    m.freeformTool = BMFreeformToolPlace;
    NSPoint placePoint = [m viewPointForMM:CGPointMake(0.0, -0.9)];
    [m mouseDown:BMFakeMouseInView(m, placePoint, NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(e.session.sample.nets.count, 3u);
    XCTAssertEqualObjects([e.session.sample.nets[2] label], @"P3");
    m.freeformTool = BMFreeformToolSelect;

    // In Select mode, clicking a pad selects its net.
    XCTAssertEqual(e.selectedNetIndex, 2, @"Placing P3 moved selection to the new contact");
    BMNet *second = e.session.sample.nets[1];
    NSRect chip2 = [m rectForPad:second.chipPad];
    [m mouseDown:BMFakeMouseInView(m, NSMakePoint(NSMidX(chip2), NSMidY(chip2)), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(e.selectedNetIndex, 1);
    XCTAssertEqual(e.currentOrdinal, 0);

    // Clicking empty space starts a pan drag.
    m.panX = 0.0;
    m.panY = 0.0;
    NSPoint start = NSMakePoint(40, 360);
    [m mouseDown:BMFakeMouseInView(m, start, NSEventTypeLeftMouseDown, 1, 0)];
    [m mouseDragged:BMFakeMouseInView(m, NSMakePoint(70, 340), NSEventTypeLeftMouseDragged, 1, 0)];
    XCTAssertEqualWithAccuracy(m.panX, 30.0, 1e-6);
    XCTAssertEqualWithAccuracy(m.panY, -20.0, 1e-6);
    [m mouseDragged:BMFakeMouseInView(m, NSMakePoint(80, 345), NSEventTypeLeftMouseDragged, 1, 0)];
    XCTAssertEqualWithAccuracy(m.panX, 40.0, 1e-6);
    XCTAssertEqualWithAccuracy(m.panY, -15.0, 1e-6);
    [m mouseUp:BMFakeMouseInView(m, NSMakePoint(80, 345), NSEventTypeLeftMouseUp, 1, 0)];
    [m mouseDragged:BMFakeMouseInView(m, NSMakePoint(200, 200), NSEventTypeLeftMouseDragged, 1, 0)];
    XCTAssertEqualWithAccuracy(m.panX, 40.0, 1e-6, @"Dragging stops after mouseUp");

    // Double-click resets zoom and pan.
    m.zoom = 80.0;
    [m mouseDown:BMFakeMouseInView(m, NSMakePoint(40, 360), NSEventTypeLeftMouseDown, 2, 0)];
    XCTAssertEqualWithAccuracy(m.zoom, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(m.panX, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(m.panY, 0.0, 1e-9);

    // Hover updates the pad under the cursor.
    [m mouseMoved:BMFakeMouseInView(m, NSMakePoint(NSMidX(chip2), NSMidY(chip2)), NSEventTypeMouseMoved, 0, 0)];
    XCTAssertTrue([m valueForKey:@"hoverPad"] == second.chipPad);
    [m mouseExited:BMFakeMouseInView(m, NSMakePoint(5, 5), NSEventTypeMouseExited, 0, 0)];
    XCTAssertNil([m valueForKey:@"hoverPad"]);

    // Hidden toolbar: clicking its former location does not change the tool.
    m.showHUD = NO;
    NSInteger before = (NSInteger)changes.count;
    m.freeformTool = BMFreeformToolSelect;
    before = (NSInteger)changes.count;
    [m mouseDown:BMFakeMouseInView(m, NSMakePoint(NSMidX(removeRect), NSMidY(removeRect)), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(m.freeformTool, BMFreeformToolSelect);
    XCTAssertEqual((NSInteger)changes.count, before);
    m.showHUD = YES;
}

- (void)testMicroscopeZoomPanKeysAndScroll {
    BMMicroscopeView *m = [[BMMicroscopeView alloc] initWithFrame:NSMakeRect(0, 0, 600, 400)];
    BMTestHostViewSized(m, NSMakeSize(600, 400));
    m.engine = BMFFEngine();

    XCTAssertEqualWithAccuracy(m.zoom, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(m.focus, 1.0, 1e-9);

    // Keyboard zoom.
    [m keyDown:BMFakeKey(@"+", 24, 0, NO)];
    XCTAssertEqualWithAccuracy(m.zoom, 50.0, 1e-9);
    [m keyDown:BMFakeKey(@"=", 24, 0, NO)];
    XCTAssertEqualWithAccuracy(m.zoom, 55.0, 1e-9);
    [m keyDown:BMFakeKey(@"-", 27, 0, NO)];
    XCTAssertEqualWithAccuracy(m.zoom, 50.0, 1e-9);
    [m keyDown:BMFakeKey(@"_", 27, NSEventModifierFlagShift, NO)];
    XCTAssertEqualWithAccuracy(m.zoom, 45.0, 1e-9);
    for (NSInteger i = 0; i < 30; i++) [m keyDown:BMFakeKey(@"+", 24, 0, NO)];
    XCTAssertEqualWithAccuracy(m.zoom, 120.0, 1e-9, @"Clamped at 120×");
    for (NSInteger i = 0; i < 40; i++) [m keyDown:BMFakeKey(@"-", 27, 0, NO)];
    XCTAssertEqualWithAccuracy(m.zoom, 28.0, 1e-9, @"Clamped at 28×");
    [m keyDown:BMFakeKey(@"0", 29, 0, NO)];
    XCTAssertEqualWithAccuracy(m.zoom, 45.0, 1e-9);

    // Scroll zooms around the cursor (the point under the cursor stays fixed).
    NSPoint cursor = NSMakePoint(220, 260);
    CGPoint mmBefore = [m mmForViewPoint:cursor];
    BMFakeEvent *scroll = BMFakeScroll(3.0, NO, 0);
    scroll.fakeLocationInWindow = [m convertPoint:cursor toView:nil];
    [m scrollWheel:scroll];
    XCTAssertGreaterThan(m.zoom, 45.0);
    CGPoint mmAfter = [m mmForViewPoint:cursor];
    XCTAssertEqualWithAccuracy(mmAfter.x, mmBefore.x, 1e-6);
    XCTAssertEqualWithAccuracy(mmAfter.y, mmBefore.y, 1e-6);
    CGFloat zoomed = m.zoom;

    // Precise deltas are damped.
    BMFakeEvent *precise = BMFakeScroll(30.0, YES, 0);
    precise.fakeLocationInWindow = [m convertPoint:cursor toView:nil];
    [m scrollWheel:precise];
    XCTAssertGreaterThan(m.zoom, zoomed);
    XCTAssertEqualWithAccuracy(m.zoom - zoomed, 30.0 * 0.12 * 2.2, 1e-6);
    // Scroll up clamps at 120 and scroll down clamps at 28.
    for (NSInteger i = 0; i < 40; i++) {
        BMFakeEvent *up = BMFakeScroll(20.0, NO, 0);
        up.fakeLocationInWindow = [m convertPoint:cursor toView:nil];
        [m scrollWheel:up];
    }
    XCTAssertEqualWithAccuracy(m.zoom, 120.0, 1e-9);
    for (NSInteger i = 0; i < 80; i++) {
        BMFakeEvent *down = BMFakeScroll(-20.0, NO, 0);
        down.fakeLocationInWindow = [m convertPoint:cursor toView:nil];
        [m scrollWheel:down];
    }
    XCTAssertEqualWithAccuracy(m.zoom, 28.0, 1e-9);

    // Pinch magnification zooms around the cursor and clamps.
    [m resetView];
    XCTAssertEqualWithAccuracy(m.zoom, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(m.panX, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(m.panY, 0.0, 1e-9);
    CGPoint pinchMM = [m mmForViewPoint:cursor];
    BMFakeEvent *pinch = BMFakeMagnify(0.5);
    pinch.fakeLocationInWindow = [m convertPoint:cursor toView:nil];
    [m magnifyWithEvent:pinch];
    XCTAssertEqualWithAccuracy(m.zoom, 67.5, 1e-9);
    CGPoint pinchAfter = [m mmForViewPoint:cursor];
    XCTAssertEqualWithAccuracy(pinchAfter.x, pinchMM.x, 1e-6);
    XCTAssertEqualWithAccuracy(pinchAfter.y, pinchMM.y, 1e-6);
    BMFakeEvent *pinchMax = BMFakeMagnify(4.0);
    pinchMax.fakeLocationInWindow = [m convertPoint:cursor toView:nil];
    [m magnifyWithEvent:pinchMax];
    XCTAssertEqualWithAccuracy(m.zoom, 120.0, 1e-9);
    BMFakeEvent *pinchMin = BMFakeMagnify(-0.95);
    pinchMin.fakeLocationInWindow = [m convertPoint:cursor toView:nil];
    [m magnifyWithEvent:pinchMin];
    XCTAssertEqualWithAccuracy(m.zoom, 28.0, 1e-9);

    // Tick advances the animation clock and requests a redraw.
    [m resetView];
    [m tick:0.016];
    [m tick:0.016];
    XCTAssertGreaterThan([[m valueForKey:@"time"] doubleValue], 0.03);
}

#pragma mark - Root shell freeform flow

- (void)testRootFreeformLoadToastAndToolSync {
    BMRootViewController *root = BMFFRootReady();
    XCTAssertEqualObjects(root.toast.message, @"FF-01 loaded · press P or pick PLACE to add contacts");
    XCTAssertTrue([root freeformInputActive]);
    XCTAssertEqualObjects(root.engine.session.sample.identifier, @"FF-01");
    XCTAssertEqual(root.engine.session.sample.nets.count, 0u);
    XCTAssertEqualObjects(root.engine.statusMessage, @"FREEFORM · NO CONTACTS");
    XCTAssertEqual(root.microscope.freeformTool, BMFreeformToolSelect);
    XCTAssertEqual(root.focusMicroscope.freeformTool, BMFreeformToolSelect);
    XCTAssertTrue(root.microscope.engine == root.engine);
    XCTAssertTrue(root.focusMicroscope.engine == root.engine);
    XCTAssertTrue([root.microscope toolbarVisible]);
    XCTAssertTrue([root.focusMicroscope toolbarVisible]);

    // P / R / V switch the tool on both microscopes.
    BMFakeEvent *pKey = BMFakeKey(@"p", 35, 0, NO);
    XCTAssertTrue([root handleKeyDown:pKey] == nil);
    XCTAssertEqual(root.microscope.freeformTool, BMFreeformToolPlace);
    XCTAssertEqual(root.focusMicroscope.freeformTool, BMFreeformToolPlace);

    BMFakeEvent *rKey = BMFakeKey(@"r", 15, 0, NO);
    XCTAssertTrue([root handleKeyDown:rKey] == nil);
    XCTAssertEqual(root.microscope.freeformTool, BMFreeformToolRemove);
    XCTAssertEqual(root.focusMicroscope.freeformTool, BMFreeformToolRemove);

    BMFakeEvent *vKey = BMFakeKey(@"v", 9, 0, NO);
    XCTAssertTrue([root handleKeyDown:vKey] == nil);
    XCTAssertEqual(root.microscope.freeformTool, BMFreeformToolSelect);
    XCTAssertEqual(root.focusMicroscope.freeformTool, BMFreeformToolSelect);

    // Modifier-held shortcuts are passed through untouched.
    BMFakeEvent *cmdP = BMFakeKey(@"p", 35, NSEventModifierFlagCommand, NO);
    XCTAssertTrue([root handleKeyDown:cmdP] == cmdP);
    BMFakeEvent *optR = BMFakeKey(@"r", 15, NSEventModifierFlagOption, NO);
    XCTAssertTrue([root handleKeyDown:optR] == optR);
    BMFakeEvent *ctrlV = BMFakeKey(@"v", 9, NSEventModifierFlagControl, NO);
    XCTAssertTrue([root handleKeyDown:ctrlV] == ctrlV);
    XCTAssertEqual(root.microscope.freeformTool, BMFreeformToolSelect);

    // Setting the tool on the focus microscope syncs back to the main microscope.
    root.focusMicroscope.freeformTool = BMFreeformToolPlace;
    XCTAssertEqual(root.microscope.freeformTool, BMFreeformToolPlace);
    // Setting it on the main microscope syncs forward.
    root.microscope.freeformTool = BMFreeformToolRemove;
    XCTAssertEqual(root.focusMicroscope.freeformTool, BMFreeformToolRemove);

    // Esc returns the tool to Select first and keeps the event consumed.
    BMFakeEvent *esc = BMFakeKey(@"", 53, 0, NO);
    XCTAssertTrue([root handleKeyDown:esc] == nil);
    XCTAssertEqual(root.microscope.freeformTool, BMFreeformToolSelect);
    XCTAssertEqual(root.focusMicroscope.freeformTool, BMFreeformToolSelect);
    XCTAssertFalse(root.focusMode);
    // A second Esc with nothing to cancel is passed through.
    XCTAssertTrue([root handleKeyDown:esc] == esc);
}

- (void)testRootFreeformClickPlacementSpaceBondAndDelete {
    BMRootViewController *root = BMFFRootReady();
    BMSimulationEngine *e = root.engine;

    // Placing with no contact yet and pressing Space reports the interlock as a toast.
    BMFakeEvent *space = BMFakeKey(@" ", 49, 0, NO);
    XCTAssertTrue([root handleKeyDown:space] == nil);
    XCTAssertFalse(root.spaceHolding);
    XCTAssertFalse(e.bonding);
    XCTAssertEqualObjects(root.toast.message, @"Place a contact on the chip first");

    // Toolbar button on the microscope places a contact and toasts through the root callback.
    [root handleKeyDown:BMFakeKey(@"p", 35, 0, NO)];
    XCTAssertEqual(root.microscope.freeformTool, BMFreeformToolPlace);
    NSPoint placePt = [root.microscope viewPointForMM:CGPointMake(0.0, 0.0)];
    XCTAssertTrue([root.microscope handleFreeformClickAtViewPoint:placePt]);
    XCTAssertEqual(e.session.sample.nets.count, 1u);
    XCTAssertEqualObjects(root.toast.message, @"P1 placed · X +0.00 · Y +0.00 mm · hold Space to bond");
    XCTAssertEqualObjects(e.statusMessage, @"READY · 1ST BOND · P1");
    XCTAssertEqual(e.selectedNetIndex, 0);

    // A second click in the same spot reports the spacing issue via toast.
    XCTAssertFalse([root.microscope handleFreeformClickAtViewPoint:placePt]);
    XCTAssertEqualObjects(root.toast.message, @"Too close to P1 · keep 0.45 mm spacing");
    XCTAssertEqual(e.session.sample.nets.count, 1u);

    // Place a second contact using the toolbar button on the view.
    [root.microscope handleFreeformClickAtViewPoint:[root.microscope viewPointForMM:CGPointMake(-0.9, 0.5)]];
    XCTAssertEqual(e.session.sample.nets.count, 2u);
    XCTAssertEqualObjects(root.toast.message, @"P2 placed · X -0.90 · Y +0.50 mm · hold Space to bond");
    // Select P1 again by clicking its chip pad in Select mode.
    [root handleKeyDown:BMFakeKey(@"v", 9, 0, NO)];
    NSPoint p1Point = [root.microscope viewPointForMM:CGPointMake(0.0, 0.0)];
    [root.microscope mouseDown:BMFakeMouseInView(root.microscope, p1Point, NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(e.selectedNetIndex, 0);

    // Hold Space to start the bond.
    XCTAssertTrue([root handleKeyDown:space] == nil);
    XCTAssertTrue(root.spaceHolding);
    XCTAssertTrue(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateFirstBond);
    // Auto-repeat and a second press while held are ignored.
    XCTAssertTrue([root handleKeyDown:BMFakeKey(@" ", 49, 0, YES)] == nil);
    XCTAssertTrue([root handleKeyDown:space] == nil);
    XCTAssertTrue(e.bonding);
    XCTAssertEqualWithAccuracy(e.bondElapsed, 0.0, 1e-9, @"Repeat must not restart the sequence");

    // Delete while bonding is blocked with a toast.
    XCTAssertTrue([root handleKeyDown:BMFakeKey(@"", 51, 0, NO)] == nil);
    XCTAssertEqualObjects(root.toast.message, @"Bond sequence in progress");
    XCTAssertEqual(e.session.sample.nets.count, 2u);

    // Esc aborts an in-progress bond when the tool is already Select.
    BMFakeEvent *esc = BMFakeKey(@"", 53, 0, NO);
    XCTAssertTrue([root handleKeyDown:esc] == nil);
    XCTAssertFalse(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateReady);
    [root setValue:@NO forKey:@"spaceHolding"];

    // Now run a full hold-to-bond: press Space, let the first bond finish and index.
    XCTAssertTrue([root handleKeyDown:space] == nil);
    XCTAssertTrue(root.spaceHolding);
    BMTestAdvance(e, 0.8);
    XCTAssertFalse(e.bonding);
    XCTAssertEqual(e.state, BMMachineStateReady);
    XCTAssertEqual(e.session.bonds.count, 1u);
    XCTAssertEqual(e.currentOrdinal, 1);
    XCTAssertTrue(e.lastBond != nil);
    XCTAssertEqual([e.lastBond ordinal], 0);
    [root setValue:@NO forKey:@"spaceHolding"];

    // Space again for the second bond closes P1 and selects P2.
    XCTAssertTrue([root handleKeyDown:space] == nil);
    XCTAssertTrue(root.spaceHolding);
    BMTestAdvance(e, 0.65);
    XCTAssertFalse(e.bonding);
    XCTAssertEqual(e.session.bonds.count, 2u);
    XCTAssertTrue([e.session.sample.nets[0] closed]);
    XCTAssertEqual(e.selectedNetIndex, 1);
    XCTAssertEqual(e.currentOrdinal, 0);
    [root setValue:@NO forKey:@"spaceHolding"];

    // Delete removes the selected contact (P2) and toasts.
    XCTAssertTrue([root handleKeyDown:BMFakeKey(@"", 51, 0, NO)] == nil);
    XCTAssertEqual(e.session.sample.nets.count, 1u);
    XCTAssertEqualObjects([e.session.sample.nets[0] label], @"P1");
    XCTAssertTrue([e.session.sample.nets[0] closed]);
    XCTAssertEqualObjects(root.toast.message, @"P2 removed · switch to Place (P) to add another");
    // Selection now lands on the remaining closed P1; deleting it discards its bonds.
    XCTAssertEqual(e.selectedNetIndex, 0);
    BMFakeEvent *fwdDelete = BMFakeKey(@"", 117, 0, NO);
    XCTAssertTrue([root handleKeyDown:fwdDelete] == nil);
    XCTAssertEqual(e.session.sample.nets.count, 0u);
    XCTAssertEqual(e.session.bonds.count, 0u);
    XCTAssertEqualObjects(root.toast.message, @"P1 removed · switch to Place (P) to add another");
    XCTAssertEqualObjects(e.statusMessage, @"FREEFORM · NO CONTACTS");
    // Nothing selected any more.
    XCTAssertTrue([root handleKeyDown:BMFakeKey(@"", 51, 0, NO)] == nil);
    XCTAssertEqualObjects(root.toast.message, @"No contact selected");
    XCTAssertEqualObjects(e.statusMessage, @"FREEFORM · NO CONTACTS");
}

- (void)testRootFreeformKeysInactiveOutsideBonderAndFocusMode {
    BMRootViewController *root = BMFFRootReady();
    // Add a contact so the chip is not empty.
    [root handleKeyDown:BMFakeKey(@"p", 35, 0, NO)];
    [root.microscope handleFreeformClickAtViewPoint:[root.microscope viewPointForMM:CGPointMake(0.2, 0.2)]];
    XCTAssertEqual(root.engine.session.sample.nets.count, 1u);
    [root handleKeyDown:BMFakeKey(@"v", 9, 0, NO)];

    // On another tab, freeform shortcuts pass through and the tool is unchanged.
    [root setSelectedTab:2 animated:NO];
    XCTAssertFalse([root freeformInputActive]);
    BMFakeEvent *pKey = BMFakeKey(@"p", 35, 0, NO);
    XCTAssertTrue([root handleKeyDown:pKey] == pKey);
    XCTAssertEqual(root.microscope.freeformTool, BMFreeformToolSelect);
    BMFakeEvent *delKey = BMFakeKey(@"", 51, 0, NO);
    XCTAssertTrue([root handleKeyDown:delKey] == delKey);
    XCTAssertEqual(root.engine.session.sample.nets.count, 1u);
    // F only toggles focus from the Bonder tab.
    BMFakeEvent *fKey = BMFakeKey(@"f", 3, 0, NO);
    XCTAssertTrue([root handleKeyDown:fKey] == fKey);
    XCTAssertFalse(root.focusMode);

    // Focus Mode (F on Bonder) re-enables freeform input and uses the focus microscope.
    [root setSelectedTab:1 animated:NO];
    XCTAssertTrue([root handleKeyDown:fKey] == nil);
    XCTAssertTrue(root.focusMode);
    XCTAssertTrue(root.engine.focusMode);
    XCTAssertTrue([root freeformInputActive]);
    XCTAssertFalse(root.centerContainer.hidden == NO && root.focusContainer.hidden == NO);
    XCTAssertTrue(root.centerContainer.hidden);
    XCTAssertFalse(root.focusContainer.hidden);
    XCTAssertTrue(root.sidebarScroll.hidden);
    XCTAssertTrue(root.consoleScroll.hidden);
    XCTAssertTrue(root.statusStrip.hidden);

    XCTAssertTrue([root handleKeyDown:pKey] == nil);
    XCTAssertEqual(root.microscope.freeformTool, BMFreeformToolPlace);
    XCTAssertEqual(root.focusMicroscope.freeformTool, BMFreeformToolPlace);

    // Esc in focus mode first resets the tool to Select, then exits focus mode.
    BMFakeEvent *esc = BMFakeKey(@"", 53, 0, NO);
    XCTAssertTrue([root handleKeyDown:esc] == nil);
    XCTAssertEqual(root.focusMicroscope.freeformTool, BMFreeformToolSelect);
    XCTAssertTrue(root.focusMode);
    XCTAssertTrue([root handleKeyDown:esc] == nil);
    XCTAssertFalse(root.focusMode);
    XCTAssertFalse(root.engine.focusMode);
    XCTAssertFalse(root.focusContainer.hidden == NO);
    XCTAssertTrue(root.focusContainer.hidden);
    XCTAssertFalse(root.sidebarScroll.hidden);
    XCTAssertFalse(root.consoleScroll.hidden);
    XCTAssertFalse(root.statusStrip.hidden);
    // Focus microscope placement works through the focus view too.
    [root handleKeyDown:BMFakeKey(@"p", 35, 0, NO)];
    XCTAssertTrue([root.focusMicroscope handleFreeformClickAtViewPoint:[root.focusMicroscope viewPointForMM:CGPointMake(0.9, 0.9)]]);
    XCTAssertEqual(root.engine.session.sample.nets.count, 2u);
    XCTAssertEqualObjects(root.toast.message, @"P2 placed · X +0.90 · Y +0.90 mm · hold Space to bond");
    XCTAssertEqual(root.microscope.freeformTool, BMFreeformToolPlace, @"Tool stays synced after leaving focus mode");

    // Starting a new session resets the tools and clears the freeform chip.
    [root startNewSession];
    XCTAssertEqual(root.microscope.freeformTool, BMFreeformToolSelect);
    XCTAssertEqual(root.focusMicroscope.freeformTool, BMFreeformToolSelect);
    XCTAssertEqualObjects(root.engine.session.sample.identifier, @"SQ-01");
    XCTAssertEqual(root.engine.session.sample.nets.count, 12u);
    XCTAssertEqual(root.selectedTab, 1);
    XCTAssertFalse([root freeformInputActive]);
    // On the new SQ-01 session, P passes through to the normal shortcut chain.
    XCTAssertTrue([root handleKeyDown:pKey] == pKey);
}

@end
