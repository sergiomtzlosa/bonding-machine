#import <XCTest/XCTest.h>
#import "BMTestSupport.h"
#import "BMTheme.h"
#import "BMControls.h"
#import "BMMachineViewController.h"
#import "BMInspectionViewController.h"
#import "BMAccessibility.h"
#import "BMCryostatViewController.h"
#import "BMRecipesViewController.h"
#import <SceneKit/SceneKit.h>
#import <math.h>

#pragma mark - Private declarations

@interface BMHotspotItem : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *value;
@property (nonatomic, assign) SCNVector3 anchor;
@property (nonatomic, assign) NSRect labelRect;
@property (nonatomic, assign) BOOL rightSide;
@property (nonatomic, strong) NSColor *accent;
@end

@interface BMMachineSceneView : SCNView
@property (nonatomic, copy, nullable) void (^onOrbit)(CGFloat dx, CGFloat dy);
@property (nonatomic, copy, nullable) void (^onZoom)(CGFloat delta);
@property (nonatomic, copy, nullable) void (^onReset)(void);
@end

@interface BMMachineViewController (BMWorkspaceTestPrivate)
@property (nonatomic, strong) SCNScene *scene;
@property (nonatomic, strong) SCNNode *cameraNode;
@property (nonatomic, strong) SCNCamera *camera;
@property (nonatomic, strong) NSMutableDictionary<NSString *, SCNMaterial *> *materials;
@property (nonatomic, strong) BMMachineSceneView *sceneView;
@property (nonatomic, strong) NSImageView *snapshotView;
@property (nonatomic, strong) NSView *overlay;
@property (nonatomic, strong) NSView *cardView;
@property (nonatomic, strong) NSArray<BMPushButton *> *presetButtons;
@property (nonatomic, strong) BMPushButton *zoomOutButton;
@property (nonatomic, strong) BMPushButton *zoomInButton;
@property (nonatomic, strong) BMPushButton *focusButton;
@property (nonatomic, strong) SCNRenderer *snapshotRenderer;
@property (nonatomic, strong, nullable) SCNMaterial *ringGlowMaterial;
@property (nonatomic, strong, nullable) SCNMaterial *panelStatusMaterial;
@property (nonatomic, strong, nullable) SCNNode *spoolNode;
@property (nonatomic, assign) NSInteger presetIndex;
@property (nonatomic, assign) CGFloat curAz, curEl, curDist;
@property (nonatomic, assign) SCNVector3 curTarget;
@property (nonatomic, assign) CGFloat goalAz, goalEl, goalDist;
@property (nonatomic, assign) SCNVector3 goalTarget;
@property (nonatomic, assign) BOOL active;
@property (nonatomic, assign) BOOL prepared;
@property (nonatomic, assign) BOOL viewportFocused;
- (void)drawWorkspace;
- (NSArray<BMHotspotItem *> *)hotspotItems;
- (BOOL)projectWorldPoint:(SCNVector3)point toPoint:(NSPoint *)outPoint;
- (void)orbitByX:(CGFloat)dx y:(CGFloat)dy;
- (void)zoomBy:(CGFloat)delta;
- (void)zoomIn;
- (void)zoomOut;
- (void)applyCameraImmediate;
- (void)updateCameraNode;
- (void)toggleViewportFocus;
- (void)setViewportFocused:(BOOL)focused;
- (void)handleSceneClick:(NSPoint)point;
- (void)resetForNewSession;
@end

@interface BMInspectionViewController (BMWorkspaceTestPrivate)
@property (nonatomic, assign) NSInteger selectedBondIndex;
@property (nonatomic, assign) NSInteger filterIndex;
@property (nonatomic, assign) NSInteger tableScroll;
@property (nonatomic, assign) NSInteger hoverRow;
@property (nonatomic, assign) BOOL pullAnimating;
@property (nonatomic, assign) CGFloat pullProgress;
@property (nonatomic, assign) CGFloat pullPeakGF;
@property (nonatomic, assign) CGFloat pullNeedleGF;
@property (nonatomic, assign) NSInteger pullBondIndex;
@property (nonatomic, strong) BMPushButton *pullButton, *measureButton, *exportButton;
@property (nonatomic, strong) NSMutableArray<NSValue *> *mapRects;
@property (nonatomic, strong) NSMutableArray<NSNumber *> *mapBondIndices;
- (void)drawWorkspace;
- (void)handleClickAtPoint:(NSPoint)p event:(NSEvent *)event;
- (void)handleScroll:(NSEvent *)event;
- (NSArray<NSNumber *> *)filteredIndices;
- (BMBond *)selectedBond;
- (void)requestPullTest;
@end

@interface BMCryostatViewController (BMWorkspaceTestPrivate)
@property (nonatomic, assign) CGFloat revealProgress;
@property (nonatomic, copy) NSString *lastExperimentSignature;
@property (nonatomic, assign) CGFloat opticalPowerNW;
@property (nonatomic, assign) CGFloat biasMicroA;
@property (nonatomic, assign) NSInteger integrationIndex;
@property (nonatomic, strong) BMPlotView *rtPlot;
@property (nonatomic, strong) BMPlotView *experimentPlot;
@property (nonatomic, strong) BMPushButton *fastCoolButton;
@property (nonatomic, strong) BMPushButton *stopButton;
@property (nonatomic, strong) BMPushButton *runButton;
@property (nonatomic, strong) BMPushButton *returnButton;
@property (nonatomic, strong) BMKnob *opticalKnob;
@property (nonatomic, strong) BMKnob *biasKnob;
@property (nonatomic, strong) BMRotarySwitch *integrationRotary;
@property (nonatomic, strong) BMLEDDisplay *opticalDisplay;
@property (nonatomic, strong) BMLEDDisplay *biasDisplay;
@property (nonatomic, strong) BMLamp *baseLamp;
@property (nonatomic, strong) BMLamp *illuminationLamp;
- (void)drawWorkspace;
- (void)handleClickAtPoint:(NSPoint)p;
- (void)layoutSubviews;
- (BOOL)gateAllNetsClosed;
- (BOOL)gateNoFaults;
- (BOOL)gateYield;
- (BOOL)gateSuperconducting;
- (BOOL)gateReleased;
- (NSString *)openNetSummary;
- (NSString *)gateBlockReason;
- (NSArray<NSValue *> *)baseChipRects;
- (void)resetForNewSession;
@end

@interface BMRecipesViewController (BMWorkspaceTestPrivate)
@property (nonatomic, copy) NSString *selectedIdentifier;
@property (nonatomic, strong, nullable) BMRecipe *editingRecipe;
@property (nonatomic, assign) BOOL editable;
@property (nonatomic, assign) NSInteger listScroll;
@property (nonatomic, assign) NSTimeInterval lastReadOnlyToast;
@property (nonatomic, assign) BOOL syncing;
@property (nonatomic, strong) BMKnob *p1Knob, *t1Knob, *f1Knob, *p2Knob, *t2Knob, *f2Knob;
@property (nonatomic, strong) BMKnob *stageKnob, *rampKnob, *loopKnob, *tailKnob, *pullbackKnob;
@property (nonatomic, strong) BMToggleSwitch *rampToggle, *highPowerToggle, *stitchToggle;
@property (nonatomic, strong) BMRotarySwitch *diameterRotary, *materialRotary, *stitchRotary;
@property (nonatomic, strong) BMDonutView *donut;
@property (nonatomic, strong) BMPushButton *applyButton, *duplicateButton, *saveButton, *revertButton;
- (void)drawWorkspace;
- (void)handleClickAtPoint:(NSPoint)p;
- (void)handleScroll:(NSEvent *)event atPoint:(NSPoint)p;
- (NSArray<BMRecipe *> *)allRecipes;
- (nullable BMRecipe *)sourceRecipeWithIdentifier:(NSString *)identifier;
- (void)loadRecipeWithIdentifier:(NSString *)identifier;
- (void)ensureSelectedVisible;
- (NSString *)signatureForRecipe:(BMRecipe *)recipe;
- (BOOL)isDirty;
- (BOOL)isApplied;
- (BMSample *)previewSample;
- (CGFloat)predictedQualityForRecipe:(BMRecipe *)recipe sample:(BMSample *)sample;
- (void)syncControlsFromRecipe;
- (void)recipeControlChanged;
- (void)applyRecipe;
- (void)saveRecipe;
- (void)duplicateRecipe;
- (NSRect)listRowRectForRow:(NSInteger)row;
@end

#pragma mark - Helpers

static NSString *BMWSDigest(NSView *view) {
    return BMTestBitmapDigest(BMTestRenderView(view));
}

static void BMWSClickButton(BMPushButton *button) {
    NSPoint p = NSMakePoint(NSMidX(button.bounds), NSMidY(button.bounds));
    [button mouseDown:BMFakeMouseInView(button, p, NSEventTypeLeftMouseDown, 1, 0)];
    [button mouseUp:BMFakeMouseInView(button, p, NSEventTypeLeftMouseUp, 1, 0)];
}

static void BMWSToggle(BMToggleSwitch *toggle) {
    NSPoint p = NSMakePoint(NSMidX(toggle.bounds), NSMidY(toggle.bounds));
    [toggle mouseDown:BMFakeMouseInView(toggle, p, NSEventTypeLeftMouseDown, 1, 0)];
}

static void BMWSRotaryClick(BMRotarySwitch *rotary, NSEventModifierFlags flags) {
    NSPoint p = NSMakePoint(NSMidX(rotary.bounds), NSMidY(rotary.bounds));
    [rotary mouseDown:BMFakeMouseInView(rotary, p, NSEventTypeLeftMouseDown, 1, flags)];
}

static void BMWSClickViewAtPoint(NSView *view, NSPoint point) {
    [view mouseDown:BMFakeMouseInView(view, point, NSEventTypeLeftMouseDown, 1, 0)];
}

static void BMWSResetUserRecipes(void) {
    BMStore *store = [BMStore shared];
    [store.userRecipes removeAllObjects];
    [store saveUserRecipes];
}

static BOOL BMWSColorEquals(NSColor *a, NSColor *b) {
    if (a == b) return YES;
    if (!a || !b) return NO;
    NSColor *ca = [a colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    NSColor *cb = [b colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    if (!ca || !cb) return [a isEqual:b];
    return fabs(ca.redComponent - cb.redComponent) < 1e-3 &&
           fabs(ca.greenComponent - cb.greenComponent) < 1e-3 &&
           fabs(ca.blueComponent - cb.blueComponent) < 1e-3 &&
           fabs(ca.alphaComponent - cb.alphaComponent) < 1e-3;
}

static void BMWSAssertRect(NSRect actual, NSRect expected) {
    XCTAssertEqualWithAccuracy(actual.origin.x, expected.origin.x, 1e-9);
    XCTAssertEqualWithAccuracy(actual.origin.y, expected.origin.y, 1e-9);
    XCTAssertEqualWithAccuracy(actual.size.width, expected.size.width, 1e-9);
    XCTAssertEqualWithAccuracy(actual.size.height, expected.size.height, 1e-9);
}

static BMFakeEvent *BMWSScrollInView(NSView *view, NSPoint point, CGFloat dy, BOOL precise) {
    BMFakeEvent *e = BMFakeMouseInView(view, point, NSEventTypeScrollWheel, 1, 0);
    e.fakeScrollingDeltaY = dy;
    e.fakeHasPreciseScrollingDeltas = precise;
    return e;
}

#pragma mark - Tests

@interface BMWorkspaceTests : XCTestCase
@end

@implementation BMWorkspaceTests

#pragma mark - Machine workspace

- (void)testMachineSetupMaterialsAndPresets {
    BMTestStateSnapshot *snap = BMTestSnapshotState();
    [BMStore shared].reducedMotion = NO;

    BMSimulationEngine *engine = BMTestEngineReady(@"SQ-01");
    BMMachineViewController *vc = [[BMMachineViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);

    XCTAssertNotNil(vc.scene);
    XCTAssertNotNil(vc.cameraNode);
    XCTAssertNotNil(vc.camera);
    XCTAssertNotNil(vc.sceneView);
    XCTAssertNotNil(vc.overlay);
    XCTAssertTrue(vc.prepared);
    XCTAssertTrue(vc.active);
    XCTAssertEqual(vc.materials.count, 26u);
    for (NSString *key in @[@"graphite", @"anodized", @"chrome", @"gold", @"silicon", @"wire",
                            @"amberGlow", @"cyanGlow", @"greenGlow", @"redGlow", @"ringGlow", @"violetGlow"]) {
        XCTAssertNotNil(vc.materials[key], @"Missing material %@", key);
    }
    XCTAssertNotNil(vc.ringGlowMaterial);
    XCTAssertNotNil(vc.panelStatusMaterial);

    XCTAssertEqual(vc.presetButtons.count, 4u);
    NSArray<NSString *> *titles = @[@"HERO", @"OPERATOR", @"STAGE", @"TOP"];
    for (NSInteger i = 0; i < 4; i++) {
        BMPushButton *b = vc.presetButtons[(NSUInteger)i];
        XCTAssertEqualObjects(b.title, titles[(NSUInteger)i]);
        BMWSAssertRect(b.frame, NSMakeRect(516 + i * 70.0, 26, 66, 28));
    }
    XCTAssertEqual(vc.presetIndex, 0);
    XCTAssertEqualWithAccuracy(vc.curAz, 31.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curEl, 22.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curDist, 17.2, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curTarget.x, -0.35, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curTarget.y, 2.85, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curTarget.z, 0.0, 1e-9);
    BMPushButton *hero = vc.presetButtons[0];
    BMPushButton *operator = vc.presetButtons[1];
    XCTAssertEqual(hero.style, BMPushButtonStylePrimary);
    XCTAssertEqual(operator.style, BMPushButtonStyleDark);

    [vc selectPreset:1];
    XCTAssertEqual(vc.presetIndex, 1);
    XCTAssertEqualWithAccuracy(vc.goalAz, -29.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalEl, 27.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalDist, 17.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalTarget.x, -0.2, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalTarget.y, 2.9, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalTarget.z, 0.05, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curAz, 31.0, 1e-9, @"Camera eases towards the preset");
    XCTAssertEqual(operator.style, BMPushButtonStylePrimary);
    XCTAssertEqual(hero.style, BMPushButtonStyleDark);

    [vc selectPreset:99];
    XCTAssertEqual(vc.presetIndex, 3);
    XCTAssertEqualWithAccuracy(vc.goalAz, 6.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalEl, 60.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalDist, 19.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalTarget.x, -0.15, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalTarget.y, 2.1, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalTarget.z, -0.1, 1e-9);
    [vc selectPreset:-5];
    XCTAssertEqual(vc.presetIndex, 0);

    [BMStore shared].reducedMotion = YES;
    [vc selectPreset:2];
    XCTAssertEqualWithAccuracy(vc.curAz, 35.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curEl, 35.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curDist, 8.9, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curTarget.x, 0.15, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curTarget.y, 2.85, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curTarget.z, 0.25, 1e-9);
    double az = 35.0 * M_PI / 180.0;
    double el = 35.0 * M_PI / 180.0;
    XCTAssertEqualWithAccuracy(vc.cameraNode.position.x, 0.15 + 8.9 * cos(el) * sin(az), 1e-4);
    XCTAssertEqualWithAccuracy(vc.cameraNode.position.y, 2.85 + 8.9 * sin(el), 1e-4);
    XCTAssertEqualWithAccuracy(vc.cameraNode.position.z, 0.25 + 8.9 * cos(el) * cos(az), 1e-4);

    [BMStore shared].reducedMotion = NO;
    [vc selectPreset:0];
    BMWSClickButton(vc.presetButtons[3]);
    XCTAssertEqual(vc.presetIndex, 3);
    XCTAssertEqualWithAccuracy(vc.goalDist, 19.0, 1e-9);
    XCTAssertEqual(vc.presetButtons[3].style, BMPushButtonStylePrimary);

    BMTestRestoreState(snap);
}

- (void)testMachineStudioBackdropsAreBakedAndActivationKeepsSceneHostStable {
    BMTestStateSnapshot *snap = BMTestSnapshotState();
    BMSimulationEngine *engine = BMTestEngineReady(@"SQ-01");
    BMMachineViewController *vc = [[BMMachineViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);

    // Studio backdrops are concrete bitmaps drawn at scene construction so
    // SceneKit never resolves a lazy AppKit drawing handler on a render thread.
    id bgContents = vc.scene.background.contents;
    id envContents = vc.scene.lightingEnvironment.contents;
    XCTAssertTrue([bgContents isKindOfClass:[NSImage class]]);
    XCTAssertTrue([envContents isKindOfClass:[NSImage class]]);
    NSImage *bg = (NSImage *)bgContents;
    NSImage *env = (NSImage *)envContents;
    XCTAssertEqual(bg.representations.count, 1u);
    XCTAssertEqual(env.representations.count, 1u);
    XCTAssertTrue([bg.representations.firstObject isKindOfClass:[NSBitmapImageRep class]]);
    XCTAssertTrue([env.representations.firstObject isKindOfClass:[NSBitmapImageRep class]]);
    XCTAssertEqualWithAccuracy(bg.size.width, 1600.0, 1e-6);
    XCTAssertEqualWithAccuracy(bg.size.height, 1000.0, 1e-6);
    XCTAssertEqualWithAccuracy(env.size.width, 1024.0, 1e-6);
    XCTAssertEqualWithAccuracy(env.size.height, 512.0, 1e-6);
    NSBitmapImageRep *bgRep = (NSBitmapImageRep *)bg.representations.firstObject;
    NSBitmapImageRep *envRep = (NSBitmapImageRep *)env.representations.firstObject;
    XCTAssertEqual(bgRep.pixelsWide, 1600);
    XCTAssertEqual(bgRep.pixelsHigh, 1000);
    XCTAssertEqual(envRep.pixelsWide, 1024);
    XCTAssertEqual(envRep.pixelsHigh, 512);
    XCTAssertEqualWithAccuracy(bgRep.size.width, 1600.0, 1e-6);
    XCTAssertEqualWithAccuracy(envRep.size.height, 512.0, 1e-6);
    XCTAssertTrue(BMTestBitmapHasVariation(bgRep));
    XCTAssertTrue(BMTestBitmapHasVariation(envRep));

    // Activation re-shows the live scene and stows the snapshot image view.
    vc.sceneView.hidden = YES;
    vc.snapshotView.hidden = NO;
    [vc setActive:NO];
    XCTAssertTrue(vc.sceneView.hidden, @"Deactivation leaves the host untouched");
    [vc setActive:YES];
    XCTAssertFalse(vc.sceneView.hidden);
    XCTAssertTrue(vc.snapshotView.hidden);

    // A prepared export snapshot is not replaced when the workspace is activated.
    [vc prepareSnapshotForExport];
    XCTAssertTrue(vc.sceneView.hidden);
    XCTAssertFalse(vc.snapshotView.hidden);
    XCTAssertNotNil(vc.snapshotView.image);
    [vc setActive:NO];
    [vc setActive:YES];
    XCTAssertTrue(vc.sceneView.hidden);
    XCTAssertFalse(vc.snapshotView.hidden);
    XCTAssertNotNil(vc.snapshotView.image);

    BMTestRestoreState(snap);
}

- (void)testMachineOrbitZoomTickAndSceneViewInput {
    BMTestStateSnapshot *snap = BMTestSnapshotState();
    [BMStore shared].reducedMotion = NO;

    BMSimulationEngine *engine = BMTestEngineReady(@"SQ-01");
    BMMachineViewController *vc = [[BMMachineViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);

    [vc selectPreset:1];
    [vc tick:0.1];
    CGFloat k = (CGFloat)(1.0 - exp(-0.1 * 7.5));
    XCTAssertEqualWithAccuracy(vc.curAz, 31.0 + (-29.0 - 31.0) * k, 1e-6);
    XCTAssertEqualWithAccuracy(vc.curEl, 22.0 + (27.0 - 22.0) * k, 1e-6);
    XCTAssertEqualWithAccuracy(vc.curDist, 17.2 + (17.0 - 17.2) * k, 1e-6);
    XCTAssertEqualWithAccuracy(vc.curTarget.x, -0.35 + 0.15 * k, 1e-6);

    for (NSInteger i = 0; i < 240; i++) [vc tick:0.05];
    XCTAssertEqualWithAccuracy(vc.curAz, -29.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curEl, 27.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curDist, 17.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curTarget.x, -0.2, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curTarget.y, 2.9, 1e-9);
    XCTAssertEqualWithAccuracy(vc.curTarget.z, 0.05, 1e-9);

    vc.curAz = -29.0;
    vc.curEl = 27.0;
    [vc orbitByX:10.0 y:5.0];
    XCTAssertEqualWithAccuracy(vc.goalAz, -32.2, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalEl, 28.3, 1e-9);
    XCTAssertEqual(vc.presetIndex, -1);
    for (BMPushButton *b in vc.presetButtons) XCTAssertEqual(b.style, BMPushButtonStyleDark);
    [vc orbitByX:0.0 y:10000.0];
    XCTAssertEqualWithAccuracy(vc.goalEl, 76.0, 1e-9);
    [vc orbitByX:0.0 y:-10000.0];
    XCTAssertEqualWithAccuracy(vc.goalEl, 6.0, 1e-9);

    vc.goalDist = 17.2;
    [vc zoomBy:10.0];
    XCTAssertEqualWithAccuracy(vc.goalDist, 17.2 * exp(-0.12), 1e-9);
    [vc zoomBy:1000.0];
    XCTAssertEqualWithAccuracy(vc.goalDist, 7.2, 1e-9);
    [vc zoomBy:-1000.0];
    XCTAssertEqualWithAccuracy(vc.goalDist, 24.5, 1e-9);

    vc.curAz = 31.0;
    [vc selectPreset:1];
    vc.active = NO;
    [vc tick:0.2];
    XCTAssertEqualWithAccuracy(vc.curAz, 31.0, 1e-9, @"Inactive workspaces do not animate");
    vc.active = YES;

    [vc selectPreset:1];
    [vc applyCameraImmediate];
    BMMachineSceneView *sv = vc.sceneView;
    NSPoint start = NSMakePoint(100, 100);
    [sv mouseDown:BMFakeMouseInView(sv, start, NSEventTypeLeftMouseDown, 1, 0)];
    [sv mouseDragged:BMFakeMouseInView(sv, NSMakePoint(110, 105), NSEventTypeLeftMouseDragged, 1, 0)];
    [sv mouseUp:BMFakeMouseInView(sv, NSMakePoint(110, 105), NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertEqualWithAccuracy(vc.goalAz, -32.2, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalEl, 28.3, 1e-9);
    XCTAssertEqual(vc.presetIndex, -1);

    [sv mouseDown:BMFakeMouseInView(sv, start, NSEventTypeLeftMouseDown, 2, 0)];
    XCTAssertEqual(vc.presetIndex, 0);
    XCTAssertEqualWithAccuracy(vc.goalAz, 31.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalEl, 22.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalDist, 17.2, 1e-9);

    [sv scrollWheel:BMFakeScroll(10.0, NO, 0)];
    XCTAssertEqualWithAccuracy(vc.goalDist, 17.2 * exp(-0.12), 1e-9);
    vc.goalDist = 17.2;
    [sv scrollWheel:BMFakeScroll(10.0, YES, 0)];
    XCTAssertEqualWithAccuracy(vc.goalDist, 17.2 * exp(-0.042), 1e-9);

    [BMStore shared].reducedMotion = YES;
    vc.curAz = 10.0;
    vc.curEl = 10.0;
    vc.goalAz = 10.0;
    vc.goalEl = 10.0;
    vc.goalDist = 10.0;
    [vc orbitByX:100.0 y:100.0];
    XCTAssertEqualWithAccuracy(vc.goalAz, 10.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.goalEl, 10.0, 1e-9);
    [vc zoomBy:100.0];
    XCTAssertEqualWithAccuracy(vc.goalDist, 10.0, 1e-9);
    [vc selectPreset:2];
    XCTAssertEqualWithAccuracy(vc.curAz, 35.0, 1e-9);

    BMTestRestoreState(snap);
}

- (void)testMachineHotspotsRingGlowAndOverlay {
    BMSimulationEngine *engine = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary demoSession]];
    BMMachineViewController *vc = [[BMMachineViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);

    XCTAssertTrue(engine.powerOn);
    XCTAssertTrue(engine.lampOn);
    XCTAssertTrue(engine.pllLocked);
    XCTAssertEqualWithAccuracy(engine.stageTempActual, 120.0, 1e-9);
    XCTAssertEqualWithAccuracy(engine.vacuumInHg, 26.4, 1e-9);
    XCTAssertEqualWithAccuracy(engine.spoolRemainingPct, 82.0, 1e-9);
    XCTAssertEqual(engine.currentOrdinal, 0);

    engine.toolZ = 0.5;
    engine.toolBondCount = 4550;
    engine.toolLifePct = 1.0 - 4550.0 / (CGFloat)[BMMachineLimits toolLifeBonds];
    NSArray<BMHotspotItem *> *items = [vc hotspotItems];
    XCTAssertEqual(items.count, 6u);
    NSArray<NSString *> *titles = @[@"BOND HEAD", @"WEDGE TOOL", @"X–Y STAGE", @"WIRE SPOOL", @"TRANSDUCER", @"STEREO MICROSCOPE"];
    NSArray<NSNumber *> *right = @[@NO, @NO, @NO, @YES, @YES, @YES];
    for (NSInteger i = 0; i < 6; i++) {
        BMHotspotItem *item = items[(NSUInteger)i];
        XCTAssertEqualObjects(item.title, titles[(NSUInteger)i]);
        XCTAssertEqual(item.rightSide, right[(NSUInteger)i].boolValue);
        XCTAssertEqualWithAccuracy(item.labelRect.size.width, 172.0, 1e-9);
        XCTAssertEqualWithAccuracy(item.labelRect.size.height, 44.0, 1e-9);
        XCTAssertNotNil(item.accent);
    }
    BMHotspotItem *head = items[0];
    BMHotspotItem *tool = items[1];
    BMHotspotItem *stage = items[2];
    BMHotspotItem *spool = items[3];
    BMHotspotItem *tx = items[4];
    BMHotspotItem *scope = items[5];
    CGFloat zMM = (1.0 - engine.toolZ) * [BMMachineLimits zTravelMM];
    NSString *headValue = [NSString stringWithFormat:@"Z %.2f mm · TOOL %.0f %%", zMM, engine.toolLifePct * 100.0];
    XCTAssertEqualObjects(head.value, headValue);
    XCTAssertEqualObjects(tool.value, @"45 g · 0.55 W · Al");
    XCTAssertEqualObjects(stage.value, @"120 °C · 26.4 inHg");
    XCTAssertEqualObjects(spool.value, @"82 % · Al 25 µm");
    XCTAssertEqualObjects(tx.value, @"62.5 kHz · PLL LOCKED");
    XCTAssertEqualObjects(scope.value, @"90× · RING LIGHT ON");

    engine.currentOrdinal = 1;
    engine.stageTempActual = 99.0;
    engine.vacuumInHg = 21.5;
    engine.spoolRemainingPct = 55.0;
    items = [vc hotspotItems];
    tool = items[1];
    stage = items[2];
    spool = items[3];
    XCTAssertEqualObjects(tool.value, @"40 g · 0.48 W · Al");
    XCTAssertEqualObjects(stage.value, @"99 °C · 21.5 inHg");
    XCTAssertEqualObjects(spool.value, @"55 % · Al 25 µm");

    engine.pllLocked = NO;
    tx = [vc hotspotItems][4];
    XCTAssertEqualObjects(tx.value, @"62.5 kHz · UNLOCKED");
    engine.powerOn = NO;
    tx = [vc hotspotItems][4];
    XCTAssertEqualObjects(tx.value, @"62.5 kHz · POWER OFF");
    engine.lampOn = NO;
    scope = [vc hotspotItems][5];
    XCTAssertEqualObjects(scope.value, @"90× · LIGHT OFF");

    engine.powerOn = YES;
    engine.lampOn = YES;
    engine.pllLocked = YES;
    engine.currentOrdinal = 0;
    [vc refresh];
    NSString *overlayA = BMWSDigest(vc.overlay);
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(vc.overlay)));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(BMTestRenderView(vc.overlay)), 24);

    engine.currentOrdinal = 1;
    [vc refresh];
    NSString *overlayB = BMWSDigest(vc.overlay);
    XCTAssertNotEqualObjects(overlayA, overlayB, @"Overlay redraws when hotspot values change");
    engine.pllLocked = NO;
    engine.powerOn = NO;
    [vc refresh];
    NSString *overlayC = BMWSDigest(vc.overlay);
    XCTAssertNotEqualObjects(overlayB, overlayC);

    engine.powerOn = YES;
    engine.lampOn = YES;
    engine.pllLocked = YES;
    engine.faults = BMFaultCodeNone;
    [vc refresh];
    XCTAssertEqualWithAccuracy(vc.ringGlowMaterial.emission.intensity, 1.85, 1e-5);
    XCTAssertTrue(BMWSColorEquals(vc.ringGlowMaterial.diffuse.contents, [BMTheme colorWithHex:@"9FDFFF"]));
    XCTAssertTrue(BMWSColorEquals(vc.panelStatusMaterial.emission.contents, [BMTheme cyan]));
    engine.faults = BMFaultCodeBond;
    [vc refresh];
    XCTAssertTrue(BMWSColorEquals(vc.panelStatusMaterial.emission.contents, [BMTheme red]));
    engine.faults = BMFaultCodeNone;
    engine.powerOn = NO;
    [vc refresh];
    XCTAssertEqualWithAccuracy(vc.ringGlowMaterial.emission.intensity, 0.08, 1e-5);
    XCTAssertTrue(BMWSColorEquals(vc.ringGlowMaterial.diffuse.contents, [BMTheme colorWithHex:@"1A222B"]));
    XCTAssertTrue(BMWSColorEquals(vc.panelStatusMaterial.emission.contents, [BMTheme colorWithHex:@"333A42"]));

    [vc applyCameraImmediate];
    NSPoint projected = NSZeroPoint;
    BOOL didProject = [vc projectWorldPoint:SCNVector3Make(0.0, 2.8, 0.0) toPoint:&projected];
    XCTAssertTrue(didProject);
    XCTAssertGreaterThan(projected.x, 0.0);
    XCTAssertLessThan(projected.x, 796.0);
    XCTAssertGreaterThan(projected.y, 0.0);
    XCTAssertLessThan(projected.y, 520.0);
}

- (void)testMachineSnapshotExportAndRootRendering {
    BMSimulationEngine *engine = BMTestEngineReady(@"SQ-01");
    BMMachineViewController *vc = [[BMMachineViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);

    NSBitmapImageRep *rootRep = BMTestRenderView(vc.view);
    XCTAssertTrue(BMTestBitmapHasVariation(rootRep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(rootRep), 16);
    NSString *rootA = BMTestBitmapDigest(rootRep);

    engine.vacuumInHg = 22.2;
    engine.stageTempActual = 85.0;
    engine.spoolRemainingPct = 44.0;
    [vc refresh];
    NSString *rootB = BMWSDigest(vc.view);
    XCTAssertNotEqualObjects(rootA, rootB, @"Root workspace reflects engine value changes");

    [vc selectPreset:2];
    [vc applyCameraImmediate];
    [vc refresh];
    NSString *overlayA = BMWSDigest(vc.overlay);
    [vc prepareSnapshotForExport];
    XCTAssertEqual(vc.presetIndex, 0);
    XCTAssertTrue(vc.prepared);
    XCTAssertTrue(vc.sceneView.hidden);
    XCTAssertFalse(vc.snapshotView.hidden);
    XCTAssertNotNil(vc.snapshotRenderer);
    XCTAssertNotNil(vc.snapshotView.image);
    XCTAssertEqualWithAccuracy(vc.snapshotView.image.size.width, 1592.0, 1.0);
    XCTAssertEqualWithAccuracy(vc.snapshotView.image.size.height, 1040.0, 1.0);
    NSString *overlayB = BMWSDigest(vc.overlay);
    XCTAssertNotEqualObjects(overlayA, overlayB, @"Snapshot export resets the camera to the hero preset");

    [vc selectPreset:2];
    [vc resetForNewSession];
    XCTAssertEqual(vc.presetIndex, 0);

    BMMachineViewController *empty = [[BMMachineViewController alloc] init];
    BMSimulationEngine *emptyEngine = [[BMSimulationEngine alloc] init];
    empty.engine = emptyEngine;
    BMTestHostView(empty.view);
    XCTAssertEqual([empty hotspotItems].count, 0u);
    XCTAssertNotNil(BMTestRenderView(empty.view));
    [empty resetForNewSession];
    XCTAssertEqual(empty.presetIndex, 0);
}

static id BMWSFindAX(id node, NSString *identifier) {
    if ([node isKindOfClass:[BMAccessibilityElement class]]) {
        BMAccessibilityElement *el = node;
        return [el.accessibilityIdentifier isEqualToString:identifier] ? el : nil;
    }
    if ([node isKindOfClass:[NSView class]]) {
        for (id child in [node accessibilityChildren]) {
            id found = BMWSFindAX(child, identifier);
            if (found) return found;
        }
    }
    return nil;
}

- (void)testMachineViewportFocusAndZoomControls {
    BMTestStateSnapshot *snap = BMTestSnapshotState();
    [BMStore shared].reducedMotion = NO;

    BMSimulationEngine *engine = BMTestEngineReady(@"SQ-01");
    BMMachineViewController *vc = [[BMMachineViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);

    // Default state: viewport card sits above the three bottom cards.
    XCTAssertFalse(vc.viewportFocused);
    XCTAssertEqual(vc.selectedPartIndex, -1);
    XCTAssertNotNil(vc.cardView);
    XCTAssertNotNil(vc.zoomInButton);
    XCTAssertNotNil(vc.zoomOutButton);
    XCTAssertNotNil(vc.focusButton);
    BMWSClickButton(vc.focusButton); // focus in
    XCTAssertTrue(vc.viewportFocused);
    XCTAssertEqualObjects(vc.focusButton.title, @"Exit Focus");
    XCTAssertEqual(vc.focusButton.style, BMPushButtonStylePrimary);
    BMWSClickButton(vc.focusButton); // exit focus
    XCTAssertFalse(vc.viewportFocused);

    XCTAssertEqualObjects(vc.focusButton.title, @"Focus");
    XCTAssertEqual(vc.focusButton.style, BMPushButtonStyleDark);
    XCTAssertEqualObjects(vc.focusButton.accessibilityIdentifier, @"machine.focus");
    XCTAssertEqualObjects(vc.zoomOutButton.accessibilityIdentifier, @"machine.zoomOut");
    XCTAssertEqualObjects(vc.zoomInButton.accessibilityIdentifier, @"machine.zoomIn");
    XCTAssertEqualObjects(vc.zoomOutButton.title, @"−");
    XCTAssertEqualObjects(vc.zoomInButton.title, @"+");
    XCTAssertTrue(NSEqualRects(vc.cardView.frame, NSMakeRect(12, 12, 796, 520)));
    XCTAssertTrue(NSEqualRects(vc.sceneView.frame, NSMakeRect(0, 0, 796, 520)));
    XCTAssertTrue(NSEqualRects(vc.overlay.frame, NSMakeRect(0, 0, 796, 520)));
    XCTAssertTrue(NSEqualRects(vc.snapshotView.frame, NSMakeRect(0, 0, 796, 520)));
    BMWSClickButton(vc.zoomOutButton);
    XCTAssertTrue(NSEqualRects(vc.zoomOutButton.frame, NSMakeRect(628, 468, 32, 28)));
    XCTAssertTrue(NSEqualRects(vc.zoomInButton.frame, NSMakeRect(666, 468, 32, 28)));
    XCTAssertTrue(NSEqualRects(vc.focusButton.frame, NSMakeRect(704, 468, 92, 28)));
    for (NSInteger i = 0; i < 4; i++) {
        XCTAssertTrue(NSEqualRects(vc.presetButtons[(NSUInteger)i].frame, NSMakeRect(516 + i * 70.0, 26, 66, 28)));
    }

    // Zoom buttons step the camera distance and clamp at the orbit limits.
    vc.goalDist = 17.2;
    BMWSClickButton(vc.zoomInButton);
    XCTAssertEqualWithAccuracy(vc.goalDist, 17.2 * exp(-22.0 * 0.012), 1e-9);
    BMWSClickButton(vc.zoomInButton);
    XCTAssertEqualWithAccuracy(vc.goalDist, 17.2 * exp(-44.0 * 0.012), 1e-9);
    BMWSClickButton(vc.zoomOutButton);
    XCTAssertEqualWithAccuracy(vc.goalDist, 17.2 * exp(-22.0 * 0.012), 1e-9);
    for (NSInteger i = 0; i < 20; i++) BMWSClickButton(vc.zoomInButton);
    XCTAssertEqualWithAccuracy(vc.goalDist, 7.2, 1e-9);
    for (NSInteger i = 0; i < 20; i++) BMWSClickButton(vc.zoomOutButton);
    XCTAssertEqualWithAccuracy(vc.goalDist, 24.5, 1e-9);
    XCTAssertEqual(vc.presetIndex, 0, @"Zoom buttons keep the current camera preset");
    vc.goalDist = 17.2;

    // Focus mode expands the card over the bottom cards and repositions the controls.
    BMWSClickButton(vc.focusButton);
    XCTAssertTrue(vc.viewportFocused);
    XCTAssertEqualObjects(vc.focusButton.title, @"Exit Focus");
    XCTAssertEqual(vc.focusButton.style, BMPushButtonStylePrimary);
    XCTAssertTrue(NSEqualRects(vc.cardView.frame, NSMakeRect(12, 12, 796, 792)));
    XCTAssertTrue(NSEqualRects(vc.sceneView.frame, NSMakeRect(0, 0, 796, 792)));
    XCTAssertTrue(NSEqualRects(vc.overlay.frame, NSMakeRect(0, 0, 796, 792)));
    XCTAssertTrue(NSEqualRects(vc.snapshotView.frame, NSMakeRect(0, 0, 796, 792)));
    XCTAssertTrue(NSEqualRects(vc.zoomOutButton.frame, NSMakeRect(628, 740, 32, 28)));
    XCTAssertTrue(NSEqualRects(vc.zoomInButton.frame, NSMakeRect(666, 740, 32, 28)));
    XCTAssertTrue(NSEqualRects(vc.focusButton.frame, NSMakeRect(704, 740, 92, 28)));
    for (NSInteger i = 0; i < 4; i++) {
        XCTAssertTrue(NSEqualRects(vc.presetButtons[(NSUInteger)i].frame, NSMakeRect(516 + i * 70.0, 26, 66, 28)));
    }
    BMWSClickButton(vc.zoomInButton);
    XCTAssertEqualWithAccuracy(vc.goalDist, 17.2 * exp(-22.0 * 0.012), 1e-9);
    vc.goalDist = 17.2;

    // Bottom-card accessibility elements disappear in focus mode and come back afterwards.
    XCTAssertNil(BMWSFindAX(vc.view, @"machine.health.vacuum"));
    XCTAssertNil(BMWSFindAX(vc.view, @"machine.counters.bonds"));
    XCTAssertNil(BMWSFindAX(vc.view, @"machine.plate"));
    XCTAssertNotNil(BMWSFindAX(vc.view, @"machine.cameraState"));
    XCTAssertNotNil(BMWSFindAX(vc.view, @"machine.title"));

    BMWSClickButton(vc.focusButton);
    XCTAssertFalse(vc.viewportFocused);
    XCTAssertTrue(NSEqualRects(vc.cardView.frame, NSMakeRect(12, 12, 796, 520)));
    XCTAssertTrue(NSEqualRects(vc.focusButton.frame, NSMakeRect(704, 468, 92, 28)));
    XCTAssertNotNil(BMWSFindAX(vc.view, @"machine.health.vacuum"));
    XCTAssertNotNil(BMWSFindAX(vc.view, @"machine.counters.bonds"));
    XCTAssertNotNil(BMWSFindAX(vc.view, @"machine.plate"));

    // The focused frame renders differently from the normal frame.
    [vc setViewportFocused:NO];
    BMTestRenderView(vc.view);
    NSBitmapImageRep *normalRep = BMTestRenderView(vc.view);
    [vc setViewportFocused:YES];
    BMTestRenderView(vc.view);
    NSBitmapImageRep *focusRep = BMTestRenderView(vc.view);
    XCTAssertTrue(BMTestBitmapHasVariation(normalRep));
    XCTAssertTrue(BMTestBitmapHasVariation(focusRep));
    XCTAssertNotEqualObjects(BMTestBitmapDigest(normalRep), BMTestBitmapDigest(focusRep));
    XCTAssertFalse(BMWSColorEquals([normalRep colorAtX:200 y:700], [focusRep colorAtX:200 y:700]),
                   @"Bottom cards are replaced by the expanded viewport in focus mode");

    // Setting the same focus state again is a no-op.
    [vc setViewportFocused:YES];
    XCTAssertTrue(vc.viewportFocused);
    [vc setViewportFocused:NO];
    XCTAssertFalse(vc.viewportFocused);

    BMTestRestoreState(snap);
}

- (void)testMachinePartExplanationsCalloutsAndPanel {
    BMTestStateSnapshot *snap = BMTestSnapshotState();
    [BMStore shared].reducedMotion = NO;

    BMSimulationEngine *engine = BMTestEngineReady(@"SQ-01");
    BMMachineViewController *vc = [[BMMachineViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);

    XCTAssertEqual([vc partCount], 6);
    NSArray<BMHotspotItem *> *hotspots = [vc hotspotItems];
    XCTAssertEqual(hotspots.count, 6u);
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (NSInteger i = 0; i < 6; i++) {
        BMHotspotItem *h = hotspots[(NSUInteger)i];
        XCTAssertEqualObjects([vc titleForPart:i], h.title);
        NSString *explanation = [vc explanationForPart:i];
        XCTAssertGreaterThan(explanation.length, 100u, @"Part %ld needs a real explanation", (long)i);
        XCTAssertFalse([seen containsObject:explanation]);
        [seen addObject:explanation];
        XCTAssertEqualObjects([vc liveValueForPart:i], h.value);
    }
    XCTAssertEqualObjects([vc titleForPart:-1], @"");
    XCTAssertEqualObjects([vc titleForPart:6], @"");
    XCTAssertEqualObjects([vc explanationForPart:-1], @"");
    XCTAssertEqualObjects([vc explanationForPart:6], @"");
    XCTAssertEqualObjects([vc liveValueForPart:99], @"—");

    // Callout accessibility buttons expose each part and select it on press.
    XCTAssertNotNil(BMWSFindAX(vc.overlay, @"machine.hotspot.bondHead"));
    XCTAssertNotNil(BMWSFindAX(vc.overlay, @"machine.hotspot.wedgeTool"));
    XCTAssertNotNil(BMWSFindAX(vc.overlay, @"machine.hotspot.stage"));
    XCTAssertNotNil(BMWSFindAX(vc.overlay, @"machine.hotspot.spool"));
    XCTAssertNotNil(BMWSFindAX(vc.overlay, @"machine.hotspot.transducer"));
    XCTAssertNotNil(BMWSFindAX(vc.overlay, @"machine.hotspot.microscope"));
    XCTAssertNil(BMWSFindAX(vc.overlay, @"machine.part.detail"));

    BMAccessibilityElement *wedge = BMWSFindAX(vc.overlay, @"machine.hotspot.wedgeTool");
    XCTAssertEqualObjects(wedge.accessibilityRole, NSAccessibilityButtonRole);
    XCTAssertEqualObjects(wedge.accessibilityValue, @"45 g · 0.55 W · Al");
    XCTAssertTrue([wedge accessibilityPerformPress]);
    XCTAssertEqual(vc.selectedPartIndex, 1);

    BMAccessibilityElement *titleEl = BMWSFindAX(vc.overlay, @"machine.part.title");
    BMAccessibilityElement *detailEl = BMWSFindAX(vc.overlay, @"machine.part.detail");
    BMAccessibilityElement *liveEl = BMWSFindAX(vc.overlay, @"machine.part.live");
    BMAccessibilityElement *closeEl = BMWSFindAX(vc.overlay, @"machine.part.close");
    XCTAssertNotNil(titleEl);
    XCTAssertNotNil(detailEl);
    XCTAssertNotNil(liveEl);
    XCTAssertNotNil(closeEl);
    XCTAssertEqualObjects(titleEl.accessibilityValue, @"WEDGE TOOL");
    XCTAssertEqualObjects(detailEl.accessibilityValue, [vc explanationForPart:1]);
    XCTAssertEqualObjects(liveEl.accessibilityValue, @"45 g · 0.55 W · Al");
    XCTAssertEqualObjects(closeEl.accessibilityLabel, @"Close part details");

    // Overlay redraws when a part is selected and when its live reading changes.
    BMTestRenderView(vc.overlay);
    NSBitmapImageRep *baseRep = BMTestRenderView(vc.overlay);
    NSString *digestPart = BMTestBitmapDigest(baseRep);
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(baseRep), 24);
    [vc clearSelectedPart];
    XCTAssertEqual(vc.selectedPartIndex, -1);
    BMTestRenderView(vc.overlay);
    NSString *digestNone = BMTestBitmapDigest(BMTestRenderView(vc.overlay));
    XCTAssertNotEqualObjects(digestNone, digestPart, @"Selecting a part draws the explanation panel");

    vc.selectedPartIndex = 1;
    XCTAssertEqual(vc.selectedPartIndex, 1);
    BMTestRenderView(vc.overlay);
    XCTAssertEqualObjects(BMTestBitmapDigest(BMTestRenderView(vc.overlay)), digestPart);
    engine.currentOrdinal = 1;
    engine.stageTempActual = 101.0;
    [vc refresh];
    BMTestRenderView(vc.overlay);
    XCTAssertNotEqualObjects(BMTestBitmapDigest(BMTestRenderView(vc.overlay)), digestPart, @"Live reading updates the panel");
    XCTAssertEqualObjects([vc liveValueForPart:1], @"40 g · 0.48 W · Al");
    XCTAssertEqualObjects([vc liveValueForPart:2], @"101 °C · 26.4 inHg");

    // Pressing the close button hides the panel.
    BMAccessibilityElement *close2 = BMWSFindAX(vc.overlay, @"machine.part.close");
    XCTAssertTrue([close2 accessibilityPerformPress]);
    XCTAssertEqual(vc.selectedPartIndex, -1);
    XCTAssertNil(BMWSFindAX(vc.overlay, @"machine.part.title"));

    // Out-of-range selection clears; in-range selection clamps via selectPart.
    [vc selectPart:2];
    XCTAssertEqual(vc.selectedPartIndex, 2);
    [vc selectPart:99];
    XCTAssertEqual(vc.selectedPartIndex, -1);
    [vc selectPart:5];
    XCTAssertEqual(vc.selectedPartIndex, 5);
    vc.selectedPartIndex = 42;
    XCTAssertEqual(vc.selectedPartIndex, -1);
    vc.selectedPartIndex = -5;
    XCTAssertEqual(vc.selectedPartIndex, -1);

    // Clicking a callout in the 3D view selects that part; clicking empty space closes it.
    BMMachineSceneView *sv = vc.sceneView;
    BMHotspotItem *stage = hotspots[2];
    NSPoint stagePoint = NSMakePoint(NSMidX(stage.labelRect), NSMidY(stage.labelRect));
    [sv mouseDown:BMFakeMouseInView(sv, stagePoint, NSEventTypeLeftMouseDown, 1, 0)];
    [sv mouseUp:BMFakeMouseInView(sv, stagePoint, NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertEqual(vc.selectedPartIndex, 2);

    // A drag that starts on a callout orbits instead of selecting it.
    [vc clearSelectedPart];
    CGFloat azBefore = vc.goalAz;
    [sv mouseDown:BMFakeMouseInView(sv, stagePoint, NSEventTypeLeftMouseDown, 1, 0)];
    [sv mouseDragged:BMFakeMouseInView(sv, NSMakePoint(stagePoint.x + 12, stagePoint.y + 3), NSEventTypeLeftMouseDragged, 1, 0)];
    [sv mouseUp:BMFakeMouseInView(sv, NSMakePoint(stagePoint.x + 12, stagePoint.y + 3), NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertEqual(vc.selectedPartIndex, -1);
    XCTAssertNotEqualWithAccuracy(vc.goalAz, azBefore, 1e-6);

    // Clicking the panel body keeps it open; clicking the close box closes it.
    [vc selectPart:3];
    NSPoint panelBody = NSMakePoint(398, 520 - 64 - 8 - 56);
    [sv mouseDown:BMFakeMouseInView(sv, panelBody, NSEventTypeLeftMouseDown, 1, 0)];
    [sv mouseUp:BMFakeMouseInView(sv, panelBody, NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertEqual(vc.selectedPartIndex, 3);
    NSPoint closePoint = NSMakePoint(796 - 20 - 36 + 13, 520 - 64 - 8 - 112 + 8 + 13);
    [sv mouseDown:BMFakeMouseInView(sv, closePoint, NSEventTypeLeftMouseDown, 1, 0)];
    [sv mouseUp:BMFakeMouseInView(sv, closePoint, NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertEqual(vc.selectedPartIndex, -1);

    // Clicking empty scene space closes an open panel.
    [vc selectPart:0];
    NSPoint empty = NSMakePoint(398, 300);
    [sv mouseDown:BMFakeMouseInView(sv, empty, NSEventTypeLeftMouseDown, 1, 0)];
    [sv mouseUp:BMFakeMouseInView(sv, empty, NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertEqual(vc.selectedPartIndex, -1);

    // Panel and focus state survive focus mode and are reset for screenshot export.
    [vc selectPart:4];
    [vc setViewportFocused:YES];
    XCTAssertEqual(vc.selectedPartIndex, 4);
    XCTAssertNotNil(BMWSFindAX(vc.overlay, @"machine.part.detail"));
    [vc prepareSnapshotForExport];
    XCTAssertFalse(vc.viewportFocused);
    XCTAssertEqual(vc.selectedPartIndex, -1);
    XCTAssertEqual(vc.presetIndex, 0);

    // Empty engine still explains parts, with a placeholder live reading.
    BMMachineViewController *emptyVC = [[BMMachineViewController alloc] init];
    BMSimulationEngine *emptyEngine = [[BMSimulationEngine alloc] init];
    emptyVC.engine = emptyEngine;
    BMTestHostView(emptyVC.view);
    XCTAssertEqual([emptyVC partCount], 6);
    XCTAssertEqualObjects([emptyVC liveValueForPart:0], @"—");
    XCTAssertGreaterThan([emptyVC explanationForPart:0].length, 100u);

    BMTestRestoreState(snap);
}

#pragma mark - Inspection workspace

- (void)testInspectionSetupFiltersAndSelection {
    BMSimulationEngine *engine = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary inspectionSession]];
    XCTAssertEqual(engine.session.bonds.count, 24u);
    BMInspectionViewController *vc = [[BMInspectionViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);

    XCTAssertEqual(vc.selectedBondIndex, 0);
    XCTAssertEqual(vc.filterIndex, 0);
    XCTAssertEqual(vc.tableScroll, 0);
    XCTAssertEqual(vc.hoverRow, -1);
    XCTAssertFalse(vc.pullAnimating);

    BMWSAssertRect(vc.pullButton.frame, NSMakeRect(462, 16, 104, 32));
    BMWSAssertRect(vc.measureButton.frame, NSMakeRect(574, 16, 104, 32));
    BMWSAssertRect(vc.exportButton.frame, NSMakeRect(686, 16, 122, 32));
    XCTAssertEqualObjects(vc.pullButton.title, @"PULL TEST");
    XCTAssertEqualObjects(vc.measureButton.title, @"MEASURE R");
    XCTAssertEqualObjects(vc.exportButton.title, @"EXPORT CSV");
    XCTAssertFalse(vc.pullButton.enabled, @"First bond in the inspection lot is already pulled");
    XCTAssertTrue(vc.measureButton.enabled);
    XCTAssertTrue(vc.exportButton.enabled);

    vc.filterIndex = 0;
    XCTAssertEqual([vc filteredIndices].count, 24u);
    vc.filterIndex = 1;
    XCTAssertEqual([vc filteredIndices].count, 23u);
    vc.filterIndex = 2;
    NSArray<NSNumber *> *bOnly = [vc filteredIndices];
    XCTAssertEqual(bOnly.count, 1u);
    XCTAssertEqual(bOnly.firstObject.integerValue, 13);
    vc.filterIndex = 3;
    XCTAssertEqual([vc filteredIndices].count, 0u);
    vc.filterIndex = 0;

    [vc selectBondAtIndex:23];
    XCTAssertEqual(vc.selectedBondIndex, 23);
    XCTAssertEqual(vc.filterIndex, 0);
    XCTAssertEqual(vc.tableScroll, 5);
    [vc selectBondAtIndex:-10];
    XCTAssertEqual(vc.selectedBondIndex, 0);
    XCTAssertEqual(vc.tableScroll, 0);
    [vc selectBondAtIndex:999];
    XCTAssertEqual(vc.selectedBondIndex, 23);
    XCTAssertEqual(vc.tableScroll, 5);
    [vc selectBondAtIndex:2];
    XCTAssertEqual(vc.selectedBondIndex, 2);
    XCTAssertEqual(vc.tableScroll, 2);
    [vc selectBondAtIndex:10];
    XCTAssertEqual(vc.selectedBondIndex, 10);
    XCTAssertEqual(vc.tableScroll, 2);
    [vc selectBondAtIndex:5];
    XCTAssertEqual(vc.selectedBondIndex, 5);
    XCTAssertTrue(vc.pullButton.enabled);
    [vc selectBondAtIndex:13];
    XCTAssertEqual(vc.selectedBondIndex, 13);
    XCTAssertTrue(vc.pullButton.enabled);
    [vc selectBondAtIndex:0];
    XCTAssertFalse(vc.pullButton.enabled);

    XCTAssertNotNil([vc selectedBond]);
    vc.selectedBondIndex = -1;
    XCTAssertNil([vc selectedBond]);
    [vc selectBondAtIndex:3];
    vc.filterIndex = 2;
    [vc resetSelection];
    XCTAssertEqual(vc.selectedBondIndex, 0);
    XCTAssertEqual(vc.filterIndex, 0);
    XCTAssertEqual(vc.tableScroll, 0);
    XCTAssertFalse(vc.pullAnimating);

    BMSimulationEngine *empty = [[BMSimulationEngine alloc] init];
    BMInspectionViewController *emptyVC = [[BMInspectionViewController alloc] init];
    emptyVC.engine = empty;
    BMTestHostView(emptyVC.view);
    XCTAssertEqual(emptyVC.selectedBondIndex, -1);
    XCTAssertFalse(emptyVC.pullButton.enabled);
    XCTAssertFalse(emptyVC.measureButton.enabled);
    XCTAssertFalse(emptyVC.exportButton.enabled);
    [emptyVC refresh];
    [emptyVC resetSelection];
    XCTAssertNotNil(BMTestRenderView(emptyVC.view));
}

- (void)testInspectionInputMapChipsRowsHoverGalleryAndScroll {
    BMSimulationEngine *engine = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary inspectionSession]];
    BMInspectionViewController *vc = [[BMInspectionViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);
    NSMutableArray<NSString *> *toasts = [NSMutableArray array];
    vc.onToast = ^(NSString *message) { [toasts addObject:message ?: @""]; };

    BMTestRenderView(vc.view);
    XCTAssertEqual(vc.mapRects.count, 24u);
    XCTAssertEqual(vc.mapBondIndices.count, 24u);

    NSPoint mapPoint = NSMakePoint(NSMidX(vc.mapRects[9].rectValue), NSMidY(vc.mapRects[9].rectValue));
    NSInteger expectedBond = vc.mapBondIndices[9].integerValue;
    BMWSClickViewAtPoint(vc.view, mapPoint);
    XCTAssertEqual(vc.selectedBondIndex, expectedBond);
    XCTAssertEqual(vc.filterIndex, 0);

    BMWSClickViewAtPoint(vc.view, NSMakePoint(668, 254));
    XCTAssertEqual(vc.filterIndex, 2);
    XCTAssertEqual(vc.tableScroll, 0);
    BMWSClickViewAtPoint(vc.view, NSMakePoint(600, 298));
    XCTAssertEqual(vc.selectedBondIndex, 13);
    XCTAssertTrue(vc.pullButton.enabled);

    BMWSClickViewAtPoint(vc.view, NSMakePoint(590, 254));
    XCTAssertEqual(vc.filterIndex, 0);
    BMWSClickViewAtPoint(vc.view, NSMakePoint(600, 324));
    XCTAssertEqual(vc.selectedBondIndex, 1);

    BMWSClickViewAtPoint(vc.view, NSMakePoint(715, 254));
    XCTAssertEqual(vc.filterIndex, 3);
    BMWSClickViewAtPoint(vc.view, NSMakePoint(600, 298));
    XCTAssertEqual(vc.selectedBondIndex, 1, @"Empty filter row does not change selection");
    BMWSClickViewAtPoint(vc.view, NSMakePoint(634, 254));
    XCTAssertEqual(vc.filterIndex, 1);
    BMWSClickViewAtPoint(vc.view, NSMakePoint(600, 298));
    XCTAssertEqual(vc.selectedBondIndex, 0);
    BMWSClickViewAtPoint(vc.view, NSMakePoint(590, 254));

    [vc.view scrollWheel:BMWSScrollInView(vc.view, NSMakePoint(600, 400), -100, YES)];
    XCTAssertEqual(vc.tableScroll, 5);
    [vc.view scrollWheel:BMWSScrollInView(vc.view, NSMakePoint(600, 400), 10, YES)];
    XCTAssertEqual(vc.tableScroll, 4);
    [vc.view scrollWheel:BMWSScrollInView(vc.view, NSMakePoint(600, 400), -1, NO)];
    XCTAssertEqual(vc.tableScroll, 5);
    [vc.view scrollWheel:BMWSScrollInView(vc.view, NSMakePoint(600, 400), 0, NO)];
    XCTAssertEqual(vc.tableScroll, 5);
    [vc.view scrollWheel:BMWSScrollInView(vc.view, NSMakePoint(600, 400), 100, NO)];
    XCTAssertEqual(vc.tableScroll, 4);

    vc.filterIndex = 2;
    vc.tableScroll = 0;
    [vc.view scrollWheel:BMWSScrollInView(vc.view, NSMakePoint(600, 400), -100, YES)];
    XCTAssertEqual(vc.tableScroll, 0, @"A one-row filter has nowhere to scroll");
    vc.filterIndex = 0;

    [vc.view mouseMoved:BMFakeMouseInView(vc.view, NSMakePoint(600, 350), NSEventTypeMouseMoved, 1, 0)];
    XCTAssertEqual(vc.hoverRow, 2);
    [vc.view mouseMoved:BMFakeMouseInView(vc.view, NSMakePoint(100, 350), NSEventTypeMouseMoved, 1, 0)];
    XCTAssertEqual(vc.hoverRow, -1);
    [vc.view mouseMoved:BMFakeMouseInView(vc.view, NSMakePoint(600, 350), NSEventTypeMouseMoved, 1, 0)];
    XCTAssertEqual(vc.hoverRow, 2);
    [vc.view mouseExited:BMFakeMouseInView(vc.view, NSMakePoint(600, 350), NSEventTypeMouseExited, 1, 0)];
    XCTAssertEqual(vc.hoverRow, -1);

    NSUInteger toastCount = toasts.count;
    BMWSClickViewAtPoint(vc.view, NSMakePoint(289, 712));
    XCTAssertEqual(toasts.count, toastCount + 1);
    XCTAssertTrue([toasts.lastObject hasPrefix:@"Non-stick:"]);
    BMWSClickViewAtPoint(vc.view, NSMakePoint(506, 770));
    XCTAssertTrue([toasts.lastObject hasPrefix:@"Short tail:"]);
    BMWSClickViewAtPoint(vc.view, NSMakePoint(506, 712));
    XCTAssertTrue([toasts.lastObject hasPrefix:@"Pad lift:"]);
    NSInteger before = vc.selectedBondIndex;
    BMWSClickViewAtPoint(vc.view, NSMakePoint(810, 100));
    XCTAssertEqual(vc.selectedBondIndex, before);
    XCTAssertEqual(vc.filterIndex, 0);
}

- (void)testInspectionPullMeasureExportAndRendering {
    BMSimulationEngine *engine = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary inspectionSession]];
    BMInspectionViewController *vc = [[BMInspectionViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);
    NSMutableArray<NSString *> *toasts = [NSMutableArray array];
    __block NSInteger exports = 0;
    vc.onToast = ^(NSString *message) { [toasts addObject:message ?: @""]; };
    vc.onExportCSV = ^{ exports += 1; };

    NSBitmapImageRep *baseRep = BMTestRenderView(vc.view);
    XCTAssertTrue(BMTestBitmapHasVariation(baseRep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(baseRep), 20);
    NSString *baseDigest = BMTestBitmapDigest(baseRep);

    vc.selectedBondIndex = -1;
    [vc requestPullTest];
    XCTAssertEqualObjects(toasts.lastObject, @"No bond selected");
    [vc selectBondAtIndex:0];
    [vc requestPullTest];
    XCTAssertEqualObjects(toasts.lastObject, @"Bond already tested — select an intact bond");
    [vc selectBondAtIndex:1];
    engine.bonding = YES;
    [vc requestPullTest];
    XCTAssertEqualObjects(toasts.lastObject, @"Bond sequence in progress");
    engine.bonding = NO;

    BMBond *bond = engine.session.bonds[1];
    XCTAssertFalse(bond.pulled);
    vc.pullBondIndex = 1;
    vc.pullPeakGF = 12.0;
    vc.pullProgress = 0.0;
    vc.pullNeedleGF = 0.0;
    vc.pullAnimating = YES;
    [vc refresh];
    XCTAssertFalse(vc.pullButton.enabled);
    NSString *pullingDigest = BMWSDigest(vc.view);
    XCTAssertNotEqualObjects(baseDigest, pullingDigest);
    [vc tick:0.6];
    XCTAssertEqualWithAccuracy(vc.pullProgress, 0.5, 1e-6);
    XCTAssertEqualWithAccuracy(vc.pullNeedleGF, 6.0, 1e-6);
    XCTAssertTrue(vc.pullAnimating);
    XCTAssertFalse(bond.pulled);
    [vc tick:0.61];
    XCTAssertFalse(vc.pullAnimating);
    XCTAssertTrue(bond.pulled);
    XCTAssertEqualWithAccuracy(vc.pullNeedleGF, bond.strengthGF, 1e-9);
    NSString *pullToast = [NSString stringWithFormat:@"Pull test · %.1f gf · %@", bond.strengthGF, [bond breakModeText]];
    XCTAssertEqualObjects(toasts.lastObject, pullToast);
    XCTAssertTrue([engine.session.log.lastObject.message hasPrefix:@"Pull test · "]);
    [vc refresh];
    XCTAssertFalse(vc.pullButton.enabled, @"A pulled bond cannot be pulled twice");
    NSString *pulledDigest = BMWSDigest(vc.view);
    XCTAssertNotEqualObjects(pullingDigest, pulledDigest);

    [vc selectBondAtIndex:2];
    XCTAssertTrue(vc.measureButton.enabled);
    NSString *beforeMeasure = BMWSDigest(vc.view);
    BMWSClickButton(vc.measureButton);
    XCTAssertGreaterThan(engine.resistanceMeasureProgress, 0.0);
    XCTAssertEqualObjects(toasts.lastObject, @"4-wire resistance · measuring…");
    XCTAssertFalse(vc.measureButton.enabled);
    NSString *measuringDigest = BMWSDigest(vc.view);
    XCTAssertNotEqualObjects(beforeMeasure, measuringDigest);
    [vc tick:0.5];
    [vc refresh];
    XCTAssertFalse(vc.measureButton.enabled);
    BMTestAdvance(engine, 1.0);
    XCTAssertEqualWithAccuracy(engine.resistanceMeasureProgress, 0.0, 1e-9);
    [vc refresh];
    XCTAssertTrue(vc.measureButton.enabled);
    XCTAssertTrue([engine.session.log.lastObject.message hasPrefix:@"4-wire resistance · "]);
    XCTAssertTrue([engine.session.log.lastObject.message containsString:@"nets continuous"]);

    XCTAssertTrue(vc.exportButton.enabled);
    BMWSClickButton(vc.exportButton);
    XCTAssertEqual(exports, 1);
    engine.bonding = YES;
    [vc refresh];
    XCTAssertFalse(vc.pullButton.enabled);
    XCTAssertFalse(vc.measureButton.enabled);
    XCTAssertTrue(vc.exportButton.enabled);
    BMWSClickButton(vc.exportButton);
    XCTAssertEqual(exports, 2);
    engine.bonding = NO;

    [vc selectBondAtIndex:13];
    NSString *bond13Digest = BMWSDigest(vc.view);
    XCTAssertNotEqualObjects(pulledDigest, bond13Digest);
    vc.filterIndex = 2;
    NSString *filteredDigest = BMWSDigest(vc.view);
    XCTAssertNotEqualObjects(bond13Digest, filteredDigest);
    vc.filterIndex = 0;
    [vc tick:0.1];
    XCTAssertNotNil(BMTestRenderView(vc.view));
}

#pragma mark - Cryostat workspace

- (void)testCryostatSetupControlsAndBaseChips {
    BMSimulationEngine *engine = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary cryostatSession]];
    XCTAssertEqualObjects(engine.session.sample.identifier, @"MK-02");
    XCTAssertEqual(engine.session.bonds.count, 32u);
    XCTAssertEqualWithAccuracy(engine.session.yieldPercent, 96.9, 0.05);
    XCTAssertTrue(engine.powerOn);
    XCTAssertTrue(engine.vacuumOn);
    XCTAssertTrue(engine.heaterOn);
    XCTAssertTrue(engine.lampOn);
    XCTAssertTrue(engine.pllLocked);
    XCTAssertTrue(engine.sampleLoaded);
    XCTAssertFalse(engine.cryostatAtBase);

    BMCryostatViewController *vc = [[BMCryostatViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);
    NSMutableArray<NSString *> *toasts = [NSMutableArray array];
    vc.onToast = ^(NSString *message) { [toasts addObject:message ?: @""]; };

    XCTAssertTrue([vc gateAllNetsClosed]);
    XCTAssertTrue([vc gateNoFaults]);
    XCTAssertTrue([vc gateYield]);
    XCTAssertTrue([vc gateSuperconducting]);
    XCTAssertTrue([vc gateReleased]);
    XCTAssertNil([vc gateBlockReason]);
    XCTAssertEqualObjects([vc openNetSummary], @"");

    BMWSAssertRect(vc.rtPlot.frame, NSMakeRect(246, 64, 336, 286));
    BMWSAssertRect(vc.experimentPlot.frame, NSMakeRect(246, 358, 336, 290));
    BMWSAssertRect(vc.fastCoolButton.frame, NSMakeRect(574, 16, 108, 32));
    BMWSAssertRect(vc.stopButton.frame, NSMakeRect(690, 16, 118, 32));
    BMWSAssertRect(vc.returnButton.frame, NSMakeRect(24, 768, 200, 28));

    XCTAssertEqualWithAccuracy(vc.opticalKnob.value, 12.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.opticalKnob.minValue, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.opticalKnob.maxValue, 100.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.opticalKnob.step, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.biasKnob.value, 8.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.biasKnob.minValue, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.biasKnob.maxValue, 20.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.biasKnob.step, 0.1, 1e-9);
    XCTAssertEqual(vc.integrationRotary.positions.count, 4u);
    XCTAssertEqualObjects(vc.integrationRotary.positions, (@[@"1 s", @"10 s", @"60 s", @"300 s"]));
    XCTAssertEqual(vc.integrationRotary.selectedIndex, 1);
    XCTAssertEqualObjects(vc.opticalDisplay.text, @"12");
    XCTAssertEqualObjects(vc.opticalDisplay.unit, @"nW");
    XCTAssertEqualObjects(vc.biasDisplay.text, @"8.0");
    XCTAssertEqualObjects(vc.biasDisplay.unit, @"µA");

    XCTAssertTrue(vc.opticalKnob.enabled);
    XCTAssertTrue(vc.biasKnob.enabled);
    XCTAssertTrue(vc.integrationRotary.enabled);
    XCTAssertTrue(vc.opticalDisplay.enabled);
    XCTAssertTrue(vc.biasDisplay.enabled);
    XCTAssertTrue(vc.fastCoolButton.enabled);
    XCTAssertFalse(vc.stopButton.enabled);
    XCTAssertFalse(vc.runButton.enabled);
    XCTAssertFalse(vc.baseLamp.on);
    XCTAssertFalse(vc.illuminationLamp.on);

    XCTAssertEqual(vc.rtPlot.xValues.count, 0u);
    XCTAssertEqual(vc.rtPlot.yValues.count, 0u);
    XCTAssertEqual(vc.rtPlot.y2Values.count, 0u);
    XCTAssertEqual(vc.experimentPlot.xValues.count, 0u);
    XCTAssertEqual(vc.experimentPlot.yValues.count, 0u);
    XCTAssertEqualObjects(vc.experimentPlot.emptyText, @"Cool to base and run the experiment");
    XCTAssertEqualObjects(vc.experimentPlot.title, @"Light–matter experiment");
    XCTAssertTrue(vc.experimentPlot.xLog, @"MK-02 power sweep is plotted on a log axis");
    XCTAssertFalse(vc.experimentPlot.showFill);

    NSArray<NSValue *> *chips = [vc baseChipRects];
    XCTAssertEqual(chips.count, 4u);
    NSArray<NSValue *> *expected = @[[NSValue valueWithRect:NSMakeRect(604, 110, 92, 30)],
                                     [NSValue valueWithRect:NSMakeRect(704, 110, 92, 30)],
                                     [NSValue valueWithRect:NSMakeRect(604, 148, 92, 30)],
                                     [NSValue valueWithRect:NSMakeRect(704, 148, 92, 30)]];
    for (NSInteger i = 0; i < 4; i++) BMWSAssertRect(chips[(NSUInteger)i].rectValue, expected[(NSUInteger)i].rectValue);

    BMWSClickViewAtPoint(vc.view, NSMakePoint(750, 163));
    XCTAssertEqualWithAccuracy(engine.session.sample.baseTempK, 4.0, 1e-9);
    XCTAssertEqualObjects(toasts.lastObject, @"Base temperature set to 4 K");
    BMWSClickViewAtPoint(vc.view, NSMakePoint(650, 125));
    XCTAssertEqualWithAccuracy(engine.session.sample.baseTempK, 0.010, 1e-9);
    XCTAssertEqualObjects(toasts.lastObject, @"Base temperature set to 10 mK");
    BMWSClickViewAtPoint(vc.view, NSMakePoint(650, 163));
    XCTAssertEqualWithAccuracy(engine.session.sample.baseTempK, 1.5, 1e-9);
    XCTAssertEqualObjects(toasts.lastObject, @"Base temperature set to 1.5 K");
    BMWSClickViewAtPoint(vc.view, NSMakePoint(750, 125));
    XCTAssertEqualWithAccuracy(engine.session.sample.baseTempK, 0.100, 1e-9);
    XCTAssertEqualObjects(toasts.lastObject, @"Base temperature set to 100 mK");
    NSUInteger count = toasts.count;
    BMWSClickViewAtPoint(vc.view, NSMakePoint(500, 125));
    XCTAssertEqual(toasts.count, count);
    XCTAssertFalse(vc.baseLamp.on);
    XCTAssertFalse(vc.illuminationLamp.on);

    engine.cryostatRunning = YES;
    BMWSClickViewAtPoint(vc.view, NSMakePoint(750, 163));
    XCTAssertEqualObjects(toasts.lastObject, @"Cryostat is busy");
    XCTAssertEqualWithAccuracy(engine.session.sample.baseTempK, 0.100, 1e-9);
    engine.cryostatRunning = NO;
    engine.bonding = YES;
    BMWSClickViewAtPoint(vc.view, NSMakePoint(750, 163));
    XCTAssertEqualObjects(toasts.lastObject, @"Cryostat is busy");
    engine.bonding = NO;

    BMSimulationEngine *normal = BMTestEngineReady(@"TC-06");
    double beforeBase = normal.session.sample.baseTempK;
    BMCryostatViewController *normalVC = [[BMCryostatViewController alloc] init];
    normalVC.engine = normal;
    BMTestHostView(normalVC.view);
    NSMutableArray<NSString *> *normalToasts = [NSMutableArray array];
    normalVC.onToast = ^(NSString *message) { [normalToasts addObject:message ?: @""]; };
    XCTAssertFalse([normalVC gateSuperconducting]);
    XCTAssertFalse([normalVC gateReleased]);
    XCTAssertEqualObjects([normalVC gateBlockReason], @"Not a superconducting die");
    XCTAssertFalse(normalVC.opticalKnob.enabled);
    XCTAssertFalse(normalVC.biasKnob.enabled);
    XCTAssertFalse(normalVC.integrationRotary.enabled);
    XCTAssertFalse(normalVC.opticalDisplay.enabled);
    XCTAssertFalse(normalVC.biasDisplay.enabled);
    XCTAssertFalse(normalVC.fastCoolButton.enabled);
    XCTAssertFalse(normalVC.stopButton.enabled);
    XCTAssertFalse(normalVC.runButton.enabled);
    BMWSClickViewAtPoint(normalVC.view, NSMakePoint(750, 163));
    XCTAssertEqualObjects(normalToasts.lastObject, @"Base temperature is unavailable for this die");
    XCTAssertEqualWithAccuracy(normal.session.sample.baseTempK, beforeBase, 1e-9);

    BMSimulationEngine *empty = [[BMSimulationEngine alloc] init];
    BMCryostatViewController *emptyVC = [[BMCryostatViewController alloc] init];
    emptyVC.engine = empty;
    BMTestHostView(emptyVC.view);
    XCTAssertEqualObjects([emptyVC gateBlockReason], @"No sample loaded");
    XCTAssertFalse([emptyVC gateReleased]);
    XCTAssertFalse(emptyVC.fastCoolButton.enabled);
    XCTAssertFalse(emptyVC.stopButton.enabled);
    XCTAssertFalse(emptyVC.runButton.enabled);
    XCTAssertFalse(emptyVC.opticalKnob.enabled);
    XCTAssertNotNil(BMTestRenderView(emptyVC.view));
}

- (void)testCryostatGateBlockReasons {
    BMCryostatViewController *vc = [[BMCryostatViewController alloc] init];
    BMSimulationEngine *engine = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary cryostatSession]];
    vc.engine = engine;
    BMTestHostView(vc.view);

    engine.faults = BMFaultCodeBond;
    XCTAssertFalse([vc gateNoFaults]);
    XCTAssertEqualObjects([vc gateBlockReason], @"Active fault · clear the fault first");
    engine.faults = BMFaultCodeNone;
    engine.state = BMMachineStateFault;
    XCTAssertFalse([vc gateNoFaults]);
    XCTAssertEqualObjects([vc gateBlockReason], @"Active fault · clear the fault first");
    engine.state = BMMachineStateReady;
    engine.estop = YES;
    XCTAssertFalse([vc gateNoFaults]);
    XCTAssertEqualObjects([vc gateBlockReason], @"Active fault · clear the fault first");
    engine.estop = NO;

    engine.session.bonds[0].grade = BMBondGradeC;
    engine.session.bonds[1].grade = BMBondGradeC;
    engine.session.bonds[2].grade = BMBondGradeC;
    engine.session.bonds[3].grade = BMBondGradeC;
    XCTAssertFalse([vc gateYield]);
    XCTAssertFalse([vc gateReleased]);
    XCTAssertEqualWithAccuracy(engine.session.yieldPercent, 84.4, 0.05);
    XCTAssertEqualObjects([vc gateBlockReason], @"Yield 84.4 % is below 90 %");
    [vc refresh];
    XCTAssertFalse(vc.fastCoolButton.enabled);
    XCTAssertFalse(vc.runButton.enabled);

    BMSimulationEngine *off = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary cryostatSession]];
    BMCryostatViewController *offVC = [[BMCryostatViewController alloc] init];
    offVC.engine = off;
    BMTestHostView(offVC.view);
    off.powerOn = NO;
    [offVC refresh];
    XCTAssertEqualObjects([offVC gateBlockReason], @"Bonder power is off");
    XCTAssertTrue([offVC gateReleased]);
    XCTAssertFalse(offVC.fastCoolButton.enabled);

    off.powerOn = YES;
    off.bonding = YES;
    [offVC refresh];
    XCTAssertEqualObjects([offVC gateBlockReason], @"Bond sequence in progress");
    XCTAssertFalse(offVC.fastCoolButton.enabled);

    BMSimulationEngine *open = BMTestEngineReady(@"MK-02");
    BMCryostatViewController *openVC = [[BMCryostatViewController alloc] init];
    openVC.engine = open;
    BMTestHostView(openVC.view);
    XCTAssertFalse([openVC gateAllNetsClosed]);
    XCTAssertEqualObjects([openVC openNetSummary], @"K01 K02 K03 K04 +12");
    XCTAssertEqualObjects([openVC gateBlockReason], @"0 of 16 nets closed · open: K01 K02 K03 K04 +12");
    XCTAssertFalse(openVC.fastCoolButton.enabled);
    for (NSInteger i = 0; i < 12; i++) open.session.sample.nets[(NSUInteger)i].closed = YES;
    XCTAssertEqualObjects([openVC openNetSummary], @"K13 K14 K15 K16");
    XCTAssertEqualObjects([openVC gateBlockReason], @"12 of 16 nets closed · open: K13 K14 K15 K16");

    BMSimulationEngine *demo = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary demoSession]];
    BMCryostatViewController *demoVC = [[BMCryostatViewController alloc] init];
    demoVC.engine = demo;
    BMTestHostView(demoVC.view);
    XCTAssertEqualObjects([demoVC gateBlockReason], @"9 of 12 nets closed · open: BUS.A BUS.B GND");
    XCTAssertFalse([demoVC gateReleased]);
}

- (void)testCryostatCooldownExperimentRevealAndControls {
    BMSimulationEngine *engine = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary cryostatSession]];
    BMCryostatViewController *vc = [[BMCryostatViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);
    NSMutableArray<NSString *> *toasts = [NSMutableArray array];
    vc.onToast = ^(NSString *message) { [toasts addObject:message ?: @""]; };

    NSBitmapImageRep *initialRep = BMTestRenderView(vc.view);
    XCTAssertTrue(BMTestBitmapHasVariation(initialRep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(initialRep), 16);
    NSString *initialDigest = BMTestBitmapDigest(initialRep);

    BMWSClickButton(vc.fastCoolButton);
    XCTAssertTrue(engine.cryostatAtBase);
    XCTAssertFalse(engine.cryostatRunning);
    XCTAssertEqual(engine.state, BMMachineStateMeasuring);
    XCTAssertTrue(engine.experimentComplete);
    XCTAssertEqualObjects(toasts.lastObject, @"Cooldown complete · 100 mK");
    XCTAssertEqual(vc.rtPlot.xValues.count, 96u);
    XCTAssertEqual(vc.rtPlot.yValues.count, 96u);
    XCTAssertEqual(vc.rtPlot.y2Values.count, 96u);
    CGFloat maxR = 0;
    for (NSNumber *v in vc.rtPlot.yValues) maxR = fmax(maxR, v.doubleValue);
    for (NSNumber *v in vc.rtPlot.y2Values) XCTAssertEqualWithAccuracy(v.doubleValue, maxR, 1e-9);
    XCTAssertEqual(vc.experimentPlot.xValues.count, 80u);
    XCTAssertEqual(vc.experimentPlot.yValues.count, 80u);
    XCTAssertEqual(vc.experimentPlot.y2Values.count, 80u);
    XCTAssertEqualObjects(vc.experimentPlot.title, @"Resonance shift vs optical power");
    XCTAssertEqualObjects(vc.experimentPlot.xLabel, @"nW · log");
    XCTAssertEqualObjects(vc.experimentPlot.yLabel, @"Δf/f");
    XCTAssertTrue(vc.experimentPlot.xLog);
    XCTAssertFalse(vc.experimentPlot.yLog);
    XCTAssertFalse(vc.experimentPlot.showFill);
    XCTAssertEqualObjects(vc.experimentPlot.legend1, @"1550 nm on");
    XCTAssertEqualObjects(vc.experimentPlot.legend2, @"dark");
    XCTAssertEqualWithAccuracy(vc.revealProgress, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.rtPlot.visibleFraction, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.experimentPlot.visibleFraction, 0.0, 1e-9);
    XCTAssertTrue(vc.baseLamp.on);
    XCTAssertTrue(vc.illuminationLamp.on);
    XCTAssertFalse(vc.fastCoolButton.enabled);
    XCTAssertFalse(vc.stopButton.enabled);
    XCTAssertTrue(vc.runButton.enabled);
    NSString *revealStart = BMWSDigest(vc.view);
    XCTAssertNotEqualObjects(initialDigest, revealStart);

    [vc tick:0.45];
    XCTAssertEqualWithAccuracy(vc.revealProgress, 0.5, 1e-6);
    XCTAssertEqualWithAccuracy(vc.rtPlot.visibleFraction, 0.5, 1e-6);
    XCTAssertEqualWithAccuracy(vc.experimentPlot.visibleFraction, 0.5, 1e-6);
    [vc tick:0.45];
    XCTAssertEqualWithAccuracy(vc.revealProgress, 1.0, 1e-9);
    NSString *revealed = BMWSDigest(vc.view);
    XCTAssertNotEqualObjects(revealStart, revealed);

    BMWSClickButton(vc.runButton);
    XCTAssertEqualObjects(toasts.lastObject, @"Experiment complete · data set refreshed");
    XCTAssertTrue(engine.experimentComplete);
    XCTAssertEqualWithAccuracy(vc.revealProgress, 1.0, 1e-9);

    BMWSClickViewAtPoint(vc.view, NSMakePoint(750, 163));
    XCTAssertEqualWithAccuracy(engine.session.sample.baseTempK, 4.0, 1e-9);
    XCTAssertEqualWithAccuracy(engine.cryostatTemperatureK, 4.0, 1e-9);
    XCTAssertEqualObjects(toasts.lastObject, @"Base temperature set to 4 K");
    XCTAssertEqual(vc.rtPlot.xValues.count, 96u);
    XCTAssertEqual(vc.experimentPlot.xValues.count, 80u);
    XCTAssertEqualWithAccuracy(vc.revealProgress, 0.0, 1e-9);
    [vc tick:0.9];
    XCTAssertEqualWithAccuracy(vc.revealProgress, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.rtPlot.visibleFraction, 1.0, 1e-9);
    BMWSClickViewAtPoint(vc.view, NSMakePoint(750, 125));
    XCTAssertEqualWithAccuracy(engine.session.sample.baseTempK, 0.100, 1e-9);
    XCTAssertEqualObjects(toasts.lastObject, @"Base temperature set to 100 mK");
    [vc tick:0.9];

    void (^alreadyCool)(void) = vc.fastCoolButton.onPress;
    XCTAssertNotNil(alreadyCool);
    alreadyCool();
    XCTAssertEqualObjects(toasts.lastObject, @"Cryostat already at base temperature");

    BMSimulationEngine *fresh = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary cryostatSession]];
    BMCryostatViewController *freshVC = [[BMCryostatViewController alloc] init];
    freshVC.engine = fresh;
    BMTestHostView(freshVC.view);
    NSMutableArray<NSString *> *freshToasts = [NSMutableArray array];
    freshVC.onToast = ^(NSString *message) { [freshToasts addObject:message ?: @""]; };
    void (^runEarly)(void) = freshVC.runButton.onPress;
    XCTAssertNotNil(runEarly);
    runEarly();
    XCTAssertEqualObjects(freshToasts.lastObject, @"Cool the cryostat to base temperature first");

    BMSimulationEngine *normal = BMTestEngineReady(@"TC-06");
    BMCryostatViewController *normalVC = [[BMCryostatViewController alloc] init];
    normalVC.engine = normal;
    BMTestHostView(normalVC.view);
    NSMutableArray<NSString *> *normalToasts = [NSMutableArray array];
    normalVC.onToast = ^(NSString *message) { [normalToasts addObject:message ?: @""]; };
    void (^runNormal)(void) = normalVC.runButton.onPress;
    XCTAssertNotNil(runNormal);
    runNormal();
    XCTAssertEqualObjects(normalToasts.lastObject, @"This die is not superconducting");

    BMSimulationEngine *open = BMTestEngineReady(@"MK-02");
    BMCryostatViewController *openVC = [[BMCryostatViewController alloc] init];
    openVC.engine = open;
    BMTestHostView(openVC.view);
    NSMutableArray<NSString *> *openToasts = [NSMutableArray array];
    openVC.onToast = ^(NSString *message) { [openToasts addObject:message ?: @""]; };
    void (^fastBlocked)(void) = openVC.fastCoolButton.onPress;
    XCTAssertNotNil(fastBlocked);
    fastBlocked();
    XCTAssertEqualObjects(openToasts.lastObject, @"0 of 16 nets closed · open: K01 K02 K03 K04 +12");
    XCTAssertFalse(open.cryostatRunning);

    BMSimulationEngine *cooling = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary cryostatSession]];
    BMCryostatViewController *coolingVC = [[BMCryostatViewController alloc] init];
    coolingVC.engine = cooling;
    BMTestHostView(coolingVC.view);
    NSMutableArray<NSString *> *coolingToasts = [NSMutableArray array];
    coolingVC.onToast = ^(NSString *message) { [coolingToasts addObject:message ?: @""]; };
    XCTAssertTrue([cooling startCooldown]);
    [coolingVC refresh];
    XCTAssertTrue(cooling.cryostatRunning);
    XCTAssertTrue(coolingVC.stopButton.enabled);
    XCTAssertFalse(coolingVC.fastCoolButton.enabled);
    XCTAssertFalse(coolingVC.runButton.enabled);
    NSString *coolingDigest = BMWSDigest(coolingVC.view);
    BMTestAdvance(cooling, 1.0);
    XCTAssertGreaterThan(cooling.cryostatProgress, 0.0);
    BMWSClickButton(coolingVC.stopButton);
    XCTAssertFalse(cooling.cryostatRunning);
    XCTAssertEqual(cooling.state, BMMachineStateReady);
    XCTAssertEqualObjects(coolingToasts.lastObject, @"Cooldown aborted");
    XCTAssertFalse(coolingVC.stopButton.enabled);
    XCTAssertTrue(coolingVC.fastCoolButton.enabled);
    NSString *stoppedDigest = BMWSDigest(coolingVC.view);
    XCTAssertNotEqualObjects(coolingDigest, stoppedDigest);

    NSString *knobA = BMWSDigest(coolingVC.view);
    [coolingVC.opticalKnob setValue:37.0 notify:YES];
    XCTAssertEqualWithAccuracy(coolingVC.opticalPowerNW, 37.0, 1e-9);
    XCTAssertEqualObjects(coolingVC.opticalDisplay.text, @"37");
    NSString *knobB = BMWSDigest(coolingVC.view);
    XCTAssertNotEqualObjects(knobA, knobB);
    [coolingVC.biasKnob setValue:14.3 notify:YES];
    XCTAssertEqualWithAccuracy(coolingVC.biasMicroA, 14.3, 1e-9);
    XCTAssertEqualObjects(coolingVC.biasDisplay.text, @"14.3");
    NSString *knobC = BMWSDigest(coolingVC.view);
    XCTAssertNotEqualObjects(knobB, knobC);
    BMWSRotaryClick(coolingVC.integrationRotary, 0);
    XCTAssertEqual(coolingVC.integrationIndex, 2);
    XCTAssertEqual(coolingVC.integrationRotary.selectedIndex, 2);
    NSString *knobD = BMWSDigest(coolingVC.view);
    XCTAssertNotEqualObjects(knobC, knobD);
    BMWSRotaryClick(coolingVC.integrationRotary, NSEventModifierFlagOption);
    XCTAssertEqual(coolingVC.integrationIndex, 1);
    [coolingVC.opticalKnob setValue:0.0 notify:YES];
    XCTAssertEqualWithAccuracy(coolingVC.opticalPowerNW, 1.0, 1e-9);
    XCTAssertEqualObjects(coolingVC.opticalDisplay.text, @"1");
    [coolingVC.opticalKnob setValue:100.0 notify:YES];
    XCTAssertEqualObjects(coolingVC.opticalDisplay.text, @"100");
    [coolingVC.biasKnob setValue:25.0 notify:YES];
    XCTAssertEqualWithAccuracy(coolingVC.biasMicroA, 20.0, 1e-9);
    XCTAssertEqualObjects(coolingVC.biasDisplay.text, @"20.0");
    [coolingVC.biasKnob setValue:0.0 notify:YES];
    XCTAssertEqualObjects(coolingVC.biasDisplay.text, @"0.0");

    BMSimulationEngine *shot = [[BMSimulationEngine alloc] initWithSession:[BMSampleLibrary cryostatSession]];
    shot.screenshotMode = YES;
    BMCryostatViewController *shotVC = [[BMCryostatViewController alloc] init];
    shotVC.engine = shot;
    BMTestHostView(shotVC.view);
    [shot fastCool];
    [shotVC refresh];
    XCTAssertTrue(shot.experimentComplete);
    XCTAssertEqualWithAccuracy(shotVC.revealProgress, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(shotVC.rtPlot.visibleFraction, 1.0, 1e-9);
    [shotVC tick:0.1];
    XCTAssertEqualWithAccuracy(shotVC.revealProgress, 1.0, 1e-9);
    [shotVC resetForNewSession];
    XCTAssertEqualWithAccuracy(shotVC.revealProgress, 1.0, 1e-9);
}

#pragma mark - Recipes workspace

- (void)testRecipesLibraryDefaultsReadOnlyAndControlSync {
    BMTestStateSnapshot *snap = BMTestSnapshotState();
    BMWSResetUserRecipes();

    BMSimulationEngine *engine = BMTestEngineReady(@"SQ-01");
    BMRecipesViewController *vc = [[BMRecipesViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);
    NSMutableArray<NSString *> *toasts = [NSMutableArray array];
    vc.onToast = ^(NSString *message) { [toasts addObject:message ?: @""]; };

    XCTAssertEqual([vc allRecipes].count, 6u);
    NSArray<NSString *> *idents = @[@"AL-25-SC", @"AL-25-NBTIN", @"AL-25-GAAS", @"AL-50-PWR", @"AL-12-FINE", @"AU-25-GOLD"];
    NSArray<BMRecipe *> *all = [vc allRecipes];
    for (NSInteger i = 0; i < 6; i++) {
        XCTAssertEqualObjects(all[(NSUInteger)i].identifier, idents[(NSUInteger)i]);
        XCTAssertTrue(all[(NSUInteger)i].builtIn);
        XCTAssertEqual(all[(NSUInteger)i].validationWarnings.count, 0u);
    }
    XCTAssertEqualObjects(vc.selectedIdentifier, @"AL-25-SC");
    XCTAssertNotNil(vc.editingRecipe);
    XCTAssertFalse(vc.editable);
    XCTAssertEqual(vc.listScroll, 0);
    XCTAssertEqualObjects(vc.editingRecipe.identifier, @"AL-25-SC");

    BMWSAssertRect(vc.p1Knob.frame, NSMakeRect(264, 178, 48, 48));
    BMWSAssertRect(vc.t1Knob.frame, NSMakeRect(364, 178, 48, 48));
    BMWSAssertRect(vc.f1Knob.frame, NSMakeRect(464, 178, 48, 48));
    BMWSAssertRect(vc.p2Knob.frame, NSMakeRect(264, 294, 48, 48));
    BMWSAssertRect(vc.t2Knob.frame, NSMakeRect(364, 294, 48, 48));
    BMWSAssertRect(vc.f2Knob.frame, NSMakeRect(464, 294, 48, 48));
    BMWSAssertRect(vc.stageKnob.frame, NSMakeRect(264, 410, 48, 48));
    BMWSAssertRect(vc.rampKnob.frame, NSMakeRect(364, 410, 48, 48));
    BMWSAssertRect(vc.loopKnob.frame, NSMakeRect(264, 530, 48, 48));
    BMWSAssertRect(vc.tailKnob.frame, NSMakeRect(364, 530, 48, 48));
    BMWSAssertRect(vc.pullbackKnob.frame, NSMakeRect(464, 530, 48, 48));
    BMWSAssertRect(vc.rampToggle.frame, NSMakeRect(508, 406, 44, 24));
    BMWSAssertRect(vc.highPowerToggle.frame, NSMakeRect(508, 438, 44, 24));
    BMWSAssertRect(vc.stitchToggle.frame, NSMakeRect(508, 470, 44, 24));
    BMWSAssertRect(vc.diameterRotary.frame, NSMakeRect(238, 644, 150, 32));
    BMWSAssertRect(vc.materialRotary.frame, NSMakeRect(398, 644, 150, 32));
    BMWSAssertRect(vc.stitchRotary.frame, NSMakeRect(238, 700, 150, 32));
    BMWSAssertRect(vc.donut.frame, NSMakeRect(586, 96, 124, 124));
    BMWSAssertRect(vc.revertButton.frame, NSMakeRect(484, 16, 88, 32));
    BMWSAssertRect(vc.duplicateButton.frame, NSMakeRect(580, 16, 104, 32));
    BMWSAssertRect(vc.saveButton.frame, NSMakeRect(692, 16, 116, 32));
    BMWSAssertRect(vc.applyButton.frame, NSMakeRect(588, 230, 208, 32));

    XCTAssertEqualWithAccuracy(vc.p1Knob.value, 0.55, 1e-9);
    XCTAssertEqualWithAccuracy(vc.t1Knob.value, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.f1Knob.value, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.p2Knob.value, 0.48, 1e-9);
    XCTAssertEqualWithAccuracy(vc.t2Knob.value, 40.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.f2Knob.value, 40.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.stageKnob.value, 120.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.rampKnob.value, 60.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.loopKnob.value, 8.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.tailKnob.value, 6.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.pullbackKnob.value, 35.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.p1Knob.maxValue, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.p2Knob.maxValue, 1.0, 1e-9);
    XCTAssertTrue(vc.rampToggle.on);
    XCTAssertFalse(vc.highPowerToggle.on);
    XCTAssertFalse(vc.stitchToggle.on);
    XCTAssertEqual(vc.diameterRotary.selectedIndex, 1);
    XCTAssertEqual(vc.materialRotary.selectedIndex, 0);
    XCTAssertEqual(vc.stitchRotary.selectedIndex, 1);
    XCTAssertEqualObjects(vc.donut.caption, @"PREDICTED");
    XCTAssertGreaterThan(vc.donut.fraction, 0.0);
    XCTAssertLessThanOrEqual(vc.donut.fraction, 1.0);
    CGFloat predictedQ = [vc predictedQualityForRecipe:vc.editingRecipe sample:[vc previewSample]];
    NSString *predictedText = [NSString stringWithFormat:@"%.0f%%", predictedQ];
    XCTAssertEqualObjects(vc.donut.centerText, predictedText);
    XCTAssertEqualWithAccuracy(vc.donut.fraction, predictedQ / 100.0, 1e-9);

    XCTAssertTrue(vc.applyButton.enabled);
    XCTAssertTrue(vc.duplicateButton.enabled);
    XCTAssertFalse(vc.saveButton.enabled);
    XCTAssertFalse(vc.revertButton.enabled);
    XCTAssertFalse([vc isDirty]);
    XCTAssertFalse(vc.editable);

    NSUInteger toastCount = toasts.count;
    [vc.p1Knob setValue:0.80 notify:YES];
    XCTAssertEqualObjects(toasts.lastObject, @"Built-in recipe is read-only · duplicate it to edit");
    XCTAssertEqual(toasts.count, toastCount + 1);
    XCTAssertEqualWithAccuracy(vc.editingRecipe.power1, 0.55, 1e-9);
    XCTAssertEqualWithAccuracy(vc.p1Knob.value, 0.55, 1e-9);
    [vc.p1Knob setValue:0.90 notify:YES];
    XCTAssertEqual(toasts.count, toastCount + 1, @"Read-only toast is throttled");
    vc.lastReadOnlyToast = -100.0;
    [vc.p1Knob setValue:0.80 notify:YES];
    XCTAssertEqual(toasts.count, toastCount + 2);

    [vc selectRecipeWithIdentifier:@"AL-50-PWR"];
    XCTAssertEqualObjects(vc.selectedIdentifier, @"AL-50-PWR");
    XCTAssertFalse(vc.editable);
    XCTAssertEqualWithAccuracy(vc.p1Knob.maxValue, 2.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.p2Knob.maxValue, 2.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.p1Knob.value, 1.45, 1e-9);
    XCTAssertEqualWithAccuracy(vc.t1Knob.value, 70.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.f1Knob.value, 95.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.p2Knob.value, 1.25, 1e-9);
    XCTAssertEqualWithAccuracy(vc.t2Knob.value, 60.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.f2Knob.value, 85.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.stageKnob.value, 150.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.rampKnob.value, 70.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.loopKnob.value, 10.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.tailKnob.value, 8.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.pullbackKnob.value, 45.0, 1e-9);
    XCTAssertTrue(vc.rampToggle.on);
    XCTAssertTrue(vc.highPowerToggle.on);
    XCTAssertFalse(vc.stitchToggle.on);
    XCTAssertEqual(vc.diameterRotary.selectedIndex, 2);
    XCTAssertEqual(vc.materialRotary.selectedIndex, 0);
    XCTAssertEqual(vc.stitchRotary.selectedIndex, 1);

    [vc selectRecipeWithIdentifier:@"AL-12-FINE"];
    XCTAssertEqual(vc.diameterRotary.selectedIndex, 0);
    XCTAssertEqualWithAccuracy(vc.p1Knob.value, 0.32, 1e-9);
    XCTAssertEqualWithAccuracy(vc.stageKnob.value, 110.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.loopKnob.value, 6.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.tailKnob.value, 4.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.pullbackKnob.value, 30.0, 1e-9);
    [vc selectRecipeWithIdentifier:@"AU-25-GOLD"];
    XCTAssertEqual(vc.materialRotary.selectedIndex, 1);
    XCTAssertEqual(vc.diameterRotary.selectedIndex, 1);
    XCTAssertEqualObjects(vc.editingRecipe.wireMaterial, @"Au");
    [vc selectRecipeWithIdentifier:@"AL-25-NBTIN"];
    XCTAssertEqualWithAccuracy(vc.p1Knob.value, 0.73, 1e-9);
    XCTAssertEqualWithAccuracy(vc.f1Knob.value, 58.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.p2Knob.value, 0.63, 1e-9);
    XCTAssertEqualWithAccuracy(vc.f2Knob.value, 52.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.stageKnob.value, 138.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.rampKnob.value, 60.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.loopKnob.value, 8.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.tailKnob.value, 6.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.pullbackKnob.value, 35.0, 1e-9);
    [vc selectRecipeWithIdentifier:@"DOES-NOT-EXIST"];
    XCTAssertEqualObjects(vc.selectedIdentifier, @"AL-25-NBTIN");

    [vc setEngine:BMTestEngineReady(@"MK-02")];
    XCTAssertEqualObjects(vc.selectedIdentifier, @"AL-25-NBTIN");
    XCTAssertEqual(vc.listScroll, 0);

    BMSimulationEngine *empty = [[BMSimulationEngine alloc] init];
    BMRecipesViewController *emptyVC = [[BMRecipesViewController alloc] init];
    emptyVC.engine = empty;
    BMTestHostView(emptyVC.view);
    XCTAssertFalse(emptyVC.applyButton.enabled);
    XCTAssertFalse(emptyVC.duplicateButton.enabled);
    XCTAssertFalse(emptyVC.saveButton.enabled);
    XCTAssertFalse(emptyVC.revertButton.enabled);
    XCTAssertNotNil(BMTestRenderView(emptyVC.view));

    BMTestRestoreState(snap);
}

- (void)testRecipesDuplicateEditSaveRevertApply {
    BMTestStateSnapshot *snap = BMTestSnapshotState();
    BMWSResetUserRecipes();

    BMSimulationEngine *engine = BMTestEngineReady(@"SQ-01");
    BMRecipesViewController *vc = [[BMRecipesViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);
    NSMutableArray<NSString *> *toasts = [NSMutableArray array];
    vc.onToast = ^(NSString *message) { [toasts addObject:message ?: @""]; };

    BMWSClickButton(vc.duplicateButton);
    XCTAssertEqualObjects(vc.selectedIdentifier, @"AL-25-SC-COPY");
    XCTAssertTrue(vc.editable);
    XCTAssertFalse(vc.editingRecipe.builtIn);
    XCTAssertEqualObjects(vc.editingRecipe.name, @"Al 25 µm · Superconducting · Custom");
    XCTAssertEqual([BMStore shared].userRecipes.count, 1u);
    XCTAssertEqualObjects(toasts.lastObject, @"Duplicated as AL-25-SC-COPY · editable");
    XCTAssertFalse([vc isDirty]);
    XCTAssertFalse(vc.saveButton.enabled);
    XCTAssertFalse(vc.revertButton.enabled);
    XCTAssertTrue(vc.applyButton.enabled);
    XCTAssertTrue(vc.duplicateButton.enabled);

    [vc selectRecipeWithIdentifier:@"AL-25-SC"];
    BMWSClickButton(vc.duplicateButton);
    XCTAssertEqualObjects(vc.selectedIdentifier, @"AL-25-SC-COPY2");
    XCTAssertEqual([BMStore shared].userRecipes.count, 2u);

    [vc selectRecipeWithIdentifier:@"AL-25-SC-COPY"];
    XCTAssertTrue(vc.editable);
    NSString *copyBefore = BMWSDigest(vc.view);
    [vc.p1Knob setValue:0.60 notify:YES];
    XCTAssertEqualWithAccuracy(vc.editingRecipe.power1, 0.60, 1e-9);
    XCTAssertTrue([vc isDirty]);
    XCTAssertTrue(vc.saveButton.enabled);
    XCTAssertTrue(vc.revertButton.enabled);
    BMRecipe *source = [vc sourceRecipeWithIdentifier:@"AL-25-SC-COPY"];
    XCTAssertEqualWithAccuracy(source.power1, 0.55, 1e-9);
    NSString *copyEdited = BMWSDigest(vc.view);
    XCTAssertNotEqualObjects(copyBefore, copyEdited);

    BMWSClickButton(vc.saveButton);
    source = [vc sourceRecipeWithIdentifier:@"AL-25-SC-COPY"];
    XCTAssertEqualWithAccuracy(source.power1, 0.60, 1e-9);
    XCTAssertFalse([vc isDirty]);
    XCTAssertFalse(vc.saveButton.enabled);
    XCTAssertEqualObjects(toasts.lastObject, @"Recipe AL-25-SC-COPY saved to Application Support");
    XCTAssertTrue([[NSFileManager defaultManager] fileExistsAtPath:BMTestRecipesPath()]);
    NSString *json = [NSString stringWithContentsOfFile:BMTestRecipesPath() encoding:NSUTF8StringEncoding error:nil];
    XCTAssertTrue([json containsString:@"AL-25-SC-COPY"]);

    [vc.p1Knob setValue:0.70 notify:YES];
    XCTAssertTrue([vc isDirty]);
    BMWSClickButton(vc.revertButton);
    XCTAssertEqualWithAccuracy(vc.editingRecipe.power1, 0.60, 1e-9);
    XCTAssertFalse([vc isDirty]);
    XCTAssertEqualObjects(toasts.lastObject, @"Changes reverted");

    BMWSToggle(vc.highPowerToggle);
    XCTAssertTrue(vc.editingRecipe.highPower);
    XCTAssertEqualWithAccuracy(vc.p1Knob.maxValue, 2.0, 1e-9);
    XCTAssertTrue([vc isDirty]);
    BMWSToggle(vc.stitchToggle);
    XCTAssertTrue(vc.editingRecipe.stitchEnabled);
    BMWSToggle(vc.rampToggle);
    XCTAssertFalse(vc.editingRecipe.rampEnabled);
    BMWSRotaryClick(vc.materialRotary, 0);
    XCTAssertEqualObjects(vc.editingRecipe.wireMaterial, @"Au");
    BMWSRotaryClick(vc.diameterRotary, 0);
    XCTAssertEqualWithAccuracy(vc.editingRecipe.wireDiameterUM, 50.0, 1e-9);
    BMWSRotaryClick(vc.stitchRotary, 0);
    XCTAssertEqualObjects(vc.editingRecipe.stitchMode, @"1-2-1");
    XCTAssertTrue(vc.saveButton.enabled);
    BMWSClickButton(vc.revertButton);
    XCTAssertFalse(vc.editingRecipe.highPower);
    XCTAssertFalse(vc.editingRecipe.stitchEnabled);
    XCTAssertTrue(vc.editingRecipe.rampEnabled);
    XCTAssertEqualObjects(vc.editingRecipe.wireMaterial, @"Al");
    XCTAssertEqualWithAccuracy(vc.editingRecipe.wireDiameterUM, 25.0, 1e-9);
    XCTAssertEqualObjects(vc.editingRecipe.stitchMode, @"1-2-2");
    XCTAssertFalse([vc isDirty]);

    [vc.p1Knob setValue:0.62 notify:YES];
    XCTAssertTrue([vc isDirty]);
    BMWSClickButton(vc.applyButton);
    XCTAssertEqualObjects(engine.session.recipe.identifier, @"AL-25-SC-COPY");
    XCTAssertEqualWithAccuracy(engine.session.recipe.power1, 0.62, 1e-9);
    XCTAssertFalse([vc isDirty]);
    XCTAssertTrue([vc isApplied]);
    XCTAssertEqualObjects(toasts.lastObject, @"Recipe AL-25-SC-COPY applied to SQ-01 · saved");
    source = [vc sourceRecipeWithIdentifier:@"AL-25-SC-COPY"];
    XCTAssertEqualWithAccuracy(source.power1, 0.62, 1e-9);

    [vc selectRecipeWithIdentifier:@"AL-25-NBTIN"];
    BMWSClickButton(vc.applyButton);
    XCTAssertEqualObjects(engine.session.recipe.identifier, @"AL-25-NBTIN");
    XCTAssertEqualObjects(toasts.lastObject, @"Recipe AL-25-NBTIN applied to SQ-01");

    [vc selectRecipeWithIdentifier:@"AL-25-SC-COPY"];
    [vc refresh];
    engine.bonding = YES;
    [vc refresh];
    XCTAssertFalse(vc.applyButton.enabled);
    void (^applyPress)(void) = vc.applyButton.onPress;
    XCTAssertNotNil(applyPress);
    applyPress();
    XCTAssertEqualObjects(toasts.lastObject, @"Bond sequence in progress");
    XCTAssertEqualObjects(engine.session.recipe.identifier, @"AL-25-NBTIN");
    engine.bonding = NO;

    BMTestRestoreState(snap);
}

- (void)testRecipesWarningsListScrollingAndRendering {
    BMTestStateSnapshot *snap = BMTestSnapshotState();
    BMWSResetUserRecipes();

    BMSimulationEngine *engine = BMTestEngineReady(@"SQ-01");
    BMRecipesViewController *vc = [[BMRecipesViewController alloc] init];
    vc.engine = engine;
    BMTestHostView(vc.view);
    NSMutableArray<NSString *> *toasts = [NSMutableArray array];
    vc.onToast = ^(NSString *message) { [toasts addObject:message ?: @""]; };

    NSBitmapImageRep *initialRep = BMTestRenderView(vc.view);
    XCTAssertTrue(BMTestBitmapHasVariation(initialRep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(initialRep), 16);
    NSString *initialDigest = BMTestBitmapDigest(initialRep);

    BMRecipe *bad = [[BMRecipe alloc] init];
    bad.power1 = 1.5;
    bad.power2 = 0.5;
    bad.highPower = NO;
    bad.wireDiameterUM = 60.0;
    bad.tailMil = 1.0;
    bad.pullbackPct = 10.0;
    bad.loopHeightMil = 14.0;
    bad.rampEnabled = NO;
    bad.stageTempC = 220.0;
    NSArray<NSString *> *warnings = [bad validationWarnings];
    XCTAssertEqual(warnings.count, 7u);
    XCTAssertTrue([warnings containsObject:@"Ultrasonic power exceeds the selected range."]);
    XCTAssertTrue([warnings containsObject:@"Wire diameter is outside 12.7–50.8 µm."]);
    XCTAssertTrue([warnings containsObject:@"Short tail may starve the next bond."]);
    XCTAssertTrue([warnings containsObject:@"Pull-back below 15% may not sever the wire."]);
    XCTAssertTrue([warnings containsObject:@"High loop may sag or sweep."]);
    XCTAssertTrue([warnings containsObject:@"Force ramp off increases damage risk on fragile dies."]);
    XCTAssertTrue([warnings containsObject:@"Stage temperature above 200 °C accelerates oxidation."]);
    bad.pullbackPct = 90.0;
    warnings = [bad validationWarnings];
    XCTAssertEqual(warnings.count, 7u);
    XCTAssertTrue([warnings containsObject:@"Pull-back above 80% risks heel damage."]);
    XCTAssertFalse([warnings containsObject:@"Pull-back below 15% may not sever the wire."]);
    bad.highPower = YES;
    bad.wireDiameterUM = 25.0;
    bad.tailMil = 6.0;
    bad.pullbackPct = 35.0;
    bad.loopHeightMil = 8.0;
    bad.rampEnabled = YES;
    bad.stageTempC = 120.0;
    XCTAssertEqual([bad validationWarnings].count, 0u);

    BMWSClickButton(vc.duplicateButton);
    XCTAssertEqualObjects(vc.selectedIdentifier, @"AL-25-SC-COPY");
    [vc.tailKnob setValue:2.0 notify:YES];
    [vc.pullbackKnob setValue:10.0 notify:YES];
    [vc.loopKnob setValue:14.0 notify:YES];
    BMWSToggle(vc.rampToggle);
    [vc.stageKnob setValue:220.0 notify:YES];
    XCTAssertEqual(vc.editingRecipe.validationWarnings.count, 5u);
    XCTAssertTrue([vc.editingRecipe.validationWarnings containsObject:@"Short tail may starve the next bond."]);
    XCTAssertTrue([vc.editingRecipe.validationWarnings containsObject:@"Pull-back below 15% may not sever the wire."]);
    XCTAssertTrue([vc.editingRecipe.validationWarnings containsObject:@"High loop may sag or sweep."]);
    XCTAssertTrue([vc.editingRecipe.validationWarnings containsObject:@"Force ramp off increases damage risk on fragile dies."]);
    XCTAssertTrue([vc.editingRecipe.validationWarnings containsObject:@"Stage temperature above 200 °C accelerates oxidation."]);
    XCTAssertTrue(vc.saveButton.enabled);
    NSString *editedDigest = BMWSDigest(vc.view);
    XCTAssertNotEqualObjects(initialDigest, editedDigest);

    BMWSClickButton(vc.revertButton);
    [vc selectRecipeWithIdentifier:@"AL-50-PWR"];
    NSString *powerDigest = BMWSDigest(vc.view);
    XCTAssertNotEqualObjects(initialDigest, powerDigest);
    BMWSClickButton(vc.duplicateButton);
    XCTAssertEqualObjects(vc.selectedIdentifier, @"AL-50-PWR-COPY");
    BMWSToggle(vc.highPowerToggle);
    XCTAssertFalse(vc.editingRecipe.highPower);
    XCTAssertEqualWithAccuracy(vc.p1Knob.maxValue, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.editingRecipe.power1, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.editingRecipe.power2, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.p1Knob.value, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(vc.p2Knob.value, 1.0, 1e-9);

    [vc selectRecipeWithIdentifier:@"AL-25-SC"];
    BMWSClickButton(vc.duplicateButton);
    [vc selectRecipeWithIdentifier:@"AL-25-SC"];
    BMWSClickButton(vc.duplicateButton);
    [vc selectRecipeWithIdentifier:@"AL-25-SC"];
    BMWSClickButton(vc.duplicateButton);
    XCTAssertEqual([vc allRecipes].count, 11u);
    XCTAssertEqual(vc.listScroll, 3);
    [vc selectRecipeWithIdentifier:@"AL-25-SC"];
    XCTAssertEqual(vc.listScroll, 0);

    [vc handleScroll:BMFakeScroll(-10, NO, 0) atPoint:NSMakePoint(50, 200)];
    XCTAssertEqual(vc.listScroll, 1);
    [vc handleScroll:BMFakeScroll(10, NO, 0) atPoint:NSMakePoint(50, 200)];
    XCTAssertEqual(vc.listScroll, 0);
    [vc handleScroll:BMFakeScroll(-48, YES, 0) atPoint:NSMakePoint(50, 200)];
    XCTAssertEqual(vc.listScroll, 2);
    [vc handleScroll:BMFakeScroll(-5, YES, 0) atPoint:NSMakePoint(50, 200)];
    XCTAssertEqual(vc.listScroll, 3);
    [vc handleScroll:BMFakeScroll(-100, NO, 0) atPoint:NSMakePoint(300, 200)];
    XCTAssertEqual(vc.listScroll, 3);
    [vc handleScroll:BMFakeScroll(-100, NO, 0) atPoint:NSMakePoint(50, 800)];
    XCTAssertEqual(vc.listScroll, 3);
    [vc handleScroll:BMFakeScroll(0, NO, 0) atPoint:NSMakePoint(50, 200)];
    XCTAssertEqual(vc.listScroll, 3);

    [vc selectRecipeWithIdentifier:@"AL-25-SC"];
    [vc.view scrollWheel:BMWSScrollInView(vc.view, NSMakePoint(50, 200), -10, NO)];
    XCTAssertEqual(vc.listScroll, 1);
    [vc.view scrollWheel:BMWSScrollInView(vc.view, NSMakePoint(300, 200), 10, NO)];
    XCTAssertEqual(vc.listScroll, 1);

    NSArray<BMRecipe *> *all = [vc allRecipes];
    NSRect row2 = [vc listRowRectForRow:2];
    BMWSClickViewAtPoint(vc.view, NSMakePoint(NSMidX(row2), NSMidY(row2)));
    XCTAssertEqualObjects(vc.selectedIdentifier, all[2].identifier);
    XCTAssertEqualObjects(vc.selectedIdentifier, @"AL-25-GAAS");

    [vc selectRecipeWithIdentifier:@"AL-25-SC"];
    NSRect row1 = [vc listRowRectForRow:1];
    BMWSClickViewAtPoint(vc.view, NSMakePoint(NSMidX(row1), NSMidY(row1)));
    XCTAssertEqualObjects(vc.selectedIdentifier, @"AL-25-NBTIN");

    [vc selectRecipeWithIdentifier:@"AL-25-SC"];
    BMWSClickViewAtPoint(vc.view, NSMakePoint(100, 80));
    XCTAssertEqualObjects(vc.selectedIdentifier, @"AL-25-SC");
    BMWSClickViewAtPoint(vc.view, NSMakePoint(300, 200));
    XCTAssertEqualObjects(vc.selectedIdentifier, @"AL-25-SC");
    XCTAssertTrue([toasts containsObject:@"Changes reverted"]);

    [vc selectRecipeWithIdentifier:@"AL-25-SC-COPY3"];
    XCTAssertEqual(vc.listScroll, 2);
    [vc selectRecipeWithIdentifier:@"AL-25-SC"];
    XCTAssertEqual(vc.listScroll, 0);

    XCTAssertNotNil(BMTestRenderView(vc.view));

    BMTestRestoreState(snap);
}

@end
