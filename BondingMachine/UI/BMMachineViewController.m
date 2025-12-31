#import "BMMachineViewController.h"
#import "BMTheme.h"
#import "BMUIKit.h"
#import "BMControls.h"
#import "BMStore.h"
#import "BMAccessibility.h"
#import <SceneKit/SceneKit.h>
#import <QuartzCore/QuartzCore.h>
#import <simd/simd.h>
#import <math.h>

static const CGFloat kMachW = 820.0;
static const CGFloat kMachH = 816.0;
static const CGFloat kCardX = 12.0;
static const CGFloat kCardY = 12.0;
static const CGFloat kCardW = 796.0;
static const CGFloat kCardH = 520.0;
static const CGFloat kFocusCardH = 792.0;
static const CGFloat BMZoomButtonDelta = 22.0;
static const CGFloat BMPartPanelHeight = 112.0;
static const CGFloat BMPartControlRowH = 64.0;

static NSRect BMRect(NSRect r, CGFloat x, CGFloat y, CGFloat w, CGFloat h) { return NSMakeRect(r.origin.x + x, r.origin.y + y, w, h); }

/// Part explanation panel, anchored above the viewport control row.
static NSRect BMPartPanelRect(CGFloat cardH) {
    return NSMakeRect(20.0, cardH - BMPartControlRowH - 8.0 - BMPartPanelHeight, kCardW - 40.0, BMPartPanelHeight);
}
static NSRect BMPartCloseRect(NSRect panel) {
    return NSMakeRect(NSMaxX(panel) - 36.0, panel.origin.y + 8.0, 26.0, 26.0);
}

static NSArray<NSString *> *BMPartTitles(void) {
    static NSArray<NSString *> *titles = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        titles = @[@"BOND HEAD", @"WEDGE TOOL", @"X–Y STAGE", @"WIRE SPOOL", @"TRANSDUCER", @"STEREO MICROSCOPE"];
    });
    return titles;
}

static NSArray<NSString *> *BMPartExplanations(void) {
    static NSArray<NSString *> *explanations = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        explanations = @[
            @"The bond head carries the wedge tool through every bond cycle. A closed-loop Z actuator lowers the tool onto the pad, applies the recipe force and lifts away to pay out wire for the next stitch.",
            @"The wedge tip presses the wire against the pad while ultrasonic energy scrubs the interface. One wedge makes both the ball-less first bond and the stitch or second bond on the same wire loop.",
            @"The stage moves the die under the tool with a 4:1 fine-pitch drive. Vacuum holds the sample flat and the heater brings it to the recipe setpoint before bonding is allowed.",
            @"The spool feeds bonding wire through a tensioner and wire clamp. Remaining wire, diameter and material set loop height, tail length and how many bonds fit on a full spool.",
            @"The transducer turns the 62.5 kHz electrical drive into mechanical scrubbing at the wedge tip. The phase-locked loop verifies resonance lock before the interlock releases a bond.",
            @"The stereo microscope gives the operator a magnified view of the die and pads. Its ring light illuminates the work area for alignment, freeform contact placement and post-bond inspection."
        ];
    });
    return explanations;
}

static SCNVector3 BMV3(CGFloat x, CGFloat y, CGFloat z) { return SCNVector3Make(x, y, z); }
static SCNVector3 BMVMix(SCNVector3 a, SCNVector3 b, CGFloat t) {
    return BMV3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t);
}
static SCNVector3 BMBezier(SCNVector3 p0, SCNVector3 p1, SCNVector3 p2, SCNVector3 p3, CGFloat t) {
    CGFloat u = 1.0 - t;
    CGFloat b0 = u * u * u, b1 = 3 * u * u * t, b2 = 3 * u * t * t, b3 = t * t * t;
    return BMV3(p0.x * b0 + p1.x * b1 + p2.x * b2 + p3.x * b3,
                p0.y * b0 + p1.y * b1 + p2.y * b2 + p3.y * b3,
                p0.z * b0 + p1.z * b1 + p2.z * b2 + p3.z * b3);
}

#pragma mark - Hotspot model

@interface BMHotspotItem : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *value;
@property (nonatomic, assign) SCNVector3 anchor;
@property (nonatomic, assign) NSRect labelRect;
@property (nonatomic, assign) BOOL rightSide;
@property (nonatomic, strong) NSColor *accent;
@end
@implementation BMHotspotItem
@end

#pragma mark - Views

@interface BMMachineSceneView : SCNView
@property (nonatomic, copy, nullable) void (^onOrbit)(CGFloat dx, CGFloat dy);
@property (nonatomic, copy, nullable) void (^onZoom)(CGFloat delta);
@property (nonatomic, copy, nullable) void (^onReset)(void);
@property (nonatomic, copy, nullable) void (^onClick)(NSPoint point);
@end
@implementation BMMachineSceneView {
    NSPoint _lastPoint;
    NSPoint _downPoint;
    BOOL _dragging;
    BOOL _moved;
    NSInteger _downClickCount;
}
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)isAccessibilityElement { return YES; }
- (NSString *)accessibilityRole { return NSAccessibilityImageRole; }
- (NSString *)accessibilityLabel { return @"3D machine model"; }
- (id)accessibilityValue { return @"Interactive SceneKit model"; }
- (void)mouseDown:(NSEvent *)event {
    if (event.clickCount >= 2) {
        if (self.onReset) self.onReset();
        _dragging = NO;
        _downClickCount = 2;
        return;
    }
    _dragging = YES;
    _moved = NO;
    _downClickCount = event.clickCount;
    _lastPoint = [self convertPoint:event.locationInWindow fromView:nil];
    _downPoint = _lastPoint;
    [self.window makeFirstResponder:self];
}
- (void)mouseDragged:(NSEvent *)event {
    if (!_dragging) return;
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    CGFloat dx = p.x - _lastPoint.x;
    CGFloat dy = p.y - _lastPoint.y;
    _lastPoint = p;
    if (hypot(p.x - _downPoint.x, p.y - _downPoint.y) > 4.0) _moved = YES;
    if (self.onOrbit) self.onOrbit(dx, dy);
}
- (void)mouseUp:(NSEvent *)event {
    BOOL wasClick = _dragging && !_moved && _downClickCount == 1;
    _dragging = NO;
    if (wasClick && self.onClick) {
        self.onClick([self convertPoint:event.locationInWindow fromView:nil]);
    }
}
- (void)scrollWheel:(NSEvent *)event {
    CGFloat dy = event.scrollingDeltaY;
    if (event.hasPreciseScrollingDeltas) dy *= 0.35;
    if (self.onZoom) self.onZoom(dy);
}
@end

@class BMMachineViewController;
@interface BMHotspotOverlayView : BMFlippedView
@property (nonatomic, weak, nullable) BMMachineViewController *controller;
@end

@interface BMMachineCardView : BMFlippedView
@end
@implementation BMMachineCardView
- (BOOL)isAccessibilityElement { return NO; }
- (NSArray *)accessibilityChildren { return BMAccessibilityRealChildren(self); }
- (id)accessibilityHitTest:(NSPoint)point {
    // The hotspot overlay ignores mouse hit-testing, so resolve its virtual
    // callouts and part panel here before falling back to the SceneKit view.
    for (NSView *sub in self.subviews) {
        if (![sub isKindOfClass:[BMHotspotOverlayView class]]) continue;
        id hit = BMAccessibilityVirtualHitTest(sub, point);
        if (hit) return hit;
    }
    return [super accessibilityHitTest:point];
}
@end

@interface BMMachineRootView : BMFlippedView
@property (nonatomic, weak, nullable) BMMachineViewController *controller;
@end

@interface BMMachineViewController ()
@property (nonatomic, strong) SCNScene *scene;
@property (nonatomic, strong) SCNNode *cameraNode;
@property (nonatomic, strong) SCNCamera *camera;
@property (nonatomic, strong) NSMutableDictionary<NSString *, SCNMaterial *> *materials;
@property (nonatomic, strong) BMMachineSceneView *sceneView;
@property (nonatomic, strong) NSImageView *snapshotView;
@property (nonatomic, strong) BMHotspotOverlayView *overlay;
@property (nonatomic, strong) BMMachineCardView *cardView;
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
@property (nonatomic, assign) BOOL snapshotPrepared;
// Per-element focus: the camera flies to a hotspot anchor while its part
// panel is open and flies back to the saved view when the panel closes.
@property (nonatomic, assign) BOOL partFocusActive;
@property (nonatomic, assign) BOOL partFocusSaved;
@property (nonatomic, assign) CGFloat savedAz, savedEl, savedDist;
@property (nonatomic, assign) SCNVector3 savedTarget;
@property (nonatomic, assign) NSInteger savedPresetIndex;
@property (nonatomic, assign, readwrite, getter=isViewportFocused) BOOL viewportFocused;

- (void)drawWorkspace;
- (NSArray<BMHotspotItem *> *)hotspotItems;
- (BOOL)projectWorldPoint:(SCNVector3)point toPoint:(NSPoint *)outPoint;
- (void)buildViewportControls;
- (void)applyViewportLayout;
- (void)handleSceneClick:(NSPoint)point;
@end

@implementation BMMachineRootView
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    BMFillGradient(self.bounds, @[[BMTheme colorWithHex:@"0D1014"], [BMTheme colorWithHex:@"090B0E"]], -90);
    [self.controller drawWorkspace];
}
- (void)mouseDown:(NSEvent *)event {
    [self.window makeFirstResponder:self];
}

#pragma mark - Accessibility

- (BOOL)isAccessibilityElement { return NO; }

- (NSArray *)accessibilityChildren {
    NSMutableArray *children = [NSMutableArray arrayWithArray:BMAccessibilityRealChildren(self)];
    BMMachineViewController *c = self.controller;
    BMSimulationEngine *e = c.engine;
    BMSession *s = e.session;
    if (!e || !s || c.viewportFocused) { return BMAccessibilityCacheChildren(self, children); }

    // Subsystem health card (12, 544, 300, 260).
    BOOL vacuumOK = e.vacuumOn && e.vacuumInHg >= [BMMachineLimits minVacuumInHg];
    BOOL stable = fabs(e.stageTempActual - e.stageTempSet) <= 2.0;
    BOOL toolOK = e.toolLifePct > 0.3;
    BOOL vision = e.lampOn;
    NSArray<NSString *> *healthNames = @[@"Vacuum system", @"Stage heater", @"Ultrasonic · PLL", @"Wire feed · spool", @"Bond tool", @"Vision · illuminator"];
    NSArray<NSString *> *healthKeys = @[@"vacuum", @"heater", @"pll", @"spool", @"tool", @"vision"];
    NSArray<NSString *> *healthValues = @[
        [NSString stringWithFormat:@"%.1f inHg · pump %@ · %@", e.vacuumInHg, e.vacuumOn ? @"on" : @"off", vacuumOK ? @"GOOD" : @"LOW"],
        [NSString stringWithFormat:@"%.0f °C actual · %.0f °C set · %@", e.stageTempActual, e.stageTempSet, stable ? @"STABLE" : @"HEATING"],
        [NSString stringWithFormat:@"%@ · %@", e.powerOn ? (e.pllLocked ? @"62.5 kHz · PLL locked" : @"62.5 kHz · PLL unlocked") : @"62.5 kHz · power off", e.pllLocked ? @"LOCKED" : @"OPEN"],
        [NSString stringWithFormat:@"%.0f %% remaining · %@ %.0f µm", e.spoolRemainingPct, s.recipe.wireMaterial, s.recipe.wireDiameterUM],
        [NSString stringWithFormat:@"%.0f %% life · tool T-0418 · %@", e.toolLifePct * 100.0, toolOK ? @"OK" : @"WORN"],
        vision ? [NSString stringWithFormat:@"Ring light on · %.0f %% · READY", e.lampIntensity * 100.0] : @"Ring light off · DARK"
    ];
    for (NSInteger i = 0; i < 6; i++) {
        NSRect row = NSMakeRect(12 + 12, 544 + 34 + i * 35.0, 300 - 24, 30);
        [children addObject:BMMakeAXStaticTextLabeled(healthNames[(NSUInteger)i], healthValues[(NSUInteger)i],
                                                      [NSString stringWithFormat:@"machine.health.%@", healthKeys[(NSUInteger)i]],
                                                      BMScreenRectFromViewRect(self, row))];
    }

    // Cycle counters card (320, 544, 248, 260).
    NSInteger total = (NSInteger)s.bonds.count;
    NSInteger good = s.goodBondCount;
    NSInteger marginal = total - good;
    [children addObject:BMMakeAXStaticTextLabeled(@"Session bonds", [NSString stringWithFormat:@"%ld · %ld A · %ld B", (long)total, (long)good, (long)marginal], @"machine.counters.bonds", BMScreenRectFromViewRect(self, NSMakeRect(320 + 12, 544 + 30, 108, 54)))];
    [children addObject:BMMakeAXStaticTextLabeled(@"Nets closed", [NSString stringWithFormat:@"%ld/%ld · %.1f %% yield", (long)s.closedNetCount, (long)s.sample.nets.count, s.yieldPercent], @"machine.counters.nets", BMScreenRectFromViewRect(self, NSMakeRect(320 + 128, 544 + 30, 108, 54)))];
    [children addObject:BMMakeAXStaticTextLabeled(@"Spool remaining", [NSString stringWithFormat:@"%.0f %%", e.spoolRemainingPct], @"machine.counters.spool", BMScreenRectFromViewRect(self, NSMakeRect(320 + 12, 544 + 94, 224, 22)))];
    [children addObject:BMMakeAXStaticTextLabeled(@"Tool life", [NSString stringWithFormat:@"%.0f %%", e.toolLifePct * 100.0], @"machine.counters.tool", BMScreenRectFromViewRect(self, NSMakeRect(320 + 12, 544 + 120, 224, 22)))];
    [children addObject:BMMakeAXStaticTextLabeled(@"Maintenance", @"Next service 100,000 bonds / 12 mo · Last service 14 Aug 2026 · Machine hours 1,284 h · Preventive maintenance on schedule", @"machine.counters.maintenance", BMScreenRectFromViewRect(self, NSMakeRect(320 + 12, 544 + 155, 224, 90)))];

    // Nameplate card (576, 544, 232, 260).
    [children addObject:BMMakeAXStaticTextLabeled(@"Nameplate", @"BONDING MACHINE · BM-01 · ULTRASONIC WEDGE BONDER · 62.5 kHz · 0–2 W · 15–150 g · 22–250 °C · VACUUM ≥ 20 inHg · WIRE 12.7–50.8 µm · SERIAL BM01-0042 · MFG 2026 · REV C · SIMULATION UNIT", @"machine.plate", BMScreenRectFromViewRect(self, NSMakeRect(576 + 12, 544 + 12, 232 - 24, 260 - 24)))];
    return BMAccessibilityCacheChildren(self, children);
}

- (id)accessibilityHitTest:(NSPoint)point {
    id hit = BMAccessibilityVirtualHitTest(self, point);
    if (hit) return hit;
    // Callouts and the part panel are virtual children of the card overlay,
    // which passes mouse events through to the SceneKit view. Resolve them
    // explicitly so accessibility hit-testing (and XCUITest) can find them.
    BMMachineViewController *c = self.controller;
    if (c.cardView) {
        for (NSView *sub in c.cardView.subviews) {
            if (![sub isKindOfClass:[BMHotspotOverlayView class]]) continue;
            id overlayHit = BMAccessibilityVirtualHitTest(sub, point);
            if (overlayHit) return overlayHit;
        }
    }
    return [super accessibilityHitTest:point];
}
@end

@implementation BMHotspotOverlayView
- (NSView *)hitTest:(NSPoint)point {
    // Only the callout labels and the open part panel claim mouse events;
    // everything else falls through to the SceneKit view for orbit and zoom.
    BMMachineViewController *c = self.controller;
    if (!c) return nil;
    NSPoint p = [self convertPoint:point fromView:self.superview];
    if (c.selectedPartIndex >= 0 && NSPointInRect(p, BMPartPanelRect(NSHeight(self.bounds)))) return self;
    for (BMHotspotItem *item in [c hotspotItems]) {
        if (NSPointInRect(p, item.labelRect)) return self;
    }
    return nil;
}
- (void)mouseDown:(NSEvent *)event {
    // Resolve the click on mouse-up so a press that starts on a label selects
    // the part only when the pointer has not been dragged away.
}
- (void)mouseUp:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    [self.controller handleSceneClick:p];
}
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    BMMachineViewController *c = self.controller;
    if (!c) return;
    NSRect b = self.bounds;
    CGFloat W = NSWidth(b), H = NSHeight(b);

    // Legibility gradients top and bottom.
    NSGradient *top = [[NSGradient alloc] initWithColors:@[[[BMTheme colorWithHex:@"05070A"] colorWithAlphaComponent:0.82],
                                                            [[BMTheme colorWithHex:@"05070A"] colorWithAlphaComponent:0.0]]];
    [top drawInRect:NSMakeRect(0, 0, W, 86) angle:-90];
    NSGradient *bottom = [[NSGradient alloc] initWithColors:@[[[BMTheme colorWithHex:@"05070A"] colorWithAlphaComponent:0.0],
                                                               [[BMTheme colorWithHex:@"05070A"] colorWithAlphaComponent:0.62]]];
    [bottom drawInRect:NSMakeRect(0, H - 46, W, 46) angle:-90];

    // Card heading.
    BMDrawText(@"BM-01", NSMakeRect(22, 12, 120, 24), [BMTheme displayFont:18 weight:NSFontWeightBold], [BMTheme text], NSTextAlignmentLeft);
    BMDrawTrackingText(@"ULTRASONIC WEDGE BONDER · LIVE 3D MODEL", NSMakeRect(88, 18, 320, 14), [BMTheme labelFont:7.2],
                       [[BMTheme textDim] colorWithAlphaComponent:0.95], 1.0, NSTextAlignmentLeft);

    // Hotspots.
    NSArray<BMHotspotItem *> *items = [c hotspotItems];
    for (BMHotspotItem *item in items) {
        NSPoint anchor;
        if (![c projectWorldPoint:item.anchor toPoint:&anchor]) continue;
        if (anchor.x < -10 || anchor.x > W + 10 || anchor.y < -10 || anchor.y > H + 10) continue;
        NSRect lr = item.labelRect;
        NSColor *accent = item.accent ?: [BMTheme amber];
        CGFloat startX = item.rightSide ? NSMinX(lr) : NSMaxX(lr);
        CGFloat startY = NSMidY(lr);
        CGFloat elbowX = item.rightSide ? startX - 14.0 : startX + 14.0;
        NSBezierPath *leader = [NSBezierPath bezierPath];
        [leader moveToPoint:NSMakePoint(startX, startY)];
        [leader lineToPoint:NSMakePoint(elbowX, startY)];
        [leader lineToPoint:NSMakePoint(anchor.x, anchor.y)];
        [[[NSColor blackColor] colorWithAlphaComponent:0.45] setStroke];
        leader.lineWidth = 2.4;
        [leader stroke];
        [[accent colorWithAlphaComponent:0.72] setStroke];
        leader.lineWidth = 1.0;
        [leader stroke];

        // Anchor ring and dot.
        [[accent colorWithAlphaComponent:0.22] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(anchor.x - 8, anchor.y - 8, 16, 16)] fill];
        [[accent colorWithAlphaComponent:0.95] setStroke];
        NSBezierPath *ring = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(anchor.x - 4.5, anchor.y - 4.5, 9, 9)];
        ring.lineWidth = 1.2;
        [ring stroke];
        [accent setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(anchor.x - 2.2, anchor.y - 2.2, 4.4, 4.4)] fill];

        // Label card.
        NSRect shadow = NSOffsetRect(lr, 0, 2);
        BMFillRoundedRect(shadow, 9, [[NSColor blackColor] colorWithAlphaComponent:0.35], nil, 0);
        BMFillRoundedRect(lr, 9, [[BMTheme colorWithHex:@"080B10"] colorWithAlphaComponent:0.80],
                          [[NSColor whiteColor] colorWithAlphaComponent:0.14], 0.8);
        BMFillRoundedRect(NSMakeRect(lr.origin.x + 6, lr.origin.y + 8, 2.5, lr.size.height - 16), 1.25, accent, nil, 0);
        [accent setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(lr.origin.x + 16, lr.origin.y + 10, 5, 5)] fill];
        BMDrawTrackingText(item.title, NSMakeRect(lr.origin.x + 26, lr.origin.y + 7, lr.size.width - 36, 12),
                           [BMTheme labelFont:7.2], accent, 0.95, NSTextAlignmentLeft);
        BMDrawText(item.value, NSMakeRect(lr.origin.x + 16, lr.origin.y + 21, lr.size.width - 26, 16),
                   [BMTheme monoFont:9.4 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
    }

    // Part explanation panel.
    NSInteger partIdx = c.selectedPartIndex;
    if (partIdx >= 0 && partIdx < [c partCount]) {
        NSRect panel = BMPartPanelRect(H);
        NSRect close = BMPartCloseRect(panel);
        NSColor *accent = [BMTheme cyan];
        BMFillRoundedRect(NSOffsetRect(panel, 0, 3), 12, [[NSColor blackColor] colorWithAlphaComponent:0.45], nil, 0);
        BMDrawGlassCard(panel, 12);
        BMFillRoundedRect(NSMakeRect(panel.origin.x + 8, panel.origin.y + 10, 3, panel.size.height - 20), 1.5, accent, nil, 0);
        BMDrawTrackingText([c titleForPart:partIdx], NSMakeRect(panel.origin.x + 22, panel.origin.y + 12, 360, 14),
                           [BMTheme displayFont:11 weight:NSFontWeightBold], accent, 1.0, NSTextAlignmentLeft);
        NSString *counter = [NSString stringWithFormat:@"MACHINE PART %ld OF %ld", (long)(partIdx + 1), (long)[c partCount]];
        BMDrawTrackingText(counter, NSMakeRect(panel.origin.x + 22, panel.origin.y + 30, 260, 10),
                           [BMTheme labelFont:6.4], [BMTheme textDim], 0.9, NSTextAlignmentLeft);
        NSRect pill = NSMakeRect(NSMaxX(panel) - 272, panel.origin.y + 10, 222, 22);
        BMFillRoundedRect(pill, 11, [[BMTheme colorWithHex:@"0B1118"] colorWithAlphaComponent:0.92], [accent colorWithAlphaComponent:0.38], 0.8);
        BMDrawText([c liveValueForPart:partIdx], NSMakeRect(pill.origin.x + 10, pill.origin.y + 4, pill.size.width - 20, 14),
                   [BMTheme monoFont:8.4 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentRight);
        BMDrawWrappedText([c explanationForPart:partIdx], NSMakeRect(panel.origin.x + 22, panel.origin.y + 46, panel.size.width - 44, 50),
                          [BMTheme textFont:10 weight:NSFontWeightRegular], [[BMTheme text] colorWithAlphaComponent:0.92], NSTextAlignmentLeft, 2.0);
        BMFillRoundedRect(close, 7, [[NSColor whiteColor] colorWithAlphaComponent:0.06], [[NSColor whiteColor] colorWithAlphaComponent:0.18], 0.8);
        NSPoint xc = NSMakePoint(NSMidX(close), NSMidY(close));
        NSBezierPath *x = [NSBezierPath bezierPath];
        [x moveToPoint:NSMakePoint(xc.x - 4, xc.y - 4)]; [x lineToPoint:NSMakePoint(xc.x + 4, xc.y + 4)];
        [x moveToPoint:NSMakePoint(xc.x + 4, xc.y - 4)]; [x lineToPoint:NSMakePoint(xc.x - 4, xc.y + 4)];
        [[[NSColor whiteColor] colorWithAlphaComponent:0.74] setStroke];
        x.lineWidth = 1.4;
        [x stroke];
        BMDrawTrackingText(@"CLICK × OR EMPTY SPACE TO CLOSE", NSMakeRect(NSMaxX(panel) - 248, NSMaxY(panel) - 18, 204, 10),
                           [BMTheme labelFont:5.9], [[BMTheme textDim] colorWithAlphaComponent:0.75], 0.8, NSTextAlignmentRight);
    }

    BMDrawTrackingText(@"DRAG TO ORBIT  ·  SCROLL OR ± TO ZOOM  ·  CLICK A CALLOUT FOR PART DETAILS  ·  DOUBLE-CLICK TO RESET", NSMakeRect(0, H - 25, W, 12),
                       [BMTheme labelFont:6.8], [[NSColor whiteColor] colorWithAlphaComponent:0.58], 1.1, NSTextAlignmentCenter);
    BMDrawText(@"SCENEKIT · PBR STUDIO", NSMakeRect(W - 178, 14, 158, 12), [BMTheme monoFont:7 weight:NSFontWeightMedium],
               [[NSColor whiteColor] colorWithAlphaComponent:0.42], NSTextAlignmentRight);
}

#pragma mark - Accessibility

- (BOOL)isAccessibilityElement { return NO; }

- (NSArray *)accessibilityChildren {
    BMMachineViewController *c = self.controller;
    if (!c) return @[];
    NSMutableArray *children = [NSMutableArray array];
    NSRect b = self.bounds;
    CGFloat W = NSWidth(b);
    [children addObject:BMMakeAXStaticTextLabeled(@"Machine", @"BM-01 · ULTRASONIC WEDGE BONDER · LIVE 3D MODEL", @"machine.title", BMScreenRectFromViewRect(self, NSMakeRect(22, 12, 380, 24)))];
    NSArray<BMHotspotItem *> *items = [c hotspotItems];
    for (NSInteger i = 0; i < (NSInteger)items.count; i++) {
        BMHotspotItem *item = items[(NSUInteger)i];
        NSPoint anchor;
        if (![c projectWorldPoint:item.anchor toPoint:&anchor]) continue;
        if (anchor.x < -10 || anchor.x > W + 10 || anchor.y < -10 || anchor.y > NSHeight(b) + 10) continue;
        __weak BMMachineViewController *wc = c;
        NSInteger partIndex = i;
        BMAccessibilityElement *el = BMMakeAXButton(item.title, item.identifier, BMScreenRectFromViewRect(self, item.labelRect), ^BOOL{
            [wc selectPart:partIndex];
            return YES;
        });
        el.bmValue = item.value;
        el.bmHelp = [NSString stringWithFormat:@"Show the explanation for %@", item.title];
        [children addObject:el];
    }
    static NSArray<NSString *> *presetNames = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ presetNames = @[@"HERO", @"OPERATOR", @"STAGE", @"TOP"]; });
    NSInteger pi = c.presetIndex;
    NSString *camera = [NSString stringWithFormat:@"%@ · az %.0f° · el %.0f° · dist %.1f",
                        (pi >= 0 && pi < (NSInteger)presetNames.count) ? presetNames[(NSUInteger)pi] : @"CUSTOM",
                        c.curAz, c.curEl, c.curDist];
    [children addObject:BMMakeAXStaticTextLabeled(@"Camera", camera, @"machine.cameraState", BMScreenRectFromViewRect(self, NSMakeRect(0, NSHeight(b) - 25, W, 12)))];

    NSInteger partIdx = c.selectedPartIndex;
    if (partIdx >= 0 && partIdx < [c partCount]) {
        NSRect panel = BMPartPanelRect(NSHeight(b));
        [children addObject:BMMakeAXStaticTextLabeled(@"Selected part", [c titleForPart:partIdx], @"machine.part.title",
                                                      BMScreenRectFromViewRect(self, NSMakeRect(panel.origin.x + 22, panel.origin.y + 10, 360, 30)))];
        [children addObject:BMMakeAXStaticTextLabeled(@"Part explanation", [c explanationForPart:partIdx], @"machine.part.detail",
                                                      BMScreenRectFromViewRect(self, NSMakeRect(panel.origin.x + 22, panel.origin.y + 46, panel.size.width - 44, 50)))];
        [children addObject:BMMakeAXStaticTextLabeled(@"Live reading", [c liveValueForPart:partIdx], @"machine.part.live",
                                                      BMScreenRectFromViewRect(self, NSMakeRect(NSMaxX(panel) - 272, panel.origin.y + 10, 222, 22)))];
        __weak BMMachineViewController *wc = c;
        [children addObject:BMMakeAXButton(@"Close part details", @"machine.part.close", BMScreenRectFromViewRect(self, BMPartCloseRect(panel)), ^BOOL{
            [wc clearSelectedPart];
            return YES;
        })];
    }
    return BMAccessibilityCacheChildren(self, children);
}

- (id)accessibilityHitTest:(NSPoint)point {
    id hit = BMAccessibilityVirtualHitTest(self, point);
    if (hit) return hit;
    return [super accessibilityHitTest:point];
}
@end

@implementation BMMachineViewController

- (instancetype)init {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _active = YES;
        _presetIndex = 0;
        _selectedPartIndex = -1;
        _viewportFocused = NO;
        _curAz = 31.0; _curEl = 22.0; _curDist = 17.2; _curTarget = BMV3(-0.35, 2.85, 0);
        _goalAz = _curAz; _goalEl = _curEl; _goalDist = _curDist; _goalTarget = _curTarget;
    }
    return self;
}

- (void)loadView {
    BMMachineRootView *root = [[BMMachineRootView alloc] initWithFrame:NSMakeRect(0, 0, kMachW, kMachH)];
    root.controller = self;
    root.autoresizingMask = NSViewNotSizable;
    // Host the SceneKit view in an explicitly layer-backed tree from the
    // start. Implicit layer-backing on the first animated tab switch used to
    // rebuild the layer hierarchy underneath the live SCNView.
    root.wantsLayer = YES;
    self.view = root;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [self buildMaterials];
    [self buildScene];
    [self buildCard];
    [self buildPresetButtons];
    [self buildViewportControls];
    [self applyCameraImmediate];
    self.prepared = YES;
    [self refresh];
}

#pragma mark - Material helpers

- (SCNMaterial *)matNamed:(NSString *)name { return self.materials[name] ?: self.materials[@"graphite"]; }

- (void)buildMaterials {
    self.materials = [NSMutableDictionary dictionary];
    void (^add)(NSString *, NSColor *, CGFloat, CGFloat) = ^(NSString *name, NSColor *color, CGFloat rough, CGFloat metal) {
        SCNMaterial *m = [SCNMaterial material];
        m.lightingModelName = SCNLightingModelPhysicallyBased;
        m.diffuse.contents = color;
        m.roughness.contents = @(rough);
        m.metalness.contents = @(metal);
        self.materials[name] = m;
    };
    add(@"graphite", [BMTheme colorWithHex:@"20242B"], 0.42, 0.55);
    add(@"graphiteDeep", [BMTheme colorWithHex:@"111419"], 0.46, 0.5);
    add(@"anodized", [BMTheme colorWithHex:@"14171C"], 0.34, 0.72);
    add(@"panel", [BMTheme colorWithHex:@"181C22"], 0.38, 0.6);
    add(@"alu", [BMTheme colorWithHex:@"A9B2BC"], 0.34, 0.92);
    add(@"aluDark", [BMTheme colorWithHex:@"4A535E"], 0.4, 0.8);
    add(@"chrome", [BMTheme colorWithHex:@"D7DDE3"], 0.18, 1.0);
    add(@"gold", [BMTheme colorWithHex:@"E3B458"], 0.24, 1.0);
    add(@"copper", [BMTheme colorWithHex:@"C68452"], 0.3, 0.95);
    add(@"ceramic", [BMTheme colorWithHex:@"E8E3D8"], 0.32, 0.02);
    add(@"pcb", [BMTheme colorWithHex:@"0D4A36"], 0.42, 0.12);
    add(@"silicon", [BMTheme colorWithHex:@"1D2A58"], 0.18, 0.55);
    add(@"rubber", [BMTheme colorWithHex:@"0B0C0F"], 0.82, 0.02);
    add(@"red", [BMTheme colorWithHex:@"D43A30"], 0.34, 0.08);
    add(@"yellow", [BMTheme colorWithHex:@"E3B23A"], 0.4, 0.1);
    add(@"white", [BMTheme colorWithHex:@"F0F2F5"], 0.45, 0.05);
    add(@"wire", [BMTheme colorWithHex:@"E4E9EE"], 0.2, 1.0);
    add(@"floor", [BMTheme colorWithHex:@"0B0E14"], 0.52, 0.35);

    void (^emissive)(NSString *, NSColor *, CGFloat) = ^(NSString *name, NSColor *color, CGFloat intensity) {
        SCNMaterial *m = [SCNMaterial material];
        m.lightingModelName = SCNLightingModelPhysicallyBased;
        m.diffuse.contents = [color blendedColorWithFraction:0.55 ofColor:[NSColor blackColor]];
        m.emission.contents = color;
        m.emission.intensity = intensity;
        m.roughness.contents = @(0.35);
        m.metalness.contents = @0;
        self.materials[name] = m;
    };
    emissive(@"amberGlow", [BMTheme amber], 1.35);
    emissive(@"cyanGlow", [BMTheme cyan], 1.45);
    emissive(@"greenGlow", [BMTheme green], 1.25);
    emissive(@"redGlow", [BMTheme red], 1.3);
    emissive(@"warmGlow", [BMTheme colorWithHex:@"FFE9C4"], 1.9);
    emissive(@"ringGlow", [BMTheme colorWithHex:@"DDF4FF"], 1.85);
    emissive(@"glassLens", [BMTheme colorWithHex:@"5FC8F2"], 0.55);
    emissive(@"violetGlow", [BMTheme violet], 0.42);
    self.ringGlowMaterial = self.materials[@"ringGlow"];
    self.panelStatusMaterial = self.materials[@"cyanGlow"];
}

#pragma mark - Geometry helpers

- (SCNNode *)box:(SCNVector3)size at:(SCNVector3)pos chamfer:(CGFloat)chamfer mat:(NSString *)matName parent:(SCNNode *)parent {
    SCNBox *box = [SCNBox boxWithWidth:size.x height:size.y length:size.z chamferRadius:chamfer];
    box.chamferSegmentCount = 3;
    box.widthSegmentCount = 4; box.heightSegmentCount = 4; box.lengthSegmentCount = 4;
    box.firstMaterial = [self matNamed:matName];
    SCNNode *n = [SCNNode nodeWithGeometry:box];
    n.position = pos;
    [parent addChildNode:n];
    return n;
}

- (SCNNode *)cylinderRadius:(CGFloat)radius height:(CGFloat)height at:(SCNVector3)pos euler:(SCNVector3)euler mat:(NSString *)matName parent:(SCNNode *)parent {
    SCNCylinder *cyl = [SCNCylinder cylinderWithRadius:radius height:height];
    cyl.radialSegmentCount = 40;
    cyl.firstMaterial = [self matNamed:matName];
    SCNNode *n = [SCNNode nodeWithGeometry:cyl];
    n.position = pos;
    n.eulerAngles = euler;
    [parent addChildNode:n];
    return n;
}

- (SCNNode *)torusRing:(CGFloat)ring tube:(CGFloat)tube at:(SCNVector3)pos euler:(SCNVector3)euler mat:(NSString *)matName parent:(SCNNode *)parent {
    SCNTorus *t = [SCNTorus torusWithRingRadius:ring pipeRadius:tube];
    t.ringSegmentCount = 56; t.pipeSegmentCount = 18;
    t.firstMaterial = [self matNamed:matName];
    SCNNode *n = [SCNNode nodeWithGeometry:t];
    n.position = pos;
    n.eulerAngles = euler;
    [parent addChildNode:n];
    return n;
}

- (SCNNode *)sphereRadius:(CGFloat)radius at:(SCNVector3)pos mat:(NSString *)matName parent:(SCNNode *)parent {
    SCNSphere *s = [SCNSphere sphereWithRadius:radius];
    s.segmentCount = 36;
    s.firstMaterial = [self matNamed:matName];
    SCNNode *n = [SCNNode nodeWithGeometry:s];
    n.position = pos;
    [parent addChildNode:n];
    return n;
}

- (SCNNode *)rodFrom:(SCNVector3)a to:(SCNVector3)b radius:(CGFloat)radius mat:(NSString *)matName parent:(SCNNode *)parent {
    SCNVector3 d = BMV3(b.x - a.x, b.y - a.y, b.z - a.z);
    CGFloat len = sqrt(d.x * d.x + d.y * d.y + d.z * d.z);
    if (len < 0.0005) return nil;
    SCNCylinder *cyl = [SCNCylinder cylinderWithRadius:radius height:len];
    cyl.radialSegmentCount = 16;
    cyl.firstMaterial = [self matNamed:matName];
    SCNNode *n = [SCNNode nodeWithGeometry:cyl];
    n.position = BMVMix(a, b, 0.5);
    simd_float3 dir = simd_normalize(simd_make_float3((float)d.x, (float)d.y, (float)d.z));
    n.simdOrientation = simd_quaternion(simd_make_float3(0, 1, 0), dir);
    [parent addChildNode:n];
    return n;
}

- (SCNNode *)coneFromTip:(SCNVector3)tip toBase:(SCNVector3)base tipRadius:(CGFloat)tipR baseRadius:(CGFloat)baseR mat:(NSString *)matName parent:(SCNNode *)parent {
    SCNVector3 d = BMV3(tip.x - base.x, tip.y - base.y, tip.z - base.z);
    CGFloat len = sqrt(d.x * d.x + d.y * d.y + d.z * d.z);
    if (len < 0.0005) return nil;
    SCNCone *cone = [SCNCone coneWithTopRadius:tipR bottomRadius:baseR height:len];
    cone.radialSegmentCount = 36;
    cone.firstMaterial = [self matNamed:matName];
    SCNNode *n = [SCNNode nodeWithGeometry:cone];
    n.position = BMVMix(tip, base, 0.5);
    simd_float3 dir = simd_normalize(simd_make_float3((float)d.x, (float)d.y, (float)d.z));
    n.simdOrientation = simd_quaternion(simd_make_float3(0, 1, 0), dir);
    [parent addChildNode:n];
    return n;
}

- (void)bezierTubeIn:(SCNNode *)parent p0:(SCNVector3)p0 p1:(SCNVector3)p1 p2:(SCNVector3)p2 p3:(SCNVector3)p3 radius:(CGFloat)radius segments:(NSInteger)segments mat:(NSString *)matName ribbed:(BOOL)ribbed {
    SCNVector3 prev = p0;
    for (NSInteger i = 1; i <= segments; i++) {
        SCNVector3 cur = BMBezier(p0, p1, p2, p3, (CGFloat)i / (CGFloat)segments);
        CGFloat r = ribbed ? radius * ((i % 2 == 0) ? 1.0 : 1.14) : radius;
        [self rodFrom:prev to:cur radius:r mat:matName parent:parent];
        prev = cur;
    }
}

- (SCNNode *)text:(NSString *)string font:(NSString *)fontName size:(CGFloat)size at:(SCNVector3)pos mat:(NSString *)matName parent:(SCNNode *)parent {
    SCNText *t = [SCNText textWithString:string extrusionDepth:0.012];
    t.font = [NSFont fontWithName:fontName size:size] ?: [NSFont boldSystemFontOfSize:size];
    t.flatness = 0.04;
    t.firstMaterial = [self matNamed:matName];
    SCNNode *n = [SCNNode nodeWithGeometry:t];
    n.position = pos;
    n.castsShadow = NO;
    [parent addChildNode:n];
    return n;
}

#pragma mark - Card, presets and camera

- (void)buildCard {
    BMMachineCardView *card = [[BMMachineCardView alloc] initWithFrame:NSMakeRect(kCardX, kCardY, kCardW, kCardH)];
    card.wantsLayer = YES;
    card.layer.cornerRadius = 14.0;
    card.layer.masksToBounds = YES;
    card.layer.borderWidth = 1.0;
    card.layer.borderColor = [[NSColor whiteColor] colorWithAlphaComponent:0.09].CGColor;
    card.layer.backgroundColor = [BMTheme colorWithHex:@"0A0E14"].CGColor;
    [self.view addSubview:card];
    self.cardView = card;

    BMMachineSceneView *sv = [[BMMachineSceneView alloc] initWithFrame:card.bounds];
    sv.scene = self.scene;
    sv.pointOfView = self.cameraNode;
    sv.autoenablesDefaultLighting = NO;
    sv.allowsCameraControl = NO;
    sv.antialiasingMode = SCNAntialiasingModeMultisampling4X;
    sv.backgroundColor = [BMTheme colorWithHex:@"080B10"];
    sv.rendersContinuously = NO;
    sv.preferredFramesPerSecond = 60;
    sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    __weak BMMachineViewController *ws = self;
    sv.onOrbit = ^(CGFloat dx, CGFloat dy) { [ws orbitByX:dx y:dy]; };
    sv.onZoom = ^(CGFloat delta) { [ws zoomBy:delta]; };
    sv.onReset = ^{ [ws selectPreset:0]; };
    sv.onClick = ^(NSPoint point) { [ws handleSceneClick:point]; };
    [sv setAccessibilityIdentifier:@"machine.scene"];
    [card addSubview:sv];
    self.sceneView = sv;

    NSImageView *snap = [[NSImageView alloc] initWithFrame:card.bounds];
    snap.imageScaling = NSImageScaleAxesIndependently;
    snap.hidden = YES;
    snap.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [card addSubview:snap];
    self.snapshotView = snap;

    BMHotspotOverlayView *overlay = [[BMHotspotOverlayView alloc] initWithFrame:card.bounds];
    overlay.controller = self;
    overlay.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [card addSubview:overlay];
    self.overlay = overlay;
}

- (void)buildPresetButtons {
    NSArray<NSString *> *titles = @[@"HERO", @"OPERATOR", @"STAGE", @"TOP"];
    NSMutableArray<BMPushButton *> *buttons = [NSMutableArray array];
    __weak BMMachineViewController *ws = self;
    for (NSInteger i = 0; i < 4; i++) {
        BMPushButton *b = [[BMPushButton alloc] initWithTitle:titles[(NSUInteger)i] style:i == 0 ? BMPushButtonStylePrimary : BMPushButtonStyleDark];
        b.frame = NSMakeRect(kCardX + 504 + i * 70.0, kCardY + 14, 66, 28);
        b.toolTip = @[@"Hero three-quarter view", @"Operator view from the front-left", @"Close-up of the bond stage", @"Top-down layout view"][(NSUInteger)i];
        b.accessibilityIdentifier = [NSString stringWithFormat:@"machine.preset.%@", @[@"hero", @"operator", @"stage", @"top"][(NSUInteger)i]];
        b.onPress = ^{ [ws selectPreset:i]; };
        [self.view addSubview:b];
        [buttons addObject:b];
    }
    self.presetButtons = buttons;
}

- (void)updatePresetButtons {
    for (NSInteger i = 0; i < (NSInteger)self.presetButtons.count; i++) {
        self.presetButtons[(NSUInteger)i].style = (i == self.presetIndex) ? BMPushButtonStylePrimary : BMPushButtonStyleDark;
    }
}

- (void)buildViewportControls {
    __weak BMMachineViewController *ws = self;

    BMPushButton *zoomOut = [[BMPushButton alloc] initWithTitle:@"−" style:BMPushButtonStyleDark];
    zoomOut.toolTip = @"Zoom the 3D viewport out";
    zoomOut.accessibilityIdentifier = @"machine.zoomOut";
    zoomOut.onPress = ^{ [ws zoomOut]; };
    [self.view addSubview:zoomOut];
    self.zoomOutButton = zoomOut;

    BMPushButton *zoomIn = [[BMPushButton alloc] initWithTitle:@"+" style:BMPushButtonStyleDark];
    zoomIn.toolTip = @"Zoom the 3D viewport in";
    zoomIn.accessibilityIdentifier = @"machine.zoomIn";
    zoomIn.onPress = ^{ [ws zoomIn]; };
    [self.view addSubview:zoomIn];
    self.zoomInButton = zoomIn;

    BMPushButton *focus = [[BMPushButton alloc] initWithTitle:@"Focus" style:BMPushButtonStyleDark];
    focus.accessibilityIdentifier = @"machine.focus";
    focus.onPress = ^{ [ws toggleViewportFocus]; };
    [self.view addSubview:focus];
    self.focusButton = focus;

    [self applyViewportLayout];
}

- (void)applyViewportLayout {
    CGFloat h = self.viewportFocused ? kFocusCardH : kCardH;
    self.cardView.frame = NSMakeRect(kCardX, kCardY, kCardW, h);
    self.sceneView.frame = NSMakeRect(0, 0, kCardW, h);
    self.snapshotView.frame = NSMakeRect(0, 0, kCardW, h);
    self.overlay.frame = NSMakeRect(0, 0, kCardW, h);
    CGFloat rowY = kCardY + h - BMPartControlRowH;
    self.zoomOutButton.frame = NSMakeRect(kCardX + 616.0, rowY, 32.0, 28.0);
    self.zoomInButton.frame = NSMakeRect(kCardX + 654.0, rowY, 32.0, 28.0);
    self.focusButton.frame = NSMakeRect(kCardX + 692.0, rowY, 92.0, 28.0);
    self.focusButton.title = self.viewportFocused ? @"Exit Focus" : @"Focus";
    self.focusButton.style = self.viewportFocused ? BMPushButtonStylePrimary : BMPushButtonStyleDark;
    self.focusButton.toolTip = self.viewportFocused ? @"Restore the machine status cards below the viewport" : @"Expand the 3D viewport over the bottom cards";
    [self.overlay setNeedsDisplay:YES];
}

- (void)setViewportFocused:(BOOL)focused {
    if (_viewportFocused == focused) return;
    _viewportFocused = focused;
    [self applyViewportLayout];
    [self.view setNeedsDisplay:YES];
    [self.sceneView setNeedsDisplay:YES];
}

- (void)toggleViewportFocus {
    [self setViewportFocused:!self.viewportFocused];
}

- (void)zoomIn {
    [self zoomBy:BMZoomButtonDelta];
}

- (void)zoomOut {
    [self zoomBy:-BMZoomButtonDelta];
}

#pragma mark - Part explanations

- (NSInteger)partCount {
    return (NSInteger)BMPartTitles().count;
}

- (NSString *)titleForPart:(NSInteger)index {
    if (index < 0 || index >= [self partCount]) return @"";
    return BMPartTitles()[(NSUInteger)index];
}

- (NSString *)explanationForPart:(NSInteger)index {
    if (index < 0 || index >= [self partCount]) return @"";
    return BMPartExplanations()[(NSUInteger)index];
}

- (NSString *)liveValueForPart:(NSInteger)index {
    NSArray<BMHotspotItem *> *items = [self hotspotItems];
    if (index < 0 || index >= (NSInteger)items.count) return @"—";
    return items[(NSUInteger)index].value;
}

- (void)setSelectedPartIndex:(NSInteger)selectedPartIndex {
    NSInteger clamped = selectedPartIndex;
    if (clamped < 0 || clamped >= [self partCount]) clamped = -1;
    if (_selectedPartIndex == clamped) return;
    _selectedPartIndex = clamped;
    [self.overlay setNeedsDisplay:YES];
    [self.view setNeedsDisplay:YES];
}

- (void)selectPart:(NSInteger)index {
    if (index < 0 || index >= [self partCount]) { [self clearSelectedPart]; return; }
    self.selectedPartIndex = index;
    [self focusCameraOnPartAtIndex:index];
}

- (void)clearSelectedPart {
    self.selectedPartIndex = -1;
    [self restoreCameraAfterPartFocus];
}

/// Focus distance per part index, tuned so each element fills the viewport.
- (CGFloat)focusDistanceForPartAtIndex:(NSInteger)index {
    switch (index) {
        case 0: return 11.2; // Bond head
        case 1: return 9.4;  // Wedge tool
        case 2: return 9.0;  // X–Y stage
        case 3: return 11.6; // Wire spool
        case 4: return 9.8;  // Transducer
        case 5: return 10.1; // Stereo microscope
        default: return 12.0;
    }
}

- (void)focusCameraOnPartAtIndex:(NSInteger)index {
    NSArray<BMHotspotItem *> *items = [self hotspotItems];
    if (index < 0 || index >= (NSInteger)items.count) return;
    if (!self.partFocusActive) {
        // Remember the pre-focus view once so closing the panel flies back.
        self.savedAz = self.goalAz;
        self.savedEl = self.goalEl;
        self.savedDist = self.goalDist;
        self.savedTarget = self.goalTarget;
        self.savedPresetIndex = self.presetIndex;
        self.partFocusSaved = YES;
        self.partFocusActive = YES;
    }
    self.goalTarget = items[(NSUInteger)index].anchor;
    self.goalDist = [self focusDistanceForPartAtIndex:index];
    self.goalEl = MAX(12.0, MIN(58.0, self.goalEl));
    self.presetIndex = -1;
    if (self.engine.screenshotMode || [BMStore shared].reducedMotion) [self applyCameraImmediate];
    [self updatePresetButtons];
}

- (void)restoreCameraAfterPartFocus {
    if (!self.partFocusActive) return;
    self.partFocusActive = NO;
    if (!self.partFocusSaved) return;
    self.partFocusSaved = NO;
    self.goalAz = self.savedAz;
    self.goalEl = self.savedEl;
    self.goalDist = self.savedDist;
    self.goalTarget = self.savedTarget;
    self.presetIndex = self.savedPresetIndex;
    if (self.engine.screenshotMode || [BMStore shared].reducedMotion) [self applyCameraImmediate];
    [self updatePresetButtons];
}

- (void)handleSceneClick:(NSPoint)point {
    NSInteger current = self.selectedPartIndex;
    if (current >= 0) {
        NSRect panel = BMPartPanelRect(NSHeight(self.overlay.bounds));
        if (NSPointInRect(point, BMPartCloseRect(panel))) { [self clearSelectedPart]; return; }
        if (NSPointInRect(point, panel)) return;
    }
    NSArray<BMHotspotItem *> *items = [self hotspotItems];
    for (NSInteger i = 0; i < (NSInteger)items.count; i++) {
        if (NSPointInRect(point, items[(NSUInteger)i].labelRect)) {
            [self selectPart:i];
            return;
        }
    }
    if (current >= 0) [self clearSelectedPart];
}

- (void)selectPreset:(NSInteger)presetIndex {
    NSInteger idx = MAX(0, MIN(3, presetIndex));
    // An explicit preset choice cancels any per-element focus without
    // restoring the old view — the preset wins.
    self.partFocusActive = NO;
    self.partFocusSaved = NO;
    self.presetIndex = idx;
    CGFloat az = 31, el = 22, dist = 17.2;
    SCNVector3 target = BMV3(-0.35, 2.85, 0);
    if (idx == 1) { az = -29; el = 27; dist = 17.0; target = BMV3(-0.2, 2.9, 0.05); }
    else if (idx == 2) { az = 35; el = 35; dist = 8.9; target = BMV3(0.15, 2.85, 0.25); }
    else if (idx == 3) { az = 6; el = 60; dist = 19.0; target = BMV3(-0.15, 2.1, -0.1); }
    self.goalAz = az; self.goalEl = el; self.goalDist = dist; self.goalTarget = target;
    if (self.engine.screenshotMode || [BMStore shared].reducedMotion) [self applyCameraImmediate];
    [self updatePresetButtons];
    [self.overlay setNeedsDisplay:YES];
}

- (void)orbitByX:(CGFloat)dx y:(CGFloat)dy {
    if ([BMStore shared].reducedMotion) return;
    self.goalAz = self.curAz - dx * 0.32;
    self.goalEl = MAX(6.0, MIN(76.0, self.curEl + dy * 0.26));
    self.presetIndex = -1;
    [self updatePresetButtons];
}

- (void)zoomBy:(CGFloat)delta {
    if ([BMStore shared].reducedMotion) return;
    self.goalDist = MAX(7.2, MIN(24.5, self.goalDist * (CGFloat)exp(-delta * 0.012)));
}

- (void)applyCameraImmediate {
    self.curAz = self.goalAz; self.curEl = self.goalEl; self.curDist = self.goalDist; self.curTarget = self.goalTarget;
    [self updateCameraNode];
}

- (void)updateCameraNode {
    CGFloat az = self.curAz * (CGFloat)M_PI / 180.0;
    CGFloat el = self.curEl * (CGFloat)M_PI / 180.0;
    CGFloat ce = cos(el);
    SCNVector3 t = self.curTarget;
    self.cameraNode.position = BMV3(t.x + self.curDist * ce * sin(az), t.y + self.curDist * sin(el), t.z + self.curDist * ce * cos(az));
    [self.cameraNode lookAt:t];
    [self.overlay setNeedsDisplay:YES];
}

- (BOOL)projectWorldPoint:(SCNVector3)point toPoint:(NSPoint *)outPoint {
    if (!self.cameraNode || !self.camera) return NO;
    NSSize viewport = self.sceneView.bounds.size;
    CGFloat vw = viewport.width > 1.0 ? viewport.width : kCardW;
    CGFloat vh = viewport.height > 1.0 ? viewport.height : kCardH;
    simd_float4x4 world = self.cameraNode.simdWorldTransform;
    simd_float4x4 view = simd_inverse(world);
    SCNMatrix4 projSCN = [self.camera projectionTransformWithViewportSize:CGSizeMake(vw, vh)];
    simd_float4x4 proj = SCNMatrix4ToMat4(projSCN);
    simd_float4 v = simd_mul(view, simd_make_float4((float)point.x, (float)point.y, (float)point.z, 1.0f));
    simd_float4 c = simd_mul(proj, v);
    if (c.w <= 0.0001f) return NO;
    float nx = c.x / c.w, ny = c.y / c.w;
    if (nx < -1.15f || nx > 1.15f || ny < -1.15f || ny > 1.15f) return NO;
    *outPoint = NSMakePoint((nx * 0.5f + 0.5f) * vw, (1.0f - (ny * 0.5f + 0.5f)) * vh);
    return YES;
}

- (void)setActive:(BOOL)active {
    _active = active;
    if (!active || !self.sceneView) return;
    // Re-show the live scene inside one explicit, non-animated transaction so
    // no implicit layer animation from the tab transition is applied to the
    // SceneKit Metal backing layer.
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (!self.snapshotPrepared) {
        self.sceneView.hidden = NO;
        self.snapshotView.hidden = YES;
    }
    [CATransaction commit];
    [self.sceneView setNeedsDisplay:YES];
}

#pragma mark - Public state

- (void)setEngine:(BMSimulationEngine *)engine {
    _engine = engine;
    [self refresh];
}

- (void)resetForNewSession {
    [self selectPreset:0];
    [self refresh];
}

- (void)refresh {
    BMSimulationEngine *e = self.engine;
    if (self.ringGlowMaterial) {
        BOOL lit = e && e.powerOn && e.lampOn;
        self.ringGlowMaterial.emission.intensity = lit ? 1.85 : 0.08;
        self.ringGlowMaterial.diffuse.contents = lit ? [BMTheme colorWithHex:@"9FDFFF"] : [BMTheme colorWithHex:@"1A222B"];
    }
    if (self.panelStatusMaterial) {
        NSColor *c = (e && e.powerOn) ? ((e.faults != BMFaultCodeNone || e.estop) ? [BMTheme red] : [BMTheme cyan]) : [BMTheme colorWithHex:@"333A42"];
        self.panelStatusMaterial.emission.contents = c;
        self.panelStatusMaterial.diffuse.contents = [c blendedColorWithFraction:0.6 ofColor:[NSColor blackColor]];
    }
    [self.overlay setNeedsDisplay:YES];
    [self.view setNeedsDisplay:YES];
}

- (void)tick:(NSTimeInterval)dt {
    if (!self.active || !self.prepared) return;
    CGFloat k = (CGFloat)(1.0 - exp(-dt * 7.5));
    BOOL moving = NO;
    if (fabs(self.curAz - self.goalAz) > 0.02) { self.curAz += (self.goalAz - self.curAz) * k; moving = YES; } else self.curAz = self.goalAz;
    if (fabs(self.curEl - self.goalEl) > 0.02) { self.curEl += (self.goalEl - self.curEl) * k; moving = YES; } else self.curEl = self.goalEl;
    if (fabs(self.curDist - self.goalDist) > 0.01) { self.curDist += (self.goalDist - self.curDist) * k; moving = YES; } else self.curDist = self.goalDist;
    if (fabs(self.curTarget.x - self.goalTarget.x) > 0.002 || fabs(self.curTarget.y - self.goalTarget.y) > 0.002 || fabs(self.curTarget.z - self.goalTarget.z) > 0.002) {
        self.curTarget = BMVMix(self.curTarget, self.goalTarget, k);
        moving = YES;
    } else self.curTarget = self.goalTarget;
    if (moving) {
        [self updateCameraNode];
        [self.sceneView setNeedsDisplay:YES];
    }
}

- (void)prepareSnapshotForExport {
    [self setViewportFocused:NO];
    [self clearSelectedPart];
    [self selectPreset:0];
    [self applyCameraImmediate];
    self.prepared = YES;
    self.snapshotPrepared = YES;
    self.sceneView.hidden = YES;
    self.snapshotView.hidden = NO;
    if (!self.snapshotRenderer) {
        self.snapshotRenderer = [SCNRenderer rendererWithDevice:nil options:nil];
        self.snapshotRenderer.scene = self.scene;
        self.snapshotRenderer.autoenablesDefaultLighting = NO;
    }
    self.snapshotRenderer.pointOfView = self.cameraNode;
    NSImage *img = [self.snapshotRenderer snapshotAtTime:0 withSize:NSMakeSize(kCardW * 2.0, kCardH * 2.0) antialiasingMode:SCNAntialiasingModeMultisampling4X];
    if (img) self.snapshotView.image = img;
    [self.overlay setNeedsDisplay:YES];
}

#pragma mark - Scene construction

/// Renders a studio backdrop into a concrete bitmap on the main thread.
/// NSImage drawing-handler images are evaluated lazily and can be resolved by
/// SceneKit while it prepares textures off the main thread; baking the bitmap
/// up front keeps all AppKit drawing on the main thread and off the render path.
static NSImage *BMStudioBitmapImage(NSSize size, void (^draw)(NSRect rect)) {
    NSInteger pw = (NSInteger)llround(size.width);
    NSInteger ph = (NSInteger)llround(size.height);
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                                     pixelsWide:pw
                                                                     pixelsHigh:ph
                                                                  bitsPerSample:8
                                                                samplesPerPixel:4
                                                                       hasAlpha:YES
                                                                       isPlanar:NO
                                                                 colorSpaceName:NSDeviceRGBColorSpace
                                                                    bytesPerRow:0
                                                                   bitsPerPixel:0];
    if (!rep) return [[NSImage alloc] initWithSize:size];
    rep.size = size;
    NSGraphicsContext *ctx = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
    if (ctx) {
        [NSGraphicsContext saveGraphicsState];
        [NSGraphicsContext setCurrentContext:ctx];
        draw(NSMakeRect(0, 0, size.width, size.height));
        [NSGraphicsContext restoreGraphicsState];
    }
    NSImage *image = [[NSImage alloc] initWithSize:size];
    [image addRepresentation:rep];
    return image;
}

- (NSImage *)studioEnvironmentImage {
    return BMStudioBitmapImage(NSMakeSize(1024, 512), ^(NSRect r) {
        [[NSColor colorWithSRGBRed:0.018 green:0.024 blue:0.034 alpha:1.0] setFill];
        BMFillRect(r);
        NSGradient *sky = [[NSGradient alloc] initWithColorsAndLocations:
            [NSColor colorWithSRGBRed:0.045 green:0.062 blue:0.09 alpha:0.0], 0.0,
            [NSColor colorWithSRGBRed:0.10 green:0.14 blue:0.21 alpha:0.92], 0.47,
            [NSColor colorWithSRGBRed:0.045 green:0.062 blue:0.09 alpha:0.88], 0.58,
            [NSColor colorWithSRGBRed:0.010 green:0.013 blue:0.018 alpha:1.0], 1.0, nil];
        [sky drawInRect:r angle:90];
        void (^glow)(NSRect, NSColor *) = ^(NSRect rr, NSColor *c) {
            NSGradient *g = [[NSGradient alloc] initWithColors:@[c, [c colorWithAlphaComponent:0.0]]];
            [g drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:rr] relativeCenterPosition:NSZeroPoint];
        };
        glow(NSMakeRect(180, 336, 664, 148), [NSColor colorWithSRGBRed:1.0 green:0.98 blue:0.94 alpha:0.98]);
        glow(NSMakeRect(34, 130, 156, 320), [NSColor colorWithSRGBRed:0.60 green:0.77 blue:1.0 alpha:0.88]);
        glow(NSMakeRect(838, 148, 156, 282), [NSColor colorWithSRGBRed:1.0 green:0.84 blue:0.63 alpha:0.84]);
        glow(NSMakeRect(446, 248, 132, 116), [NSColor colorWithSRGBRed:1.0 green:1.0 blue:1.0 alpha:0.86]);
        glow(NSMakeRect(240, 6, 544, 92), [NSColor colorWithSRGBRed:0.25 green:0.37 blue:0.56 alpha:0.48]);
    });
}

- (NSImage *)studioBackgroundImage {
    return BMStudioBitmapImage(NSMakeSize(1600, 1000), ^(NSRect r) {
        [[NSColor colorWithSRGBRed:0.025 green:0.033 blue:0.047 alpha:1.0] setFill];
        BMFillRect(r);
        NSGradient *base = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"1A2534"],
                                                                 [BMTheme colorWithHex:@"0C1119"],
                                                                 [BMTheme colorWithHex:@"06080C"]]];
        [base drawInRect:r angle:-90];
        void (^glow)(NSRect, NSColor *) = ^(NSRect rr, NSColor *c) {
            NSGradient *g = [[NSGradient alloc] initWithColors:@[c, [c colorWithAlphaComponent:0.0]]];
            [g drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:rr] relativeCenterPosition:NSZeroPoint];
        };
        glow(NSMakeRect(320, 290, 960, 720), [NSColor colorWithSRGBRed:0.16 green:0.27 blue:0.42 alpha:0.62]);
        glow(NSMakeRect(760, 60, 700, 460), [NSColor colorWithSRGBRed:0.44 green:0.29 blue:0.14 alpha:0.34]);
        glow(NSMakeRect(300, 60, 700, 360), [NSColor colorWithSRGBRed:0.10 green:0.26 blue:0.36 alpha:0.30]);
        NSGradient *vignette = [[NSGradient alloc] initWithColorsAndLocations:
            [NSColor colorWithSRGBRed:0 green:0 blue:0 alpha:0.62], 0.0,
            [NSColor colorWithSRGBRed:0 green:0 blue:0 alpha:0.0], 0.55,
            [NSColor colorWithSRGBRed:0 green:0 blue:0 alpha:0.0], 0.72,
            [NSColor colorWithSRGBRed:0 green:0 blue:0 alpha:0.58], 1.0, nil];
        [vignette drawInRect:r angle:0];
    });
}

- (void)buildScene {
    self.scene = [SCNScene scene];
    self.scene.background.contents = [self studioBackgroundImage];
    self.scene.lightingEnvironment.contents = [self studioEnvironmentImage];
    self.scene.lightingEnvironment.intensity = 1.35;

    SCNNode *camNode = [SCNNode node];
    camNode.name = @"Camera";
    SCNCamera *cam = [SCNCamera camera];
    cam.fieldOfView = 36.0;
    cam.zNear = 0.2;
    cam.zFar = 160.0;
    cam.wantsHDR = YES;
    cam.wantsExposureAdaptation = NO;
    cam.exposureOffset = 0.25;
    cam.bloomIntensity = 0.55;
    cam.bloomThreshold = 1.15;
    cam.bloomBlurRadius = 7.0;
    cam.bloomIterationCount = 3;
    cam.vignettingIntensity = 0.26;
    cam.vignettingPower = 1.7;
    cam.saturation = 1.06;
    cam.contrast = 1.04;
    cam.screenSpaceAmbientOcclusionIntensity = 0.42;
    cam.screenSpaceAmbientOcclusionRadius = 6.0;
    cam.screenSpaceAmbientOcclusionBias = 0.035;
    cam.screenSpaceAmbientOcclusionDepthThreshold = 0.25;
    cam.screenSpaceAmbientOcclusionNormalThreshold = 0.4;
    camNode.camera = cam;
    self.camera = cam;
    self.cameraNode = camNode;
    [self.scene.rootNode addChildNode:camNode];

    [self buildStudio];
    [self buildBase];
    [self buildControlPanel];
    [self buildStage];
    [self buildColumnAndBoom];
    [self buildBondHead];
    [self buildMicroscope];
    [self buildSpool];
    [self buildIlluminators];
    [self buildHose];
}

- (void)buildStudio {
    SCNNode *root = self.scene.rootNode;

    SCNCylinder *ground = [SCNCylinder cylinderWithRadius:48.0 height:0.10];
    ground.radialSegmentCount = 96;
    ground.firstMaterial = [self matNamed:@"floor"];
    SCNNode *groundNode = [SCNNode nodeWithGeometry:ground];
    groundNode.position = BMV3(0, -0.15, 0);
    groundNode.castsShadow = NO;
    [root addChildNode:groundNode];

    SCNCylinder *platform = [SCNCylinder cylinderWithRadius:6.42 height:0.10];
    platform.radialSegmentCount = 96;
    platform.firstMaterial = [self matNamed:@"graphiteDeep"];
    SCNNode *platformNode = [SCNNode nodeWithGeometry:platform];
    platformNode.position = BMV3(0, -0.05, 0);
    platformNode.castsShadow = NO;
    [root addChildNode:platformNode];

    SCNNode *ring = [self torusRing:6.20 tube:0.018 at:BMV3(0, 0.008, 0) euler:SCNVector3Zero mat:@"cyanGlow" parent:root];
    ring.castsShadow = NO;
    SCNNode *inner = [self torusRing:5.30 tube:0.011 at:BMV3(0, 0.009, 0) euler:SCNVector3Zero mat:@"aluDark" parent:root];
    inner.castsShadow = NO;

    SCNLight *ambient = [SCNLight light];
    ambient.type = SCNLightTypeAmbient;
    ambient.color = [NSColor colorWithSRGBRed:0.55 green:0.65 blue:0.82 alpha:1.0];
    ambient.intensity = 170;
    SCNNode *ambientNode = [SCNNode node];
    ambientNode.light = ambient;
    [root addChildNode:ambientNode];

    SCNLight *key = [SCNLight light];
    key.type = SCNLightTypeDirectional;
    key.color = [NSColor colorWithSRGBRed:1.0 green:0.95 blue:0.88 alpha:1.0];
    key.intensity = 1050;
    key.castsShadow = YES;
    key.shadowRadius = 4.0;
    key.shadowSampleCount = 16;
    key.shadowMapSize = CGSizeMake(2048, 2048);
    key.shadowColor = [NSColor colorWithWhite:0 alpha:0.62];
    key.orthographicScale = 10.0;
    key.zNear = 1.0;
    key.zFar = 48.0;
    SCNNode *keyNode = [SCNNode node];
    keyNode.light = key;
    keyNode.position = BMV3(8.5, 14.0, 10.0);
    [keyNode lookAt:BMV3(0, 2.4, 0)];
    [root addChildNode:keyNode];

    SCNLight *fill = [SCNLight light];
    fill.type = SCNLightTypeDirectional;
    fill.color = [NSColor colorWithSRGBRed:0.66 green:0.80 blue:1.0 alpha:1.0];
    fill.intensity = 360;
    fill.castsShadow = NO;
    SCNNode *fillNode = [SCNNode node];
    fillNode.light = fill;
    fillNode.position = BMV3(-9, 6, 7);
    [fillNode lookAt:BMV3(0, 2.5, 0)];
    [root addChildNode:fillNode];

    SCNLight *rim = [SCNLight light];
    rim.type = SCNLightTypeDirectional;
    rim.color = [NSColor colorWithSRGBRed:0.68 green:0.86 blue:1.0 alpha:1.0];
    rim.intensity = 680;
    rim.castsShadow = NO;
    SCNNode *rimNode = [SCNNode node];
    rimNode.light = rim;
    rimNode.position = BMV3(4, 8, -11);
    [rimNode lookAt:BMV3(0, 3, 0)];
    [root addChildNode:rimNode];

    SCNLight *spot = [SCNLight light];
    spot.type = SCNLightTypeSpot;
    spot.color = [NSColor colorWithSRGBRed:1.0 green:0.90 blue:0.76 alpha:1.0];
    spot.intensity = 620;
    spot.spotInnerAngle = 20;
    spot.spotOuterAngle = 52;
    spot.attenuationStartDistance = 1.0;
    spot.attenuationEndDistance = 18.0;
    spot.castsShadow = NO;
    SCNNode *spotNode = [SCNNode node];
    spotNode.light = spot;
    spotNode.position = BMV3(0.7, 8.0, 3.0);
    [spotNode lookAt:BMV3(0.15, 2.3, 0.25)];
    [root addChildNode:spotNode];

    SCNLight *panelLight = [SCNLight light];
    panelLight.type = SCNLightTypeOmni;
    panelLight.color = [NSColor colorWithSRGBRed:1.0 green:0.82 blue:0.60 alpha:1.0];
    panelLight.intensity = 95;
    panelLight.attenuationStartDistance = 0.5;
    panelLight.attenuationEndDistance = 5.5;
    SCNNode *panelNode = [SCNNode node];
    panelNode.light = panelLight;
    panelNode.position = BMV3(0, 2.4, 4.0);
    [root addChildNode:panelNode];
}

- (void)buildBase {
    SCNNode *root = self.scene.rootNode;
    for (NSInteger i = 0; i < 4; i++) {
        CGFloat x = (i % 2 == 0) ? -3.55 : 3.55;
        CGFloat z = (i / 2 == 0) ? -2.25 : 2.25;
        [self cylinderRadius:0.24 height:0.14 at:BMV3(x, 0.07, z) euler:SCNVector3Zero mat:@"rubber" parent:root];
    }
    [self box:BMV3(8.4, 0.88, 5.6) at:BMV3(0, 0.58, 0) chamfer:0.14 mat:@"graphite" parent:root];
    [self box:BMV3(8.12, 0.14, 5.34) at:BMV3(0, 1.08, 0) chamfer:0.06 mat:@"anodized" parent:root];
    [self box:BMV3(7.9, 0.05, 0.10) at:BMV3(0, 1.155, 2.62) chamfer:0.02 mat:@"aluDark" parent:root];
    [self box:BMV3(5.70, 0.03, 4.35) at:BMV3(0.30, 1.165, -0.02) chamfer:0.02 mat:@"rubber" parent:root];

    [self box:BMV3(7.94, 0.58, 0.09) at:BMV3(0, 0.60, 2.81) chamfer:0.04 mat:@"alu" parent:root];
    [self box:BMV3(4.60, 0.34, 0.035) at:BMV3(-0.80, 0.60, 2.865) chamfer:0.02 mat:@"graphiteDeep" parent:root];
    [self text:@"BM-01" font:@"HelveticaNeue-Bold" size:0.21 at:BMV3(-2.94, 0.62, 2.89) mat:@"alu" parent:root];
    [self text:@"62.5 kHz ULTRASONIC WEDGE BONDER" font:@"HelveticaNeue-Medium" size:0.068 at:BMV3(-2.12, 0.665, 2.89) mat:@"alu" parent:root];
    [self text:@"SERIAL BM01-0042" font:@"HelveticaNeue-Medium" size:0.055 at:BMV3(-2.12, 0.565, 2.89) mat:@"alu" parent:root];

    SCNNode *strip = [self box:BMV3(7.62, 0.035, 0.03) at:BMV3(0, 0.33, 2.855) chamfer:0.015 mat:@"amberGlow" parent:root];
    strip.castsShadow = NO;

    for (NSInteger i = 0; i < 6; i++) {
        [self box:BMV3(0.09, 0.30, 0.025) at:BMV3(2.15 + i * 0.20, 0.60, 2.868) chamfer:0.01 mat:@"rubber" parent:root];
    }
    for (NSInteger i = 0; i < 5; i++) {
        [self box:BMV3(0.025, 0.32, 0.14) at:BMV3(4.212, 0.60, -1.58 + i * 0.25) chamfer:0.008 mat:@"rubber" parent:root];
    }
    for (NSInteger i = 0; i < 4; i++) {
        CGFloat x = (i % 2 == 0) ? -3.86 : 3.86;
        CGFloat z = (i / 2 == 0) ? -2.52 : 2.52;
        [self cylinderRadius:0.045 height:0.02 at:BMV3(x, 1.158, z) euler:SCNVector3Zero mat:@"chrome" parent:root];
    }
}

- (void)buildControlPanel {
    SCNNode *root = self.scene.rootNode;
    SCNNode *panelNode = [SCNNode node];
    panelNode.position = BMV3(0, 1.13, 2.23);
    panelNode.eulerAngles = BMV3(0.27, 0, 0);
    [root addChildNode:panelNode];

    [self box:BMV3(7.38, 0.10, 1.38) at:SCNVector3Zero chamfer:0.05 mat:@"panel" parent:panelNode];
    [self box:BMV3(7.04, 0.022, 1.14) at:BMV3(0, 0.060, 0) chamfer:0.02 mat:@"anodized" parent:panelNode];

    [self box:BMV3(1.52, 0.035, 0.48) at:BMV3(-2.30, 0.086, -0.16) chamfer:0.02 mat:@"graphiteDeep" parent:panelNode];
    SCNNode *displayText = [self text:@"120°C  26.4" font:@"Menlo-Bold" size:0.155 at:BMV3(-2.93, 0.108, -0.07) mat:@"cyanGlow" parent:panelNode];
    displayText.eulerAngles = BMV3(-M_PI_2, 0, 0);
    SCNNode *displayText2 = [self text:@"READY" font:@"Menlo-Bold" size:0.075 at:BMV3(-1.65, 0.108, 0.02) mat:@"amberGlow" parent:panelNode];
    displayText2.eulerAngles = BMV3(-M_PI_2, 0, 0);

    for (NSInteger i = 0; i < 5; i++) {
        [self cylinderRadius:0.060 height:0.045 at:BMV3(-2.85 + i * 0.19, 0.095, 0.30) euler:SCNVector3Zero mat:@"aluDark" parent:panelNode];
        SCNNode *led = [self sphereRadius:0.020 at:BMV3(-2.85 + i * 0.19, 0.120, 0.37) mat:(i == 1 ? @"greenGlow" : (i == 3 ? @"amberGlow" : @"cyanGlow")) parent:panelNode];
        led.castsShadow = NO;
    }

    // Joystick.
    [self cylinderRadius:0.26 height:0.07 at:BMV3(-0.42, 0.095, 0.03) euler:SCNVector3Zero mat:@"aluDark" parent:panelNode];
    [self coneFromTip:BMV3(-0.42, 0.36, 0.03) toBase:BMV3(-0.42, 0.12, 0.03) tipRadius:0.06 baseRadius:0.18 mat:@"rubber" parent:panelNode];
    [self rodFrom:BMV3(-0.42, 0.27, 0.03) to:BMV3(-0.32, 0.57, 0.11) radius:0.045 mat:@"chrome" parent:panelNode];
    [self sphereRadius:0.115 at:BMV3(-0.31, 0.61, 0.12) mat:@"anodized" parent:panelNode];
    [self torusRing:0.072 tube:0.016 at:BMV3(-0.38, 0.43, 0.07) euler:SCNVector3Zero mat:@"amberGlow" parent:panelNode];

    // Knobs.
    for (NSInteger i = 0; i < 3; i++) {
        CGFloat x = 0.62 + i * 0.46;
        [self cylinderRadius:0.15 height:0.06 at:BMV3(x, 0.095, -0.18) euler:SCNVector3Zero mat:@"aluDark" parent:panelNode];
        [self cylinderRadius:0.115 height:0.13 at:BMV3(x, 0.17, -0.18) euler:SCNVector3Zero mat:@"anodized" parent:panelNode];
        [self torusRing:0.115 tube:0.016 at:BMV3(x, 0.238, -0.18) euler:SCNVector3Zero mat:@"chrome" parent:panelNode];
        [self box:BMV3(0.028, 0.018, 0.10) at:BMV3(x, 0.246, -0.23) chamfer:0.006 mat:@"white" parent:panelNode];
    }
    for (NSInteger i = 0; i < 3; i++) {
        CGFloat x = 0.70 + i * 0.27;
        [self cylinderRadius:0.05 height:0.04 at:BMV3(x, 0.095, 0.28) euler:SCNVector3Zero mat:@"chrome" parent:panelNode];
        [self rodFrom:BMV3(x, 0.11, 0.28) to:BMV3(x + 0.02, 0.20, 0.33) radius:0.022 mat:@"anodized" parent:panelNode];
    }

    // Emergency stop.
    [self cylinderRadius:0.28 height:0.06 at:BMV3(2.78, 0.095, 0.02) euler:SCNVector3Zero mat:@"yellow" parent:panelNode];
    [self cylinderRadius:0.21 height:0.11 at:BMV3(2.78, 0.175, 0.02) euler:SCNVector3Zero mat:@"red" parent:panelNode];
    [self torusRing:0.20 tube:0.035 at:BMV3(2.78, 0.235, 0.02) euler:SCNVector3Zero mat:@"red" parent:panelNode];
    [self cylinderRadius:0.07 height:0.015 at:BMV3(2.78, 0.255, 0.02) euler:SCNVector3Zero mat:@"chrome" parent:panelNode];

    [self cylinderRadius:0.11 height:0.08 at:BMV3(2.12, 0.105, -0.20) euler:SCNVector3Zero mat:@"chrome" parent:panelNode];
    [self box:BMV3(0.11, 0.02, 0.03) at:BMV3(2.12, 0.15, -0.20) chamfer:0.005 mat:@"graphiteDeep" parent:panelNode];
    [self box:BMV3(0.34, 0.04, 0.20) at:BMV3(2.10, 0.09, 0.30) chamfer:0.01 mat:@"graphiteDeep" parent:panelNode];
    [self box:BMV3(0.24, 0.03, 0.14) at:BMV3(2.10, 0.11, 0.30) chamfer:0.008 mat:@"rubber" parent:panelNode];

    for (NSInteger i = 0; i < 2; i++) {
        SCNNode *edge = [self box:BMV3(0.03, 0.02, 0.98) at:BMV3(i == 0 ? -3.56 : 3.56, 0.070, 0) chamfer:0.008 mat:@"cyanGlow" parent:panelNode];
        edge.castsShadow = NO;
    }
}

- (void)buildStage {
    SCNNode *root = self.scene.rootNode;
    [self box:BMV3(3.55, 0.34, 3.10) at:BMV3(0.15, 1.34, 0.25) chamfer:0.06 mat:@"graphite" parent:root];
    for (NSInteger i = 0; i < 2; i++) {
        [self cylinderRadius:0.045 height:3.20 at:BMV3(0.15, 1.55, 0.25 + (i == 0 ? -1.15 : 1.15)) euler:BMV3(0, 0, M_PI_2) mat:@"chrome" parent:root];
    }
    [self cylinderRadius:0.055 height:3.20 at:BMV3(0.15, 1.39, 1.86) euler:BMV3(0, 0, M_PI_2) mat:@"chrome" parent:root];
    for (NSInteger i = 0; i < 16; i++) {
        [self torusRing:0.060 tube:0.013 at:BMV3(-1.30 + i * 0.19, 1.39, 1.86) euler:BMV3(0, 0, M_PI_2) mat:@"aluDark" parent:root];
    }
    [self box:BMV3(0.44, 0.44, 0.44) at:BMV3(2.10, 1.39, 1.86) chamfer:0.04 mat:@"anodized" parent:root];
    [self cylinderRadius:0.16 height:0.12 at:BMV3(2.38, 1.39, 1.86) euler:BMV3(0, 0, M_PI_2) mat:@"alu" parent:root];
    [self cylinderRadius:0.05 height:0.22 at:BMV3(1.82, 1.39, 1.86) euler:BMV3(0, 0, M_PI_2) mat:@"chrome" parent:root];
    [self cylinderRadius:0.15 height:0.18 at:BMV3(-1.58, 1.39, 1.86) euler:BMV3(0, 0, M_PI_2) mat:@"alu" parent:root];
    [self torusRing:0.15 tube:0.018 at:BMV3(-1.48, 1.39, 1.86) euler:BMV3(0, 0, M_PI_2) mat:@"chrome" parent:root];

    [self box:BMV3(2.95, 0.30, 2.55) at:BMV3(0.15, 1.67, 0.22) chamfer:0.05 mat:@"aluDark" parent:root];
    for (NSInteger i = 0; i < 2; i++) {
        [self cylinderRadius:0.040 height:2.60 at:BMV3(0.15 + (i == 0 ? -1.08 : 1.08), 1.86, 0.22) euler:BMV3(M_PI_2, 0, 0) mat:@"chrome" parent:root];
    }
    [self cylinderRadius:0.050 height:2.70 at:BMV3(1.72, 1.72, 0.22) euler:BMV3(M_PI_2, 0, 0) mat:@"chrome" parent:root];
    for (NSInteger i = 0; i < 13; i++) {
        [self torusRing:0.055 tube:0.012 at:BMV3(1.72, 1.72, -1.00 + i * 0.20) euler:BMV3(M_PI_2, 0, 0) mat:@"aluDark" parent:root];
    }
    [self box:BMV3(0.38, 0.38, 0.38) at:BMV3(1.72, 1.72, -1.46) chamfer:0.035 mat:@"anodized" parent:root];
    [self cylinderRadius:0.13 height:0.16 at:BMV3(1.72, 1.72, 1.70) euler:BMV3(M_PI_2, 0, 0) mat:@"alu" parent:root];

    [self box:BMV3(2.45, 0.16, 2.15) at:BMV3(0.15, 1.92, 0.22) chamfer:0.05 mat:@"anodized" parent:root];
    [self box:BMV3(1.95, 0.16, 1.75) at:BMV3(0.15, 2.07, 0.22) chamfer:0.04 mat:@"alu" parent:root];
    for (NSInteger i = 0; i < 2; i++) {
        SCNNode *glow = [self box:BMV3(i == 0 ? 1.55 : 0.025, 0.03, i == 0 ? 0.025 : 1.35)
                              at:BMV3(i == 0 ? 0.15 : (0.15 - 0.985), 2.02, i == 0 ? 1.105 : 0.22)
                         chamfer:0.01 mat:@"amberGlow" parent:root];
        glow.castsShadow = NO;
    }
    SCNNode *glow2 = [self box:BMV3(0.025, 0.03, 1.35) at:BMV3(1.135, 2.02, 0.22) chamfer:0.01 mat:@"amberGlow" parent:root];
    glow2.castsShadow = NO;
    for (NSInteger i = 0; i < 4; i++) {
        CGFloat x = (i % 2 == 0) ? 0.15 - 0.82 : 0.15 + 0.82;
        CGFloat z = (i / 2 == 0) ? 0.22 - 0.72 : 0.22 + 0.72;
        [self cylinderRadius:0.040 height:0.022 at:BMV3(x, 2.158, z) euler:SCNVector3Zero mat:@"chrome" parent:root];
    }

    [self box:BMV3(1.58, 0.075, 1.45) at:BMV3(0.15, 2.19, 0.22) chamfer:0.025 mat:@"pcb" parent:root];
    for (NSInteger i = 0; i < 2; i++) {
        [self box:BMV3(0.03, 0.012, 0.92) at:BMV3(i == 0 ? -0.54 : 0.84, 2.232, 0.22) chamfer:0.004 mat:@"gold" parent:root];
    }
    for (NSInteger i = 0; i < 4; i++) {
        CGFloat x = (i % 2 == 0) ? -0.56 : 0.86;
        CGFloat z = (i / 2 == 0) ? -0.38 : 0.82;
        [self cylinderRadius:0.025 height:0.012 at:BMV3(x, 2.232, z) euler:SCNVector3Zero mat:@"gold" parent:root];
    }

    [self box:BMV3(0.74, 0.13, 0.88) at:BMV3(-0.13, 2.30, 0.22) chamfer:0.025 mat:@"silicon" parent:root];
    [self box:BMV3(0.64, 0.012, 0.78) at:BMV3(-0.13, 2.376, 0.22) chamfer:0.008 mat:@"violetGlow" parent:root];
    for (NSInteger i = 0; i < 5; i++) {
        CGFloat z = -0.14 + i * 0.15;
        [self box:BMV3(0.085, 0.020, 0.080) at:BMV3(0.205, 2.372, 0.22 + z) chamfer:0.006 mat:@"gold" parent:root];
        [self box:BMV3(0.070, 0.018, 0.075) at:BMV3(-0.465, 2.370, 0.22 + z) chamfer:0.005 mat:@"gold" parent:root];
    }

    [self box:BMV3(0.52, 0.11, 1.10) at:BMV3(0.72, 2.285, 0.22) chamfer:0.02 mat:@"anodized" parent:root];
    [self box:BMV3(0.055, 0.020, 1.00) at:BMV3(0.72, 2.345, 0.22) chamfer:0.008 mat:@"gold" parent:root];
    for (NSInteger i = 0; i < 5; i++) {
        CGFloat z = -0.14 + i * 0.15;
        [self box:BMV3(0.13, 0.020, 0.085) at:BMV3(0.58, 2.352, 0.22 + z) chamfer:0.006 mat:@"gold" parent:root];
        [self bezierTubeIn:root
                        p0:BMV3(0.205, 2.385, 0.22 + z)
                        p1:BMV3(0.275, 2.705, 0.22 + z)
                        p2:BMV3(0.500, 2.705, 0.22 + z)
                        p3:BMV3(0.58, 2.365, 0.22 + z)
                    radius:0.0125 segments:9 mat:@"wire" ribbed:NO];
    }

    SCNNode *led = [self box:BMV3(0.16, 0.035, 0.03) at:BMV3(0.15, 1.345, 1.805) chamfer:0.01 mat:@"greenGlow" parent:root];
    led.castsShadow = NO;
}

- (void)buildColumnAndBoom {
    SCNNode *root = self.scene.rootNode;
    [self box:BMV3(1.50, 0.36, 1.50) at:BMV3(-2.65, 1.32, -1.42) chamfer:0.06 mat:@"graphite" parent:root];
    for (NSInteger i = 0; i < 4; i++) {
        CGFloat x = -2.65 + (i % 2 == 0 ? -0.58 : 0.58);
        CGFloat z = -1.42 + (i / 2 == 0 ? -0.58 : 0.58);
        [self cylinderRadius:0.060 height:0.04 at:BMV3(x, 1.52, z) euler:SCNVector3Zero mat:@"chrome" parent:root];
    }
    [self box:BMV3(0.94, 4.90, 1.00) at:BMV3(-2.65, 3.93, -1.45) chamfer:0.07 mat:@"alu" parent:root];
    [self box:BMV3(0.36, 4.30, 0.07) at:BMV3(-2.65, 3.95, -0.94) chamfer:0.02 mat:@"anodized" parent:root];
    for (NSInteger i = 0; i < 2; i++) {
        [self cylinderRadius:0.055 height:4.35 at:BMV3(-2.65 + (i == 0 ? -0.22 : 0.22), 3.95, -0.90) euler:SCNVector3Zero mat:@"chrome" parent:root];
    }
    SCNNode *accent = [self box:BMV3(0.03, 3.20, 0.06) at:BMV3(-3.135, 3.80, -0.95) chamfer:0.01 mat:@"amberGlow" parent:root];
    accent.castsShadow = NO;
    [self box:BMV3(1.06, 0.28, 1.12) at:BMV3(-2.65, 6.52, -1.45) chamfer:0.05 mat:@"graphite" parent:root];
    SCNNode *status = [self box:BMV3(0.50, 0.06, 0.03) at:BMV3(-2.65, 6.52, -0.878) chamfer:0.015 mat:@"cyanGlow" parent:root];
    status.castsShadow = NO;

    [self box:BMV3(4.45, 0.52, 0.68) at:BMV3(-0.55, 5.95, -1.42) chamfer:0.06 mat:@"alu" parent:root];
    [self box:BMV3(3.50, 0.16, 0.05) at:BMV3(-0.45, 5.95, -1.07) chamfer:0.02 mat:@"anodized" parent:root];
    [self box:BMV3(3.90, 0.08, 0.12) at:BMV3(-0.45, 5.66, -1.15) chamfer:0.02 mat:@"chrome" parent:root];
    SCNNode *boomAccent = [self box:BMV3(2.40, 0.035, 0.02) at:BMV3(-1.00, 5.79, -1.076) chamfer:0.008 mat:@"amberGlow" parent:root];
    boomAccent.castsShadow = NO;
    [self bezierTubeIn:root p0:BMV3(-2.15, 6.30, -1.35) p1:BMV3(-1.40, 6.62, -1.20) p2:BMV3(0.00, 6.45, -1.00) p3:BMV3(0.35, 5.98, -0.95) radius:0.060 segments:14 mat:@"rubber" ribbed:YES];
}

- (void)buildBondHead {
    SCNNode *root = self.scene.rootNode;
    [self box:BMV3(1.05, 1.00, 1.15) at:BMV3(0.35, 5.36, -0.82) chamfer:0.07 mat:@"graphite" parent:root];
    [self box:BMV3(0.95, 1.65, 0.32) at:BMV3(0.35, 4.86, -0.10) chamfer:0.06 mat:@"alu" parent:root];

    [self cylinderRadius:0.275 height:1.55 at:BMV3(0.42, 4.52, 0.28) euler:BMV3(0, 0, M_PI_2) mat:@"anodized" parent:root];
    [self torusRing:0.275 tube:0.035 at:BMV3(-0.34, 4.52, 0.28) euler:BMV3(0, 0, M_PI_2) mat:@"chrome" parent:root];
    [self torusRing:0.275 tube:0.035 at:BMV3(1.18, 4.52, 0.28) euler:BMV3(0, 0, M_PI_2) mat:@"chrome" parent:root];
    for (NSInteger i = 0; i < 4; i++) {
        [self torusRing:0.282 tube:0.018 at:BMV3(0.82 + i * 0.075, 4.52, 0.28) euler:BMV3(0, 0, M_PI_2) mat:@"copper" parent:root];
    }
    SCNNode *txLed = [self sphereRadius:0.045 at:BMV3(0.55, 4.805, 0.28) mat:@"greenGlow" parent:root];
    txLed.castsShadow = NO;
    [self cylinderRadius:0.15 height:0.22 at:BMV3(1.30, 4.52, 0.28) euler:BMV3(0, 0, M_PI_2) mat:@"anodized" parent:root];
    [self bezierTubeIn:root p0:BMV3(1.38, 4.52, 0.28) p1:BMV3(1.56, 4.92, 0.22) p2:BMV3(1.38, 5.66, 0.05) p3:BMV3(1.14, 5.90, -0.26) radius:0.055 segments:13 mat:@"rubber" ribbed:YES];

    [self coneFromTip:BMV3(-0.86, 4.52, 0.28) toBase:BMV3(-0.35, 4.52, 0.28) tipRadius:0.105 baseRadius:0.275 mat:@"chrome" parent:root];
    [self cylinderRadius:0.13 height:0.22 at:BMV3(-0.95, 4.52, 0.28) euler:BMV3(0, 0, M_PI_2) mat:@"ceramic" parent:root];
    [self torusRing:0.13 tube:0.025 at:BMV3(-0.99, 4.52, 0.28) euler:BMV3(0, 0, M_PI_2) mat:@"red" parent:root];
    [self cylinderRadius:0.09 height:0.10 at:BMV3(-1.08, 4.52, 0.28) euler:BMV3(0, 0, M_PI_2) mat:@"chrome" parent:root];

    SCNVector3 toolTip = BMV3(-0.28, 2.83, 0.34);
    SCNVector3 toolBase = BMV3(-0.96, 4.44, 0.30);
    [self coneFromTip:toolTip toBase:toolBase tipRadius:0.032 baseRadius:0.095 mat:@"aluDark" parent:root];
    [self coneFromTip:toolTip toBase:BMV3(-0.43, 3.22, 0.33) tipRadius:0.020 baseRadius:0.052 mat:@"ceramic" parent:root];
    [self box:BMV3(0.34, 0.22, 0.26) at:BMV3(-0.92, 4.38, 0.30) chamfer:0.04 mat:@"alu" parent:root];
    [self box:BMV3(0.12, 0.30, 0.10) at:BMV3(-0.72, 4.28, 0.20) chamfer:0.025 mat:@"chrome" parent:root];
    [self box:BMV3(0.28, 0.24, 0.22) at:BMV3(-0.50, 4.02, 0.12) chamfer:0.03 mat:@"anodized" parent:root];
    [self box:BMV3(0.30, 0.06, 0.16) at:BMV3(-0.42, 4.05, 0.26) chamfer:0.015 mat:@"chrome" parent:root];

    NSArray<NSValue *> *wirePath = @[
        [NSValue valueWithBytes:&(SCNVector3){1.15, 5.85, -1.05} objCType:@encode(SCNVector3)],
        [NSValue valueWithBytes:&(SCNVector3){1.02, 5.42, -0.55} objCType:@encode(SCNVector3)],
        [NSValue valueWithBytes:&(SCNVector3){0.55, 5.12, -0.12} objCType:@encode(SCNVector3)],
        [NSValue valueWithBytes:&(SCNVector3){-0.10, 4.95, 0.16} objCType:@encode(SCNVector3)],
        [NSValue valueWithBytes:&(SCNVector3){-0.62, 4.62, 0.25} objCType:@encode(SCNVector3)],
        [NSValue valueWithBytes:&(SCNVector3){-0.78, 4.30, 0.28} objCType:@encode(SCNVector3)],
        [NSValue valueWithBytes:&(SCNVector3){-0.72, 3.90, 0.29} objCType:@encode(SCNVector3)],
        [NSValue valueWithBytes:&(SCNVector3){-0.58, 3.50, 0.31} objCType:@encode(SCNVector3)],
        [NSValue valueWithBytes:&(SCNVector3){-0.42, 3.10, 0.33} objCType:@encode(SCNVector3)],
        [NSValue valueWithBytes:&(SCNVector3){-0.29, 2.85, 0.34} objCType:@encode(SCNVector3)]
    ];
    for (NSInteger i = 1; i < (NSInteger)wirePath.count; i++) {
        SCNVector3 a, b;
        [wirePath[(NSUInteger)(i - 1)] getValue:&a];
        [wirePath[(NSUInteger)i] getValue:&b];
        [self rodFrom:a to:b radius:0.013 mat:@"wire" parent:root];
    }
}

- (void)buildMicroscope {
    SCNNode *root = self.scene.rootNode;
    SCNNode *scope = [SCNNode node];
    scope.position = BMV3(1.42, 5.18, 0.58);
    scope.eulerAngles = BMV3(-0.28, 0, -0.16);
    [root addChildNode:scope];

    [self box:BMV3(0.88, 0.95, 0.82) at:SCNVector3Zero chamfer:0.09 mat:@"graphite" parent:scope];
    [self box:BMV3(0.92, 0.16, 0.86) at:BMV3(0, 0.50, 0) chamfer:0.06 mat:@"alu" parent:scope];
    [self cylinderRadius:0.30 height:0.52 at:BMV3(0, -0.66, 0) euler:SCNVector3Zero mat:@"anodized" parent:scope];
    [self torusRing:0.30 tube:0.030 at:BMV3(0, -0.43, 0) euler:SCNVector3Zero mat:@"chrome" parent:scope];
    [self cylinderRadius:0.22 height:0.05 at:BMV3(0, -0.935, 0) euler:SCNVector3Zero mat:@"glassLens" parent:scope];
    [self torusRing:0.43 tube:0.070 at:BMV3(0, -0.83, 0) euler:SCNVector3Zero mat:@"anodized" parent:scope];
    SCNNode *ringGlow = [self torusRing:0.43 tube:0.042 at:BMV3(0, -0.795, 0) euler:SCNVector3Zero mat:@"ringGlow" parent:scope];
    ringGlow.castsShadow = NO;

    [self box:BMV3(0.72, 0.30, 0.55) at:BMV3(0, 0.63, 0.02) chamfer:0.08 mat:@"anodized" parent:scope];
    for (NSInteger i = 0; i < 2; i++) {
        SCNNode *eye = [SCNNode node];
        eye.position = BMV3(i == 0 ? -0.22 : 0.22, 0.91, 0.17);
        eye.eulerAngles = BMV3(0.55, 0, i == 0 ? 0.12 : -0.12);
        [scope addChildNode:eye];
        [self cylinderRadius:0.145 height:0.50 at:SCNVector3Zero euler:SCNVector3Zero mat:@"anodized" parent:eye];
        [self torusRing:0.145 tube:0.020 at:BMV3(0, 0.25, 0) euler:SCNVector3Zero mat:@"chrome" parent:eye];
        [self cylinderRadius:0.115 height:0.05 at:BMV3(0, 0.255, 0) euler:SCNVector3Zero mat:@"glassLens" parent:eye];
        [self cylinderRadius:0.135 height:0.10 at:BMV3(0, 0.31, 0) euler:SCNVector3Zero mat:@"rubber" parent:eye];
    }
    for (NSInteger i = 0; i < 2; i++) {
        [self cylinderRadius:0.15 height:0.08 at:BMV3(i == 0 ? -0.51 : 0.51, 0.05, -0.02) euler:BMV3(0, 0, M_PI_2) mat:@"anodized" parent:scope];
        [self torusRing:0.15 tube:0.015 at:BMV3(i == 0 ? -0.56 : 0.56, 0.05, -0.02) euler:BMV3(0, 0, M_PI_2) mat:@"chrome" parent:scope];
    }

    [self box:BMV3(0.36, 0.36, 1.25) at:BMV3(1.30, 5.86, -0.48) chamfer:0.05 mat:@"graphite" parent:root];
    [self rodFrom:BMV3(1.34, 5.95, 0.05) to:BMV3(1.40, 5.70, 0.40) radius:0.075 mat:@"alu" parent:root];
    [self bezierTubeIn:root p0:BMV3(1.80, 5.30, 0.10) p1:BMV3(2.05, 5.45, -0.10) p2:BMV3(1.70, 5.75, -0.45) p3:BMV3(1.30, 5.82, -0.50) radius:0.040 segments:10 mat:@"rubber" ribbed:YES];
}

- (void)buildSpool {
    SCNNode *root = self.scene.rootNode;
    [self box:BMV3(0.30, 0.55, 0.60) at:BMV3(1.15, 6.10, -1.64) chamfer:0.04 mat:@"graphite" parent:root];
    [self cylinderRadius:0.08 height:0.90 at:BMV3(1.15, 6.38, -1.25) euler:BMV3(M_PI_2, 0, 0) mat:@"chrome" parent:root];

    SCNNode *spool = [SCNNode node];
    spool.position = BMV3(1.15, 6.38, -1.25);
    spool.name = @"Spool";
    [root addChildNode:spool];
    self.spoolNode = spool;

    for (NSInteger i = 0; i < 2; i++) {
        [self cylinderRadius:0.62 height:0.07 at:BMV3(0, 0, i == 0 ? -0.30 : 0.30) euler:BMV3(M_PI_2, 0, 0) mat:@"anodized" parent:spool];
        [self torusRing:0.60 tube:0.025 at:BMV3(0, 0, i == 0 ? -0.335 : 0.335) euler:BMV3(M_PI_2, 0, 0) mat:@"alu" parent:spool];
    }
    [self cylinderRadius:0.49 height:0.55 at:SCNVector3Zero euler:BMV3(M_PI_2, 0, 0) mat:@"wire" parent:spool];
    for (NSInteger i = 0; i < 8; i++) {
        [self torusRing:0.495 tube:0.010 at:BMV3(0, 0, -0.245 + i * 0.07) euler:BMV3(M_PI_2, 0, 0) mat:@"aluDark" parent:spool];
    }
    [self cylinderRadius:0.16 height:0.12 at:BMV3(0, 0, 0.35) euler:BMV3(M_PI_2, 0, 0) mat:@"chrome" parent:spool];
    for (NSInteger i = 0; i < 6; i++) {
        CGFloat a = (CGFloat)i / 6.0 * (CGFloat)M_PI * 2.0;
        [self cylinderRadius:0.060 height:0.02 at:BMV3(0.38 * cos(a), 0.38 * sin(a), 0.337) euler:BMV3(M_PI_2, 0, 0) mat:@"graphiteDeep" parent:spool];
    }
    [self torusRing:0.31 tube:0.015 at:BMV3(0, 0, 0.338) euler:BMV3(M_PI_2, 0, 0) mat:@"amberGlow" parent:spool];
}

- (void)buildIlluminators {
    SCNNode *root = self.scene.rootNode;

    [self bezierTubeIn:root p0:BMV3(-3.05, 1.90, -1.30) p1:BMV3(-3.35, 3.35, -0.85) p2:BMV3(-2.45, 4.05, 0.15) p3:BMV3(-1.58, 4.18, 0.62) radius:0.055 segments:18 mat:@"rubber" ribbed:YES];
    [self sphereRadius:0.095 at:BMV3(-3.05, 1.92, -1.30) mat:@"chrome" parent:root];
    [self sphereRadius:0.085 at:BMV3(-2.45, 4.05, 0.15) mat:@"chrome" parent:root];
    [self rodFrom:BMV3(-1.58, 4.18, 0.62) to:BMV3(-1.38, 4.08, 0.62) radius:0.105 mat:@"chrome" parent:root];
    [self rodFrom:BMV3(-1.38, 4.08, 0.62) to:BMV3(-1.15, 3.96, 0.48) radius:0.155 mat:@"anodized" parent:root];
    SCNNode *leftLens = [self sphereRadius:0.125 at:BMV3(-1.13, 3.95, 0.46) mat:@"warmGlow" parent:root];
    leftLens.castsShadow = NO;

    SCNLight *leftLight = [SCNLight light];
    leftLight.type = SCNLightTypeOmni;
    leftLight.color = [NSColor colorWithSRGBRed:1.0 green:0.88 blue:0.68 alpha:1.0];
    leftLight.intensity = 260;
    leftLight.attenuationStartDistance = 0.6;
    leftLight.attenuationEndDistance = 7.0;
    leftLight.castsShadow = NO;
    SCNNode *leftNode = [SCNNode node];
    leftNode.light = leftLight;
    leftNode.position = BMV3(-1.13, 3.95, 0.46);
    [root addChildNode:leftNode];

    [self bezierTubeIn:root p0:BMV3(3.65, 1.30, -2.10) p1:BMV3(3.95, 3.00, -1.55) p2:BMV3(3.30, 4.05, 0.05) p3:BMV3(2.28, 4.30, 0.74) radius:0.055 segments:18 mat:@"rubber" ribbed:YES];
    [self sphereRadius:0.095 at:BMV3(3.65, 1.32, -2.10) mat:@"chrome" parent:root];
    [self sphereRadius:0.085 at:BMV3(3.30, 4.05, 0.05) mat:@"chrome" parent:root];
    [self rodFrom:BMV3(2.28, 4.30, 0.74) to:BMV3(2.10, 4.18, 0.55) radius:0.105 mat:@"chrome" parent:root];
    [self rodFrom:BMV3(2.10, 4.18, 0.55) to:BMV3(2.02, 4.10, 0.40) radius:0.150 mat:@"anodized" parent:root];
    SCNNode *rightLens = [self sphereRadius:0.120 at:BMV3(2.01, 4.09, 0.38) mat:@"warmGlow" parent:root];
    rightLens.castsShadow = NO;

    SCNLight *rightLight = [SCNLight light];
    rightLight.type = SCNLightTypeOmni;
    rightLight.color = [NSColor colorWithSRGBRed:1.0 green:0.86 blue:0.64 alpha:1.0];
    rightLight.intensity = 200;
    rightLight.attenuationStartDistance = 0.6;
    rightLight.attenuationEndDistance = 6.0;
    rightLight.castsShadow = NO;
    SCNNode *rightNode = [SCNNode node];
    rightNode.light = rightLight;
    rightNode.position = BMV3(2.01, 4.09, 0.38);
    [root addChildNode:rightNode];
}

- (void)buildHose {
    SCNNode *root = self.scene.rootNode;
    [self bezierTubeIn:root p0:BMV3(3.55, 0.95, -2.55) p1:BMV3(4.02, 0.35, -1.40) p2:BMV3(2.90, 0.45, -0.90) p3:BMV3(1.90, 1.45, 0.10) radius:0.115 segments:22 mat:@"rubber" ribbed:YES];
    [self sphereRadius:0.17 at:BMV3(3.55, 0.95, -2.55) mat:@"chrome" parent:root];
    [self rodFrom:BMV3(1.90, 1.45, 0.10) to:BMV3(1.72, 1.55, 0.10) radius:0.14 mat:@"chrome" parent:root];
    [self rodFrom:BMV3(3.55, 0.95, -2.55) to:BMV3(3.55, 0.78, -2.58) radius:0.14 mat:@"chrome" parent:root];
}

#pragma mark - Hotspots

- (NSArray<BMHotspotItem *> *)hotspotItems {
    BMSimulationEngine *e = self.engine;
    BMSession *s = e.session;
    if (!s) return @[];
    BMRecipe *r = s.recipe;
    BOOL powered = e.powerOn;
    BOOL locked = e.pllLocked;
    BOOL lamp = e.lampOn;
    CGFloat zMM = (1.0 - e.toolZ) * [BMMachineLimits zTravelMM];
    BOOL second = e.currentOrdinal > 0;
    CGFloat power = second ? r.power2 : r.power1;
    CGFloat force = second ? r.force2 : r.force1;

    NSMutableArray<BMHotspotItem *> *items = [NSMutableArray array];

    BMHotspotItem *head = [[BMHotspotItem alloc] init];
    head.identifier = @"machine.hotspot.bondHead";
    head.title = @"BOND HEAD";
    head.value = [NSString stringWithFormat:@"Z %.2f mm · TOOL %.0f %%", zMM, e.toolLifePct * 100.0];
    head.anchor = BMV3(0.35, 5.40, -0.45);
    head.labelRect = NSMakeRect(20, 84, 172, 44);
    head.rightSide = NO;
    head.accent = [BMTheme amber];
    [items addObject:head];

    BMHotspotItem *tool = [[BMHotspotItem alloc] init];
    tool.identifier = @"machine.hotspot.wedgeTool";
    tool.title = @"WEDGE TOOL";
    tool.value = [NSString stringWithFormat:@"%.0f g · %.2f W · %@", force, power, r.wireMaterial];
    tool.anchor = BMV3(-0.28, 2.84, 0.34);
    tool.labelRect = NSMakeRect(20, 186, 172, 44);
    tool.rightSide = NO;
    tool.accent = [BMTheme cyan];
    [items addObject:tool];

    BMHotspotItem *stage = [[BMHotspotItem alloc] init];
    stage.identifier = @"machine.hotspot.stage";
    stage.title = @"X–Y STAGE";
    stage.value = [NSString stringWithFormat:@"%.0f °C · %.1f inHg", e.stageTempActual, e.vacuumInHg];
    stage.anchor = BMV3(0.15, 2.12, 0.22);
    stage.labelRect = NSMakeRect(20, 262, 172, 44);
    stage.rightSide = NO;
    stage.accent = [BMTheme orange];
    [items addObject:stage];

    BMHotspotItem *spool = [[BMHotspotItem alloc] init];
    spool.identifier = @"machine.hotspot.spool";
    spool.title = @"WIRE SPOOL";
    spool.value = [NSString stringWithFormat:@"%.0f %% · %@ %.0f µm", e.spoolRemainingPct, r.wireMaterial, r.wireDiameterUM];
    spool.anchor = BMV3(1.15, 6.38, -1.25);
    spool.labelRect = NSMakeRect(602, 64, 172, 44);
    spool.rightSide = YES;
    spool.accent = [BMTheme cyan];
    [items addObject:spool];

    BMHotspotItem *tx = [[BMHotspotItem alloc] init];
    tx.identifier = @"machine.hotspot.transducer";
    tx.title = @"TRANSDUCER";
    tx.value = locked ? @"62.5 kHz · PLL LOCKED" : (powered ? @"62.5 kHz · UNLOCKED" : @"62.5 kHz · POWER OFF");
    tx.anchor = BMV3(0.42, 4.52, 0.28);
    tx.labelRect = NSMakeRect(602, 126, 172, 44);
    tx.rightSide = YES;
    tx.accent = locked ? [BMTheme green] : [BMTheme amber];
    [items addObject:tx];

    BMHotspotItem *scope = [[BMHotspotItem alloc] init];
    scope.identifier = @"machine.hotspot.microscope";
    scope.title = @"STEREO MICROSCOPE";
    scope.value = [NSString stringWithFormat:@"90× · %@", lamp ? @"RING LIGHT ON" : @"LIGHT OFF"];
    scope.anchor = BMV3(1.22, 4.20, 0.70);
    scope.labelRect = NSMakeRect(602, 188, 172, 44);
    scope.rightSide = YES;
    scope.accent = [BMTheme violet];
    [items addObject:scope];

    return items;
}

#pragma mark - Bottom cards

static NSString *lockedString(BOOL locked, BOOL powered);

- (void)drawHealthCard:(NSRect)r {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"SUBSYSTEM HEALTH", BMRect(r, 14, 10, 180, 12), [BMTheme textDim]);
    BMSimulationEngine *e = self.engine;
    BMSession *s = e.session;
    BOOL allNominal = e.powerOn && e.faults == BMFaultCodeNone && e.vacuumInHg >= [BMMachineLimits minVacuumInHg] && !e.estop;
    BMDrawPill(allNominal ? @"ALL NOMINAL" : @"ATTENTION", BMRect(r, r.size.width - 94, 9, 80, 17),
               allNominal ? [BMTheme green] : [BMTheme amber], [BMTheme monoFont:6.8 weight:NSFontWeightBold], NO);

    BOOL vacuumOK = e.vacuumOn && e.vacuumInHg >= [BMMachineLimits minVacuumInHg];
    BOOL stable = fabs(e.stageTempActual - e.stageTempSet) <= 2.0;
    BOOL toolOK = e.toolLifePct > 0.3;
    BOOL vision = e.lampOn;
    NSArray<NSString *> *names = @[@"Vacuum system", @"Stage heater", @"Ultrasonic · PLL", @"Wire feed · spool", @"Bond tool", @"Vision · illuminator"];
    NSArray<NSString *> *details = @[
        [NSString stringWithFormat:@"%.1f inHg · pump %@", e.vacuumInHg, e.vacuumOn ? @"on" : @"off"],
        [NSString stringWithFormat:@"%.0f °C actual · %.0f °C set", e.stageTempActual, e.stageTempSet],
        lockedString(e.pllLocked, e.powerOn),
        [NSString stringWithFormat:@"%.0f %% remaining · %@ %.0f µm", e.spoolRemainingPct, s.recipe.wireMaterial, s.recipe.wireDiameterUM],
        [NSString stringWithFormat:@"%.0f %% life · tool T-0418", e.toolLifePct * 100.0],
        vision ? [NSString stringWithFormat:@"Ring light on · %.0f %%", e.lampIntensity * 100.0] : @"Ring light off"
    ];
    NSArray<NSString *> *values = @[
        vacuumOK ? @"GOOD" : @"LOW",
        stable ? @"STABLE" : @"HEATING",
        e.pllLocked ? @"LOCKED" : @"OPEN",
        [NSString stringWithFormat:@"%.0f %%", e.spoolRemainingPct],
        [NSString stringWithFormat:@"%.0f %%", e.toolLifePct * 100.0],
        vision ? @"READY" : @"DARK"
    ];
    NSArray<NSNumber *> *fractions = @[@(MIN(1.0, e.vacuumInHg / 29.9)), @(MIN(1.0, e.stageTempActual / 250.0)),
                                        @(e.pllLocked ? 1.0 : 0.05), @(e.spoolRemainingPct / 100.0),
                                        @(e.toolLifePct), @(vision ? e.lampIntensity : 0.0)];
    NSArray<NSColor *> *colors = @[vacuumOK ? [BMTheme green] : [BMTheme red],
                                    stable ? [BMTheme green] : [BMTheme amber],
                                    e.pllLocked ? [BMTheme green] : [BMTheme textDim],
                                    e.spoolRemainingPct < 15 ? [BMTheme red] : [BMTheme cyan],
                                    toolOK ? [BMTheme green] : [BMTheme amber],
                                    vision ? [BMTheme amber] : [BMTheme textDim]];
    for (NSInteger i = 0; i < 6; i++) {
        CGFloat y = r.origin.y + 34 + i * 35.0;
        NSColor *c = colors[(NSUInteger)i];
        [c setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(r.origin.x + 14, y + 5, 6, 6)] fill];
        BMDrawText(names[(NSUInteger)i], NSMakeRect(r.origin.x + 26, y, 150, 14), [BMTheme textFont:9.8 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
        BMDrawText(details[(NSUInteger)i], NSMakeRect(r.origin.x + 26, y + 14, 190, 11), [BMTheme textFont:8 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft);
        BMDrawText(values[(NSUInteger)i], NSMakeRect(NSMaxX(r) - 82, y, 68, 13), [BMTheme monoFont:8.2 weight:NSFontWeightSemibold], c, NSTextAlignmentRight);
        NSRect track = NSMakeRect(r.origin.x + 26, y + 27, r.size.width - 40, 2.5);
        BMFillRoundedRect(track, 1.25, [[NSColor whiteColor] colorWithAlphaComponent:0.07], nil, 0);
        CGFloat w = track.size.width * fractions[(NSUInteger)i].doubleValue;
        if (w > 1.5) BMFillRoundedRect(NSMakeRect(track.origin.x, track.origin.y, w, 2.5), 1.25, [c colorWithAlphaComponent:0.85], nil, 0);
    }
}

static NSString *lockedString(BOOL locked, BOOL powered) {
    if (!powered) return @"62.5 kHz · power off";
    return locked ? @"62.5 kHz · PLL locked" : @"62.5 kHz · PLL unlocked";
}

- (void)drawCountersCard:(NSRect)r {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"CYCLE COUNTERS", BMRect(r, 14, 10, 160, 12), [BMTheme textDim]);
    BMSimulationEngine *e = self.engine;
    BMSession *s = e.session;
    NSInteger total = s.bonds.count;
    NSInteger good = s.goodBondCount;
    NSInteger marginal = total - good;

    for (NSInteger i = 0; i < 2; i++) {
        NSRect tile = NSMakeRect(r.origin.x + 12 + i * 116.0, r.origin.y + 30, 108, 54);
        BMFillRoundedRect(tile, 8, [[NSColor whiteColor] colorWithAlphaComponent:0.035], [[NSColor whiteColor] colorWithAlphaComponent:0.07], 0.8);
        BMDrawTrackingText(i == 0 ? @"SESSION BONDS" : @"NETS CLOSED", NSMakeRect(tile.origin.x + 9, tile.origin.y + 7, 92, 10),
                           [BMTheme labelFont:6.5], [BMTheme textDim], 0.8, NSTextAlignmentLeft);
        NSString *big = i == 0 ? [NSString stringWithFormat:@"%ld", (long)total]
                               : [NSString stringWithFormat:@"%ld/%ld", (long)s.closedNetCount, (long)s.sample.nets.count];
        BMDrawText(big, NSMakeRect(tile.origin.x + 9, tile.origin.y + 18, 94, 24), [BMTheme monoFont:20 weight:NSFontWeightBold],
                   i == 0 ? [BMTheme text] : [BMTheme cyan], NSTextAlignmentLeft);
        NSString *sub = i == 0 ? [NSString stringWithFormat:@"%ld A · %ld B", (long)good, (long)marginal]
                               : [NSString stringWithFormat:@"%.1f %% yield", s.yieldPercent];
        BMDrawText(sub, NSMakeRect(tile.origin.x + 9, tile.origin.y + 41, 92, 10), [BMTheme textFont:7.8 weight:NSFontWeightMedium],
                   [BMTheme textDim], NSTextAlignmentLeft);
    }

    NSArray<NSString *> *barNames = @[@"SPOOL REMAINING", @"TOOL LIFE"];
    NSArray<NSNumber *> *barVals = @[@(e.spoolRemainingPct / 100.0), @(e.toolLifePct)];
    NSArray<NSString *> *barTexts = @[[NSString stringWithFormat:@"%.0f %%", e.spoolRemainingPct],
                                      [NSString stringWithFormat:@"%.0f %%", e.toolLifePct * 100.0]];
    NSArray<NSColor *> *barColors = @[[BMTheme cyan], e.toolLifePct > 0.3 ? [BMTheme green] : [BMTheme amber]];
    for (NSInteger i = 0; i < 2; i++) {
        CGFloat y = r.origin.y + 94 + i * 26.0;
        BMDrawTrackingText(barNames[(NSUInteger)i], NSMakeRect(r.origin.x + 12, y, 130, 10), [BMTheme labelFont:6.5], [BMTheme textDim], 0.8, NSTextAlignmentLeft);
        BMDrawText(barTexts[(NSUInteger)i], NSMakeRect(NSMaxX(r) - 64, y - 1, 52, 11), [BMTheme monoFont:8 weight:NSFontWeightSemibold],
                   barColors[(NSUInteger)i], NSTextAlignmentRight);
        NSRect track = NSMakeRect(r.origin.x + 12, y + 14, r.size.width - 24, 4);
        BMFillRoundedRect(track, 2, [[NSColor whiteColor] colorWithAlphaComponent:0.07], nil, 0);
        CGFloat w = track.size.width * barVals[(NSUInteger)i].doubleValue;
        if (w > 2) BMFillRoundedRect(NSMakeRect(track.origin.x, track.origin.y, w, 4), 2, barColors[(NSUInteger)i], nil, 0);
    }

    [[[BMTheme hairline] colorWithAlphaComponent:0.5] setFill];
    BMFillRect(BMRect(r, 12, 151, r.size.width - 24, 1));
    BMDrawTrackingText(@"MAINTENANCE", BMRect(r, 14, 160, 120, 10), [BMTheme labelFont:6.5], [BMTheme textDim], 0.9, NSTextAlignmentLeft);
    NSArray<NSString *> *rows = @[@"Next service", @"Last service", @"Machine hours"];
    NSArray<NSString *> *vals = @[@"100,000 bonds / 12 mo", @"14 Aug 2026", @"1,284 h"];
    for (NSInteger i = 0; i < 3; i++) {
        CGFloat y = r.origin.y + 177 + i * 18.0;
        BMDrawText(rows[(NSUInteger)i], NSMakeRect(r.origin.x + 14, y, 90, 12), [BMTheme textFont:8.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft);
        BMDrawText(vals[(NSUInteger)i], NSMakeRect(NSMaxX(r) - 140, y, 126, 12), [BMTheme monoFont:7.8 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentRight);
    }
    [[BMTheme green] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(r.origin.x + 14, r.origin.y + 235, 5, 5)] fill];
    BMDrawText(@"Preventive maintenance on schedule", NSMakeRect(r.origin.x + 25, r.origin.y + 230, r.size.width - 38, 13),
               [BMTheme textFont:8.3 weight:NSFontWeightMedium], [BMTheme green], NSTextAlignmentLeft);
}

- (void)drawPlateCard:(NSRect)r {
    BMDrawGlassCard(r, 10);
    NSRect plate = NSInsetRect(r, 12, 12);
    BMDrawBrushedMetal(plate, 9);
    [[[NSColor blackColor] colorWithAlphaComponent:0.25] setStroke];
    NSBezierPath *inner = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(plate, 5, 5) xRadius:6 yRadius:6];
    inner.lineWidth = 0.8;
    [inner stroke];
    NSArray<NSValue *> *screws = @[[NSValue valueWithRect:NSMakeRect(NSMinX(plate) + 7, NSMinY(plate) + 7, 0, 0)],
                                    [NSValue valueWithRect:NSMakeRect(NSMaxX(plate) - 7, NSMinY(plate) + 7, 0, 0)],
                                    [NSValue valueWithRect:NSMakeRect(NSMinX(plate) + 7, NSMaxY(plate) - 7, 0, 0)],
                                    [NSValue valueWithRect:NSMakeRect(NSMaxX(plate) - 7, NSMaxY(plate) - 7, 0, 0)]];
    for (NSInteger i = 0; i < 4; i++) {
        NSRect sr = screws[(NSUInteger)i].rectValue;
        BMDrawScrew(NSMakePoint(sr.origin.x, sr.origin.y), 4.0, 0.3 + i * 0.7);
    }

    CGFloat x = NSMinX(plate) + 14;
    CGFloat y = NSMinY(plate) + 14;
    BMDrawTrackingText(@"BONDING MACHINE", NSMakeRect(x, y + 4, 160, 10), [BMTheme labelFont:7.2],
                       [[NSColor whiteColor] colorWithAlphaComponent:0.62], 1.1, NSTextAlignmentLeft);
    BMDrawText(@"BM-01", NSMakeRect(x, y + 16, 160, 34), [BMTheme displayFont:29 weight:NSFontWeightBold], [NSColor whiteColor], NSTextAlignmentLeft);
    BMDrawTrackingText(@"ULTRASONIC WEDGE BONDER", NSMakeRect(x, y + 52, 170, 10), [BMTheme labelFont:6.4],
                       [[NSColor whiteColor] colorWithAlphaComponent:0.62], 0.8, NSTextAlignmentLeft);
    [[[NSColor blackColor] colorWithAlphaComponent:0.35] setFill];
    BMFillRect(NSMakeRect(x, y + 70, plate.size.width - 28, 1));
    NSArray<NSString *> *specs = @[@"62.5 kHz · 0–2 W", @"15–150 g · 22–250 °C", @"VACUUM ≥ 20 inHg", @"WIRE 12.7–50.8 µm"];
    for (NSInteger i = 0; i < (NSInteger)specs.count; i++) {
        BMDrawText(specs[(NSUInteger)i], NSMakeRect(x, y + 78 + i * 17, 150, 12), [BMTheme monoFont:7.8 weight:NSFontWeightMedium],
                   [[NSColor whiteColor] colorWithAlphaComponent:0.78], NSTextAlignmentLeft);
    }
    [[[NSColor blackColor] colorWithAlphaComponent:0.35] setFill];
    BMFillRect(NSMakeRect(x, y + 154, plate.size.width - 28, 1));
    BMDrawTrackingText(@"SERIAL BM01-0042", NSMakeRect(x, y + 162, 130, 10), [BMTheme labelFont:6.2],
                       [[NSColor whiteColor] colorWithAlphaComponent:0.62], 0.6, NSTextAlignmentLeft);
    BMDrawTrackingText(@"MFG 2026 · REV C", NSMakeRect(x, y + 174, 130, 10), [BMTheme labelFont:6.2],
                       [[NSColor whiteColor] colorWithAlphaComponent:0.62], 0.6, NSTextAlignmentLeft);

    // Generic CE mark.
    NSPoint ce = NSMakePoint(NSMaxX(plate) - 30, NSMaxY(plate) - 34);
    [[[NSColor whiteColor] colorWithAlphaComponent:0.55] setStroke];
    NSBezierPath *ceCircle = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(ce.x - 11, ce.y - 11, 22, 22)];
    ceCircle.lineWidth = 1.1;
    [ceCircle stroke];
    BMDrawText(@"CE", NSMakeRect(ce.x - 10, ce.y - 6, 20, 12), [BMTheme monoFont:7 weight:NSFontWeightBold],
               [[NSColor whiteColor] colorWithAlphaComponent:0.8], NSTextAlignmentCenter);
    BMDrawText(@"SIMULATION UNIT", NSMakeRect(NSMaxX(plate) - 92, NSMinY(plate) + 14, 78, 10), [BMTheme monoFont:5.8 weight:NSFontWeightMedium],
               [[NSColor whiteColor] colorWithAlphaComponent:0.48], NSTextAlignmentRight);
}

- (void)drawWorkspace {
    if (!self.engine.session) return;
    if (self.viewportFocused) return;
    [self drawHealthCard:NSMakeRect(12, 544, 300, 260)];
    [self drawCountersCard:NSMakeRect(320, 544, 248, 260)];
    [self drawPlateCard:NSMakeRect(576, 544, 232, 260)];
}

@end


