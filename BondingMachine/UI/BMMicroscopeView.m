#import "BMMicroscopeView.h"
#import "BMTheme.h"
#import "BMAccessibility.h"
#import <math.h>

static NSPoint BMVAdd(NSPoint a, NSPoint b) { return NSMakePoint(a.x + b.x, a.y + b.y); }
static NSPoint BMVSub(NSPoint a, NSPoint b) { return NSMakePoint(a.x - b.x, a.y - b.y); }
static NSPoint BMVMul(NSPoint a, CGFloat k) { return NSMakePoint(a.x * k, a.y * k); }
static CGFloat BMVLen(NSPoint a) { return sqrt(a.x * a.x + a.y * a.y); }

@interface BMMicroscopeView ()
@property (nonatomic, assign) CGFloat panX;
@property (nonatomic, assign) CGFloat panY;
@property (nonatomic, assign) CGFloat time;
@property (nonatomic, weak, nullable) BMPad *hoverPad;
@property (nonatomic, assign) NSPoint hoverPoint;
@property (nonatomic, assign) BOOL mouseInside;
@property (nonatomic, assign) BOOL draggingPan;
@property (nonatomic, assign) NSPoint lastDragPoint;
@property (nonatomic, strong, nullable) NSTrackingArea *trackingArea;
@end

@implementation BMMicroscopeView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _zoom = 45.0;
        _focus = 1.0;
        _showHUD = YES;
        _freeformTool = BMFreeformToolSelect;
        self.wantsLayer = YES;
        self.layer.backgroundColor = [BMTheme ink].CGColor;
    }
    return self;
}

- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)isOpaque { return YES; }

- (void)setEngine:(BMSimulationEngine *)engine {
    _engine = engine;
    [self.window invalidateCursorRectsForView:self];
    [self setNeedsDisplay:YES];
}

- (void)setFreeformTool:(BMFreeformTool)freeformTool {
    if (_freeformTool == freeformTool) return;
    _freeformTool = freeformTool;
    if (self.onFreeformToolChange) self.onFreeformToolChange(freeformTool);
    [self.window invalidateCursorRectsForView:self];
    [self setNeedsDisplay:YES];
}

- (void)resetCursorRects {
    [super resetCursorRects];
    NSCursor *cursor = NSCursor.arrowCursor;
    if ([self isFreeformActive]) {
        if (self.freeformTool == BMFreeformToolPlace) cursor = NSCursor.crosshairCursor;
        else if (self.freeformTool == BMFreeformToolRemove) cursor = NSCursor.disappearingItemCursor;
    }
    [self addCursorRect:self.bounds cursor:cursor];
}

- (BOOL)isFreeformActive {
    return self.engine.session.sample != nil && self.engine.session.sample.freeform;
}

- (BOOL)toolbarVisible {
    return self.showHUD && [self isFreeformActive];
}

- (NSRect)freeformToolbarRect {
    NSRect b = self.bounds;
    return NSMakeRect(floor(NSMidX(b) - 141.0), 18.0, 282.0, 36.0);
}

- (NSRect)toolbarRectForTool:(BMFreeformTool)tool {
    NSRect bar = [self freeformToolbarRect];
    CGFloat segW = (NSWidth(bar) - 10.0) / 3.0;
    return NSMakeRect(NSMinX(bar) + 5.0 + (CGFloat)tool * segW, NSMinY(bar) + 5.0, segW, NSHeight(bar) - 10.0);
}

- (void)resetView {
    self.zoom = 45.0;
    self.panX = 0.0;
    self.panY = 0.0;
    [self setNeedsDisplay:YES];
}

- (void)tick:(NSTimeInterval)dt {
    self.time += (CGFloat)dt;
    [self setNeedsDisplay:YES];
}

- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (self.trackingArea) [self removeTrackingArea:self.trackingArea];
    self.trackingArea = [[NSTrackingArea alloc] initWithRect:self.bounds
                                                     options:NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect
                                                       owner:self userInfo:nil];
    [self addTrackingArea:self.trackingArea];
}

#pragma mark - Coordinates

- (CGFloat)baseScale {
    CGFloat w = MAX(100.0, NSWidth(self.bounds));
    CGFloat h = MAX(100.0, NSHeight(self.bounds));
    return MIN((w - 96.0) / 13.2, (h - 104.0) / 9.2);
}

- (CGFloat)scale {
    return [self baseScale] * (self.zoom / 45.0);
}

- (NSPoint)stageCenter {
    return NSMakePoint(NSMidX(self.bounds) + self.panX, NSMidY(self.bounds) + self.panY - 4.0);
}

- (NSPoint)viewPointForMM:(CGPoint)mm {
    NSPoint c = [self stageCenter];
    CGFloat s = [self scale];
    return NSMakePoint(c.x + mm.x * s, c.y + mm.y * s);
}

- (CGPoint)mmForViewPoint:(NSPoint)p {
    NSPoint c = [self stageCenter];
    CGFloat s = [self scale];
    return CGPointMake((p.x - c.x) / s, (p.y - c.y) / s);
}

- (NSRect)rectForPad:(BMPad *)pad {
    NSPoint p = [self viewPointForMM:pad.stagePoint];
    CGFloat s = [self scale];
    CGFloat w = MAX(4.0, pad.widthMM * s);
    CGFloat h = MAX(4.0, pad.heightMM * s);
    return NSMakeRect(p.x - w / 2.0, p.y - h / 2.0, w, h);
}

- (BMPad *)padAtViewPoint:(NSPoint)p {
    BMSample *sample = self.engine.session.sample;
    if (!sample) return nil;
    for (BMNet *net in sample.nets) {
        NSArray<BMPad *> *pads = @[net.chipPad, net.linePad, net.stitchPad];
        for (BMPad *pad in pads) {
            NSRect r = NSInsetRect([self rectForPad:pad], -5, -5);
            if (NSPointInRect(p, r)) return pad;
        }
    }
    return nil;
}

#pragma mark - Mouse

- (void)mouseEntered:(NSEvent *)event {
    self.mouseInside = YES;
    [self setNeedsDisplay:YES];
}
- (void)mouseMoved:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    self.mouseInside = YES;
    self.hoverPoint = p;
    self.hoverPad = [self padAtViewPoint:p];
    [self setNeedsDisplay:YES];
}
- (void)mouseExited:(NSEvent *)event {
    self.mouseInside = NO;
    self.hoverPad = nil;
    [self setNeedsDisplay:YES];
}

- (NSString *)placementIssueAtViewPoint:(NSPoint)viewPoint {
    BMSimulationEngine *engine = self.engine;
    if (!engine) return @"No session";
    return [engine freeformPlacementIssueAtPointMM:[self mmForViewPoint:viewPoint]];
}

- (BOOL)handleFreeformClickAtViewPoint:(NSPoint)viewPoint {
    BMSimulationEngine *engine = self.engine;
    if (!engine || !engine.session.sample.freeform) return NO;
    if (self.freeformTool == BMFreeformToolPlace) {
        CGPoint mm = [self mmForViewPoint:viewPoint];
        NSString *issue = [engine freeformPlacementIssueAtPointMM:mm];
        if (issue.length > 0) {
            if (self.onFreeformMessage) self.onFreeformMessage(issue);
            return NO;
        }
        NSString *label = [engine nextFreeformLabel] ?: @"P1";
        if (![engine addFreeformContactAtPointMM:mm]) return NO;
        if (self.onFreeformMessage) {
            self.onFreeformMessage([NSString stringWithFormat:@"%@ placed · X %+.2f · Y %+.2f mm · hold Space to bond", label, mm.x, mm.y]);
        }
        [self setNeedsDisplay:YES];
        return YES;
    }
    if (self.freeformTool == BMFreeformToolRemove) {
        BMPad *pad = [self padAtViewPoint:viewPoint];
        if (!pad) {
            if (self.onFreeformMessage) self.onFreeformMessage(@"Click a contact pad to remove it");
            return NO;
        }
        NSInteger idx = pad.netIndex;
        NSArray<BMNet *> *nets = engine.session.sample.nets;
        if (idx < 0 || idx >= (NSInteger)nets.count) return NO;
        NSString *label = nets[(NSUInteger)idx].label;
        if (![engine removeFreeformContactAtIndex:idx]) return NO;
        self.hoverPad = nil;
        if (self.onFreeformMessage) self.onFreeformMessage([NSString stringWithFormat:@"%@ removed · switch to Place (P) to add another", label]);
        [self setNeedsDisplay:YES];
        return YES;
    }
    return NO;
}

- (void)mouseDown:(NSEvent *)event {
    [self.window makeFirstResponder:self];
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    if ([self toolbarVisible]) {
        for (NSInteger t = 0; t < 3; t++) {
            if (NSPointInRect(p, [self toolbarRectForTool:(BMFreeformTool)t])) {
                self.freeformTool = (BMFreeformTool)t;
                return;
            }
        }
    }
    BOOL freeformToolActive = [self isFreeformActive] && self.freeformTool != BMFreeformToolSelect;
    if (freeformToolActive) {
        [self handleFreeformClickAtViewPoint:p];
        return;
    }
    if (event.clickCount == 2) {
        [self resetView];
        return;
    }
    BMPad *pad = [self padAtViewPoint:p];
    if (pad && self.engine) {
        [self.engine selectPad:pad];
        return;
    }
    self.draggingPan = YES;
    self.lastDragPoint = p;
}
- (void)mouseDragged:(NSEvent *)event {
    if (!self.draggingPan) return;
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    self.panX += p.x - self.lastDragPoint.x;
    self.panY += p.y - self.lastDragPoint.y;
    self.lastDragPoint = p;
    [self setNeedsDisplay:YES];
}
- (void)mouseUp:(NSEvent *)event {
    self.draggingPan = NO;
}
- (void)scrollWheel:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    CGPoint mm = [self mmForViewPoint:p];
    CGFloat d = event.scrollingDeltaY;
    if (event.hasPreciseScrollingDeltas) d *= 0.12;
    CGFloat nz = [BMMachineLimits clamp:self.zoom + d * 2.2 min:28.0 max:120.0];
    if (fabs(nz - self.zoom) < 0.01) return;
    self.zoom = nz;
    NSPoint after = [self viewPointForMM:mm];
    self.panX += p.x - after.x;
    self.panY += p.y - after.y;
    [self setNeedsDisplay:YES];
}
- (void)magnifyWithEvent:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    CGPoint mm = [self mmForViewPoint:p];
    self.zoom = [BMMachineLimits clamp:self.zoom * (1.0 + event.magnification) min:28.0 max:120.0];
    NSPoint after = [self viewPointForMM:mm];
    self.panX += p.x - after.x;
    self.panY += p.y - after.y;
    [self setNeedsDisplay:YES];
}
- (void)keyDown:(NSEvent *)event {
    unichar c = event.charactersIgnoringModifiers.length ? [event.charactersIgnoringModifiers characterAtIndex:0] : 0;
    if (c == '+' || c == '=') { self.zoom = MIN(120.0, self.zoom + 5.0); [self setNeedsDisplay:YES]; }
    else if (c == '-' || c == '_') { self.zoom = MAX(28.0, self.zoom - 5.0); [self setNeedsDisplay:YES]; }
    else if (c == '0') { [self resetView]; }
    else { [super keyDown:event]; }
}

#pragma mark - Accessibility

- (BOOL)isAccessibilityElement { return NO; }

- (NSArray *)accessibilityChildren {
    NSMutableArray *children = [NSMutableArray array];
    BMSimulationEngine *engine = self.engine;
    BMSession *session = engine.session;
    BMSample *sample = session.sample;
    NSRect b = self.bounds;
    if (!engine || !session || !sample) {
        [children addObject:BMMakeAXStaticText(@"NO SAMPLE LOADED", @"microscope.empty", BMScreenRectFromViewRect(self, NSMakeRect(0, NSMidY(b) - 22, NSWidth(b), 50)))];
        return BMAccessibilityCacheChildren(self, children);
    }
    if (self.showHUD) {
        NSRect cam = NSMakeRect(16, NSMaxY(b) - 68, 196, 52);
        BMAccessibilityElement *camEl = BMMakeAXStaticTextLabeled(@"CAM 1 · LIVE", [NSString stringWithFormat:@"%.0f× · 0.42 NA · RING LIGHT %@", self.zoom, engine.lampOn ? @"ON" : @"OFF"], @"microscope.camera", BMScreenRectFromViewRect(self, cam));
        [children addObject:camEl];
        [children addObject:BMMakeAXStaticTextLabeled(@"Sample", [NSString stringWithFormat:@"%@ · %@", sample.identifier, sample.lot], @"microscope.sampleInfo", BMScreenRectFromViewRect(self, NSMakeRect(NSMaxX(b) - 250, NSMaxY(b) - 68, 234, 52)))];
        BMRecipe *recipe = session.recipe;
        [children addObject:BMMakeAXStaticTextLabeled(@"Recipe", [NSString stringWithFormat:@"%@ · %@", recipe.identifier, [recipe wireDescription]], @"microscope.recipeInfo", BMScreenRectFromViewRect(self, NSMakeRect(NSMaxX(b) - 250, NSMaxY(b) - 40, 234, 26)))];
        [children addObject:BMMakeAXStaticTextLabeled(@"Stage", [NSString stringWithFormat:@"STAGE %.0f °C · VAC %.1f inHg", engine.stageTempActual, engine.vacuumInHg], @"microscope.stageInfo", BMScreenRectFromViewRect(self, NSMakeRect(NSMaxX(b) - 250, NSMaxY(b) - 28, 234, 18)))];
        [children addObject:BMMakeAXStaticTextLabeled(@"Magnification", [NSString stringWithFormat:@"%.0f×", self.zoom], @"microscope.magnification", BMScreenRectFromViewRect(self, NSMakeRect(16, 14, 120, 42)))];
        [children addObject:BMMakeAXStaticTextLabeled(@"Tool position", [NSString stringWithFormat:@"X %+.2f  Y %+.2f mm", engine.toolPointMM.x, engine.toolPointMM.y], @"microscope.toolPosition", BMScreenRectFromViewRect(self, NSMakeRect(NSMaxX(b) - 206, 14, 190, 42)))];
    }

    if ([self toolbarVisible]) {
        NSArray<NSString *> *titles = @[@"Select", @"Place", @"Remove"];
        NSArray<NSString *> *ids = @[@"microscope.tool.select", @"microscope.tool.place", @"microscope.tool.remove"];
        for (NSInteger t = 0; t < 3; t++) {
            BMAccessibilityElement *el = BMMakeAXButton(titles[(NSUInteger)t], ids[(NSUInteger)t], BMScreenRectFromViewRect(self, [self toolbarRectForTool:(BMFreeformTool)t]), ^BOOL{
                self.freeformTool = (BMFreeformTool)t;
                return YES;
            });
            el.bmValue = (self.freeformTool == (BMFreeformTool)t) ? @"Selected" : @"Not selected";
            [children addObject:el];
        }
        NSRect bar = [self freeformToolbarRect];
        NSRect pill = NSMakeRect(NSMidX(bar) - 64, NSMaxY(bar) + 6.0, 128, 17);
        [children addObject:BMMakeAXStaticText([NSString stringWithFormat:@"%ld / %ld CONTACTS", (long)sample.nets.count, (long)[BMMachineLimits maxFreeformContacts]], @"microscope.contactCount", BMScreenRectFromViewRect(self, pill))];
    }

    if (engine.bonding) {
        BMNet *net = [engine currentNet];
        NSInteger set = [engine currentParameterSet];
        BMRecipe *r = session.recipe;
        CGFloat p = (set == 2) ? r.power2 : r.power1;
        CGFloat t = (set == 2) ? r.time2 : r.time1;
        CGFloat f = (set == 2) ? r.force2 : r.force1;
        NSString *phase = engine.severPull > 0.0 ? @"PULL-BACK" : (engine.ultrasonicOn ? @"ULTRASONIC ON" : (engine.toolZ > 0.05 ? (engine.bondElapsed < 0.18 ? @"DESCENDING" : @"RETRACTING") : @"CONTACT"));
        NSString *status = [NSString stringWithFormat:@"%@ · %@ · %.2f W · %.0f ms · %.0f g", phase, net.label ?: @"", p, t, f];
        [children addObject:BMMakeAXStaticText(status, @"microscope.bondStatus", BMScreenRectFromViewRect(self, NSMakeRect(NSMidX(b) - 156, NSMaxY(b) - 86, 312, 62)))];
    } else if (engine.state == BMMachineStateFault || engine.state == BMMachineStateEmergencyStop) {
        NSString *banner = engine.state == BMMachineStateEmergencyStop ? @"EMERGENCY STOP" : @"BOND FAULT";
        [children addObject:BMMakeAXStaticText([NSString stringWithFormat:@"%@ · %@", banner, engine.hintMessage ?: @""], @"microscope.faultBanner", BMScreenRectFromViewRect(self, NSMakeRect(NSMidX(b) - 170, NSMaxY(b) - 84, 340, 42)))];
    }

    // Clickable pads (chip, line, stitch) for each net / freeform contact.
    NSArray<BMNet *> *nets = sample.nets;
    for (NSInteger i = 0; i < (NSInteger)nets.count; i++) {
        BMNet *net = nets[(NSUInteger)i];
        NSArray<BMPad *> *pads = @[net.chipPad, net.linePad, net.stitchPad];
        NSArray<NSString *> *kinds = @[@"chip", @"line", @"stitch"];
        for (NSInteger k = 0; k < 3; k++) {
            BMPad *pad = pads[(NSUInteger)k];
            if (!pad) continue;
            NSRect pr = [self rectForPad:pad];
            if (!NSIntersectsRect(pr, b)) continue;
            BOOL selected = (i == engine.selectedNetIndex);
            NSString *label = [NSString stringWithFormat:@"%@ %@ pad", net.label, kinds[(NSUInteger)k]];
            BMPad *capturedPad = pad;
            BMAccessibilityElement *el = BMMakeAXButton(label, [NSString stringWithFormat:@"microscope.pad.%ld.%@", (long)i, kinds[(NSUInteger)k]], BMScreenRectFromViewRect(self, NSInsetRect(pr, -3, -3)), ^BOOL{
                if (!self.engine) return NO;
                [self.engine selectPad:capturedPad];
                return YES;
            });
            NSMutableString *val = [NSMutableString stringWithString:net.closed ? @"Closed" : @"Open"];
            if (selected) [val appendString:@" · Selected"];
            el.bmValue = val;
            [children addObject:el];
        }
    }
    return BMAccessibilityCacheChildren(self, children);
}

- (id)accessibilityHitTest:(NSPoint)point {
    id hit = BMAccessibilityVirtualHitTest(self, point);
    if (hit) return hit;
    return [super accessibilityHitTest:point];
}

#pragma mark - Drawing

- (NSColor *)metalColorForPad:(BMPad *)pad {
    if ([pad.metal isEqualToString:@"Au"]) return [BMTheme gold];
    if ([pad.metal isEqualToString:@"Al"]) return [BMTheme aluminium];
    if ([pad.metal isEqualToString:@"Nb"] || [pad.metal isEqualToString:@"NbTiN"]) return [BMTheme colorWithHex:@"A8B4C6"];
    return [BMTheme aluminium];
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMFillGradient(b, @[[BMTheme colorWithHex:@"0C1016"], [BMTheme colorWithHex:@"05070A"]], -90);
    BMDrawGlow(NSMakePoint(NSMidX(b), NSMidY(b)), MAX(NSWidth(b), NSHeight(b)) * 0.62, [BMTheme colorWithHex:@"2A3442"], 0.45);

    BMSimulationEngine *engine = self.engine;
    if (!engine || !engine.session || !engine.session.sample) {
        BMDrawText(@"NO SAMPLE LOADED", NSMakeRect(0, NSMidY(b) + 6, NSWidth(b), 26), [BMTheme displayFont:17 weight:NSFontWeightSemibold], [BMTheme textDim], NSTextAlignmentCenter);
        BMDrawText(@"Power on, then load a die from the sample rail.", NSMakeRect(0, NSMidY(b) - 22, NSWidth(b), 18), [BMTheme textFont:12 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentCenter);
        return;
    }

    BMSample *sample = engine.session.sample;
    CGFloat s = [self scale];
    NSPoint c = [self stageCenter];
    BOOL loaded = engine.sampleLoaded;

    [self drawStageAtCenter:c scale:s engine:engine sample:sample];
    [self drawCarrierAtCenter:c scale:s sample:sample engine:engine];
    [self drawDieAtCenter:c scale:s sample:sample];
    if (loaded) {
        [self drawBondsWithEngine:engine sample:sample scale:s center:c];
    }
    // The wedge tool stays on the stage even when no die is clamped, so the
    // needle is visible after unloading and in a fresh powered-on session.
    [self drawToolWithEngine:engine scale:s center:c];
    [self drawSeverEffectsWithEngine:engine scale:s];
    [self drawIlluminationAndVignetteWithEngine:engine];

    if (self.showHUD) {
        [self drawReticle];
        [self drawHUDWithEngine:engine sample:sample];
        [self drawBondOverlayWithEngine:engine];
        if ([self isFreeformActive]) [self drawFreeformToolbarWithEngine:engine sample:sample];
    }
    if ([self isFreeformActive] && self.showHUD && self.freeformTool == BMFreeformToolPlace && self.mouseInside) {
        [self drawPlacementGhostWithEngine:engine sample:sample];
    }
    if (self.hoverPad && self.freeformTool != BMFreeformToolPlace) {
        [self drawHoverForPad:self.hoverPad atPoint:self.hoverPoint];
    }
}

- (void)drawStageAtCenter:(NSPoint)c scale:(CGFloat)s engine:(BMSimulationEngine *)engine sample:(BMSample *)sample {
    NSRect platen = NSMakeRect(c.x - 6.65 * s, c.y - 4.65 * s, 13.3 * s, 9.3 * s);
    BMDrawBrushedMetal(platen, 16.0);
    NSRect recess = NSInsetRect(platen, 0.22 * s, 0.22 * s);
    BMFillRoundedRect(recess, 12.0, [[BMTheme colorWithHex:@"0A0D11"] colorWithAlphaComponent:0.62], [[NSColor whiteColor] colorWithAlphaComponent:0.06], 1.0);

    if (engine.heaterOn && engine.stageTempActual > 45.0) {
        CGFloat heat = [BMMachineLimits clamp:(engine.stageTempActual - 45.0) / 180.0 min:0.0 max:1.0];
        BMDrawGlow(NSMakePoint(NSMinX(platen) + 10, NSMidY(platen)), 150, [BMTheme amberDeep], 0.10 + 0.10 * heat);
        BMDrawGlow(NSMakePoint(NSMaxX(platen) - 10, NSMidY(platen)), 150, [BMTheme amberDeep], 0.10 + 0.10 * heat);
    }

    // Screws
    CGFloat sx = 6.34 * s, sy = 4.34 * s;
    BMDrawScrew(NSMakePoint(c.x - sx, c.y - sy), MAX(3.5, 0.13 * s), 25);
    BMDrawScrew(NSMakePoint(c.x + sx, c.y - sy), MAX(3.5, 0.13 * s), -40);
    BMDrawScrew(NSMakePoint(c.x - sx, c.y + sy), MAX(3.5, 0.13 * s), 70);
    BMDrawScrew(NSMakePoint(c.x + sx, c.y + sy), MAX(3.5, 0.13 * s), 10);

    // Vacuum ports
    for (NSInteger i = 0; i < 4; i++) {
        CGFloat x = (i % 2 == 0 ? -1 : 1) * 5.55 * s;
        CGFloat y = (i / 2 == 0 ? -1 : 1) * 3.55 * s;
        NSRect hole = NSMakeRect(c.x + x - 0.07 * s, c.y + y - 0.07 * s, 0.14 * s, 0.14 * s);
        BMFillRoundedRect(hole, 0.07 * s, [BMTheme colorWithHex:@"05070A"], [[NSColor whiteColor] colorWithAlphaComponent:0.12], 1.0);
    }

    // Platen edge label
    BMDrawTrackingText(@"VACUUM PLATEN · 6 × 8.5 IN", NSMakeRect(NSMinX(platen) + 14, NSMinY(platen) + 4, 240, 12), [BMTheme labelFont:8], [[BMTheme textDim] colorWithAlphaComponent:0.55], 0.9, NSTextAlignmentLeft);
}

- (void)drawCarrierAtCenter:(NSPoint)c scale:(CGFloat)s sample:(BMSample *)sample engine:(BMSimulationEngine *)engine {
    CGFloat cw = 11.6, ch = 7.6;
    NSRect carrier = NSMakeRect(c.x - cw / 2 * s, c.y - ch / 2 * s, cw * s, ch * s);
    // Drop shadow under the carrier
    BMFillRoundedRect(NSMakeRect(NSMinX(carrier) - 4.0, NSMinY(carrier) - 6.0, NSWidth(carrier) + 8.0, NSHeight(carrier) + 8.0), 0.20 * s,
                      [[NSColor blackColor] colorWithAlphaComponent:0.38], nil, 0);
    NSBezierPath *cp = [NSBezierPath bezierPathWithRoundedRect:carrier xRadius:0.16 * s yRadius:0.16 * s];
    NSGradient *pcbGrad = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"164237"], [BMTheme colorWithHex:@"0B211C"], [BMTheme colorWithHex:@"061310"]]];
    [pcbGrad drawInBezierPath:cp angle:-35];

    // Solder-mask texture, gloss sweep and edge bevel
    [NSGraphicsContext saveGraphicsState];
    [cp addClip];
    for (CGFloat y = NSMinY(carrier); y < NSMaxY(carrier); y += 5.0) {
        [[[NSColor whiteColor] colorWithAlphaComponent:0.018] setFill];
        BMFillRect(NSMakeRect(NSMinX(carrier), y, NSWidth(carrier), 1.0));
    }
    for (CGFloat x = NSMinX(carrier); x < NSMaxX(carrier); x += 5.0) {
        [[[NSColor blackColor] colorWithAlphaComponent:0.05] setFill];
        BMFillRect(NSMakeRect(x, NSMinY(carrier), 1.0, NSHeight(carrier)));
    }
    // Diagonal gloss sweep
    NSBezierPath *gloss = [NSBezierPath bezierPath];
    [gloss moveToPoint:NSMakePoint(NSMinX(carrier) + 0.08 * cw * s, NSMinY(carrier))];
    [gloss lineToPoint:NSMakePoint(NSMinX(carrier) + 0.42 * cw * s, NSMinY(carrier))];
    [gloss lineToPoint:NSMakePoint(NSMinX(carrier) + 0.86 * cw * s, NSMaxY(carrier))];
    [gloss lineToPoint:NSMakePoint(NSMinX(carrier) + 0.60 * cw * s, NSMaxY(carrier))];
    [gloss closePath];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.05] setFill];
    [gloss fill];
    NSBezierPath *gloss2 = [NSBezierPath bezierPath];
    [gloss2 moveToPoint:NSMakePoint(NSMinX(carrier) + 0.47 * cw * s, NSMinY(carrier))];
    [gloss2 lineToPoint:NSMakePoint(NSMinX(carrier) + 0.51 * cw * s, NSMinY(carrier))];
    [gloss2 lineToPoint:NSMakePoint(NSMinX(carrier) + 0.95 * cw * s, NSMaxY(carrier))];
    [gloss2 lineToPoint:NSMakePoint(NSMinX(carrier) + 0.88 * cw * s, NSMaxY(carrier))];
    [gloss2 closePath];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.035] setFill];
    [gloss2 fill];
    // Inner edge lighting
    NSBezierPath *bevel = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(carrier, 1.5, 1.5) xRadius:0.15 * s yRadius:0.15 * s];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.10] setStroke];
    bevel.lineWidth = 1.0;
    [bevel stroke];
    [NSGraphicsContext restoreGraphicsState];
    [[[BMTheme gold] colorWithAlphaComponent:0.30] setStroke];
    cp.lineWidth = 1.2;
    [cp stroke];

    // Traces and edge launches
    for (BMNet *net in sample.nets) {
        BOOL left = net.linePad.stagePoint.x < 0;
        CGFloat sign = left ? -1.0 : 1.0;
        NSPoint padP = [self viewPointForMM:net.linePad.stagePoint];
        NSPoint edge = NSMakePoint(c.x + sign * (cw / 2 - 0.28) * s, padP.y);

        // Ground guard trace
        NSBezierPath *guard = [NSBezierPath bezierPath];
        [guard moveToPoint:NSMakePoint(padP.x, padP.y + 0.13 * s)];
        [guard lineToPoint:NSMakePoint(edge.x - sign * 0.1 * s, edge.y + 0.13 * s)];
        [[[BMTheme gold] colorWithAlphaComponent:0.15] setStroke];
        guard.lineWidth = MAX(2.0, 0.05 * s);
        [guard stroke];

        // Signal trace with dark relief outline
        NSBezierPath *tr = [NSBezierPath bezierPath];
        [tr moveToPoint:padP];
        [tr lineToPoint:edge];
        tr.lineCapStyle = NSLineCapStyleRound;
        NSBezierPath *trOutline = [tr copy];
        [[[NSColor blackColor] colorWithAlphaComponent:0.42] setStroke];
        trOutline.lineWidth = MAX(1.4, 0.085 * s) + 2.2;
        [trOutline stroke];
        [[[BMTheme gold] colorWithAlphaComponent:0.80] setStroke];
        tr.lineWidth = MAX(1.4, 0.085 * s);
        [tr stroke];
        NSBezierPath *hi = [NSBezierPath bezierPath];
        [hi moveToPoint:NSMakePoint(padP.x, padP.y + 0.02 * s)];
        [hi lineToPoint:NSMakePoint(edge.x, edge.y + 0.02 * s)];
        [[[NSColor whiteColor] colorWithAlphaComponent:0.26] setStroke];
        hi.lineWidth = 0.7;
        [hi stroke];

        // Edge launch pad
        NSRect launch = NSMakeRect(edge.x - (left ? 0.0 : 0.22 * s), edge.y - 0.19 * s, 0.22 * s, 0.38 * s);
        BMFillRoundedRect(NSOffsetRect(launch, 1.0, -1.5), 2.0, [[NSColor blackColor] colorWithAlphaComponent:0.45], nil, 0);
        NSGradient *lg = [[NSGradient alloc] initWithColors:@[[[BMTheme gold] colorWithAlphaComponent:0.98], [BMTheme colorWithHex:@"9A7A32"]]];
        [lg drawInBezierPath:[NSBezierPath bezierPathWithRoundedRect:launch xRadius:2 yRadius:2] angle:-90];
        [[[NSColor whiteColor] colorWithAlphaComponent:0.38] setStroke];
        NSBezierPath *le = [NSBezierPath bezierPathWithRoundedRect:launch xRadius:2 yRadius:2];
        le.lineWidth = 0.8;
        [le stroke];
    }

    // Decorative vias along top and bottom
    for (NSInteger i = 0; i < 14; i++) {
        CGFloat x = c.x - 5.2 * s + (CGFloat)i * 0.8 * s;
        for (NSInteger row = 0; row < 2; row++) {
            CGFloat y = c.y + (row == 0 ? -3.52 : 3.52) * s;
            NSRect via = NSMakeRect(x - 0.045 * s, y - 0.045 * s, 0.09 * s, 0.09 * s);
            [[[BMTheme gold] colorWithAlphaComponent:0.55] setFill];
            [[NSBezierPath bezierPathWithOvalInRect:via] fill];
            [[[NSColor blackColor] colorWithAlphaComponent:0.7] setFill];
            [[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(via, 1.2, 1.2)] fill];
        }
    }

    // Mounting holes
    for (NSInteger i = 0; i < 4; i++) {
        CGFloat x = (i % 2 == 0 ? -1 : 1) * 5.28 * s;
        CGFloat y = (i / 2 == 0 ? -1 : 1) * 3.30 * s;
        NSPoint hc = NSMakePoint(c.x + x, c.y + y);
        NSRect ring = NSMakeRect(hc.x - 0.16 * s, hc.y - 0.16 * s, 0.32 * s, 0.32 * s);
        [[[BMTheme gold] colorWithAlphaComponent:0.65] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:ring] fill];
        [[BMTheme colorWithHex:@"05070A"] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(ring, 0.055 * s, 0.055 * s)] fill];
    }

    // Fiducials
    for (NSInteger i = 0; i < 2; i++) {
        CGFloat x = (i == 0 ? -1 : 1) * 5.0 * s;
        CGFloat y = 2.95 * s;
        NSPoint fp = NSMakePoint(c.x + x, c.y + y);
        [[[BMTheme gold] colorWithAlphaComponent:0.6] setStroke];
        NSBezierPath *f = [NSBezierPath bezierPath];
        [f moveToPoint:NSMakePoint(fp.x - 4, fp.y)]; [f lineToPoint:NSMakePoint(fp.x + 4, fp.y)];
        [f moveToPoint:NSMakePoint(fp.x, fp.y - 4)]; [f lineToPoint:NSMakePoint(fp.x, fp.y + 4)];
        f.lineWidth = 1.0;
        [f stroke];
    }

    // Silkscreen
    NSFont *sf = [BMTheme monoFont:MAX(7.0, MIN(10.0, 0.12 * s)) weight:NSFontWeightMedium];
    BMDrawTrackingText(sample.identifier, NSMakeRect(NSMinX(carrier) + 12, NSMaxY(carrier) - 19, 160, 14), sf, [[NSColor whiteColor] colorWithAlphaComponent:0.62], 1.2, NSTextAlignmentLeft);
    BMDrawText([NSString stringWithFormat:@"LOT %@", sample.lot], NSMakeRect(NSMaxX(carrier) - 170, NSMinY(carrier) + 6, 158, 13), [BMTheme monoFont:8 weight:NSFontWeightMedium], [[NSColor whiteColor] colorWithAlphaComponent:0.42], NSTextAlignmentRight);
}

- (void)drawDieAtCenter:(NSPoint)c scale:(CGFloat)s sample:(BMSample *)sample {
    CGFloat dw = sample.dieWidthMM, dh = sample.dieHeightMM;
    NSRect die = NSMakeRect(c.x - dw / 2 * s, c.y - dh / 2 * s, dw * s, dh * s);
    CGFloat thick = MAX(3.0, MIN(8.0, 0.11 * s));

    // Die-attach fillet on the carrier
    NSRect filletRect = NSInsetRect(die, -5.0, -5.0);
    BMFillRoundedRect(NSOffsetRect(filletRect, 1.0, -2.0), 7.0, [[NSColor blackColor] colorWithAlphaComponent:0.42], nil, 0);
    NSGradient *filletGrad = [[NSGradient alloc] initWithColors:@[[[NSColor whiteColor] colorWithAlphaComponent:0.26],
                                                                  [[BMTheme aluminiumDark] colorWithAlphaComponent:0.38],
                                                                  [[NSColor blackColor] colorWithAlphaComponent:0.30]]];
    [filletGrad drawInBezierPath:[NSBezierPath bezierPathWithRoundedRect:filletRect xRadius:7.0 yRadius:7.0] angle:-45];

    // Die side walls (thickness) along the bottom and right edges
    NSBezierPath *wall = [NSBezierPath bezierPath];
    [wall moveToPoint:NSMakePoint(NSMinX(die) + 3.0, NSMinY(die))];
    [wall lineToPoint:NSMakePoint(NSMaxX(die), NSMinY(die))];
    [wall lineToPoint:NSMakePoint(NSMaxX(die) + thick * 0.55, NSMinY(die) - thick)];
    [wall lineToPoint:NSMakePoint(NSMinX(die) + 3.0 + thick * 0.55, NSMinY(die) - thick)];
    [wall closePath];
    NSGradient *wallGrad = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"1A2134"], [BMTheme colorWithHex:@"07090E"]]];
    [wallGrad drawInBezierPath:wall angle:-90];
    NSBezierPath *wallR = [NSBezierPath bezierPath];
    [wallR moveToPoint:NSMakePoint(NSMaxX(die), NSMinY(die))];
    [wallR lineToPoint:NSMakePoint(NSMaxX(die), NSMaxY(die) - 2.0)];
    [wallR lineToPoint:NSMakePoint(NSMaxX(die) + thick * 0.55, NSMaxY(die) - 2.0 - thick)];
    [wallR lineToPoint:NSMakePoint(NSMaxX(die) + thick * 0.55, NSMinY(die) - thick)];
    [wallR closePath];
    NSGradient *wallGradR = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"2C3752"], [BMTheme colorWithHex:@"0C111C"]]];
    [wallGradR drawInBezierPath:wallR angle:0];
    [[[NSColor blackColor] colorWithAlphaComponent:0.55] setStroke];
    wall.lineWidth = 0.8;
    [wall stroke];
    wallR.lineWidth = 0.8;
    [wallR stroke];

    NSRect shadow = NSOffsetRect(die, 3.0, -4.0);
    BMFillRoundedRect(shadow, 4.0, [[NSColor blackColor] colorWithAlphaComponent:0.55], nil, 0);

    NSBezierPath *dp = [NSBezierPath bezierPathWithRoundedRect:die xRadius:4.0 yRadius:4.0];
    NSGradient *sg = [[NSGradient alloc] initWithColors:@[[BMTheme siliconA], [BMTheme colorWithHex:@"3A3B63"], [BMTheme siliconB], [BMTheme colorWithHex:@"2B3B57"]]];
    [sg drawInBezierPath:dp angle:32];

    [NSGraphicsContext saveGraphicsState];
    [dp addClip];
    // Iridescent sheen
    NSGradient *sheen = [[NSGradient alloc] initWithColors:@[[[BMTheme cyan] colorWithAlphaComponent:0.10], [[NSColor clearColor] colorWithAlphaComponent:0.0], [[BMTheme violet] colorWithAlphaComponent:0.12]]];
    [sheen drawInRect:die angle:20];
    // Fine grid texture
    for (CGFloat x = NSMinX(die); x < NSMaxX(die); x += MAX(4.0, 0.12 * s)) {
        [[[NSColor whiteColor] colorWithAlphaComponent:0.018] setFill];
        BMFillRect(NSMakeRect(x, NSMinY(die), 1.0, NSHeight(die)));
    }
    for (CGFloat y = NSMinY(die); y < NSMaxY(die); y += MAX(4.0, 0.12 * s)) {
        [[[NSColor whiteColor] colorWithAlphaComponent:0.018] setFill];
        BMFillRect(NSMakeRect(NSMinX(die), y, NSWidth(die), 1.0));
    }
    // Micro-scratches from handling and wafer probing (deterministic)
    uint32_t seed = 0x5C7A7C4Bu;
    for (NSInteger i = 0; i < 18; i++) {
        seed = seed * 1664525u + 1013904223u;
        CGFloat x0 = NSMinX(die) + (CGFloat)((seed >> 8) & 0xFFFF) / 65535.0 * NSWidth(die);
        seed = seed * 1664525u + 1013904223u;
        CGFloat y0 = NSMinY(die) + (CGFloat)((seed >> 8) & 0xFFFF) / 65535.0 * NSHeight(die);
        seed = seed * 1664525u + 1013904223u;
        CGFloat ang = (CGFloat)((seed >> 8) & 0xFF) / 255.0 * M_PI;
        seed = seed * 1664525u + 1013904223u;
        CGFloat len = (0.18 + (CGFloat)((seed >> 8) & 0xFF) / 255.0 * 0.55) * s;
        NSBezierPath *scr = [NSBezierPath bezierPath];
        [scr moveToPoint:NSMakePoint(x0, y0)];
        [scr lineToPoint:NSMakePoint(x0 + cos(ang) * len, y0 + sin(ang) * len * 0.45)];
        [[[NSColor whiteColor] colorWithAlphaComponent:0.028 + 0.024 * ((i % 3) / 2.0)] setStroke];
        scr.lineWidth = (i % 4 == 0) ? 1.0 : 0.6;
        [scr stroke];
    }
    // Diagonal specular
    NSBezierPath *spec = [NSBezierPath bezierPath];
    [spec moveToPoint:NSMakePoint(NSMinX(die), NSMaxY(die) - 0.3 * dh * s)];
    [spec lineToPoint:NSMakePoint(NSMinX(die) + 0.55 * dw * s, NSMaxY(die))];
    [spec lineToPoint:NSMakePoint(NSMinX(die) + 0.85 * dw * s, NSMaxY(die))];
    [spec lineToPoint:NSMakePoint(NSMinX(die) + 0.18 * dw * s, NSMinY(die))];
    [spec lineToPoint:NSMakePoint(NSMinX(die), NSMinY(die))];
    [spec closePath];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.045] setFill];
    [spec fill];
    // Bevel highlight along the top-left inside edge
    NSBezierPath *bev = [NSBezierPath bezierPath];
    [bev moveToPoint:NSMakePoint(NSMinX(die) + 2.0, NSMinY(die) + 4.0)];
    [bev lineToPoint:NSMakePoint(NSMinX(die) + 2.0, NSMaxY(die) - 4.0)];
    [bev lineToPoint:NSMakePoint(NSMaxX(die) - 4.0, NSMaxY(die) - 2.0)];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.30] setStroke];
    bev.lineWidth = 1.2;
    [bev stroke];
    [NSGraphicsContext restoreGraphicsState];

    // Dicing street + edge
    [[[NSColor whiteColor] colorWithAlphaComponent:0.32] setStroke];
    dp.lineWidth = 1.2;
    [dp stroke];
    NSRect inner = NSInsetRect(die, 0.09 * s, 0.09 * s);
    [[[BMTheme colorWithHex:@"0A0C10"] colorWithAlphaComponent:0.65] setStroke];
    NSBezierPath *ip = [NSBezierPath bezierPathWithRect:inner];
    ip.lineWidth = 1.0;
    [ip stroke];
    // Shaded bottom-right bevel
    NSBezierPath *bshade = [NSBezierPath bezierPath];
    [bshade moveToPoint:NSMakePoint(NSMinX(die) + 3.0, NSMinY(die) + 1.5)];
    [bshade lineToPoint:NSMakePoint(NSMaxX(die) - 1.5, NSMinY(die) + 1.5)];
    [bshade lineToPoint:NSMakePoint(NSMaxX(die) - 1.5, NSMaxY(die) - 4.0)];
    [[[NSColor blackColor] colorWithAlphaComponent:0.32] setStroke];
    bshade.lineWidth = 1.6;
    [bshade stroke];

    // Alignment crosses in corners
    for (NSInteger i = 0; i < 4; i++) {
        CGFloat x = (i % 2 == 0 ? NSMinX(die) + 0.22 * s : NSMaxX(die) - 0.22 * s);
        CGFloat y = (i / 2 == 0 ? NSMinY(die) + 0.22 * s : NSMaxY(die) - 0.22 * s);
        NSBezierPath *cr = [NSBezierPath bezierPath];
        [cr moveToPoint:NSMakePoint(x - 5, y)]; [cr lineToPoint:NSMakePoint(x + 5, y)];
        [cr moveToPoint:NSMakePoint(x, y - 5)]; [cr lineToPoint:NSMakePoint(x, y + 5)];
        [[[NSColor whiteColor] colorWithAlphaComponent:0.32] setStroke];
        cr.lineWidth = 1.0;
        [cr stroke];
    }

    [self drawStructuresInDie:die sample:sample scale:s];

    // Die ID
    NSFont *idf = [BMTheme monoFont:MAX(8.0, MIN(12.0, 0.13 * s)) weight:NSFontWeightSemibold];
    BMDrawTrackingText(sample.identifier, NSMakeRect(NSMinX(die) + 0.28 * s, NSMaxY(die) - 0.33 * s, 140, 16), idf, [[NSColor whiteColor] colorWithAlphaComponent:0.72], 1.2, NSTextAlignmentLeft);
    BMDrawText(@"DIE 07", NSMakeRect(NSMaxX(die) - 100, NSMaxY(die) - 0.30 * s, 80, 13), [BMTheme monoFont:8 weight:NSFontWeightMedium], [[NSColor whiteColor] colorWithAlphaComponent:0.4], NSTextAlignmentRight);
}

- (void)drawMeanderFrom:(NSPoint)start to:(NSPoint)end amplitude:(CGFloat)amp turns:(NSInteger)turns color:(NSColor *)color width:(CGFloat)width {
    NSBezierPath *p = [NSBezierPath bezierPath];
    p.lineJoinStyle = NSLineJoinStyleRound;
    p.lineCapStyle = NSLineCapStyleRound;
    [p moveToPoint:start];
    for (NSInteger i = 0; i < turns; i++) {
        CGFloat t0 = (CGFloat)i / (CGFloat)turns;
        CGFloat t1 = ((CGFloat)i + 0.5) / (CGFloat)turns;
        CGFloat t2 = ((CGFloat)i + 1.0) / (CGFloat)turns;
        CGFloat x0 = start.x + (end.x - start.x) * t0;
        CGFloat x1 = start.x + (end.x - start.x) * t1;
        CGFloat x2 = start.x + (end.x - start.x) * t2;
        CGFloat y = start.y;
        [p lineToPoint:NSMakePoint(x0, y)];
        [p lineToPoint:NSMakePoint(x1, y + (i % 2 == 0 ? amp : -amp))];
        [p lineToPoint:NSMakePoint(x2, y)];
    }
    [color setStroke];
    p.lineWidth = width;
    [p stroke];
}

- (void)drawCrossAt:(NSPoint)p size:(CGFloat)sz color:(NSColor *)color {
    NSBezierPath *a = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(p.x - sz, p.y - sz * 0.42, sz * 2, sz * 0.84)];
    NSBezierPath *b = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(p.x - sz * 0.42, p.y - sz, sz * 0.84, sz * 2)];
    [color setFill];
    [a fill];
    [b fill];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.35] setStroke];
    a.lineWidth = 0.8;
    [a stroke];
    [b stroke];
}

- (void)drawStructuresInDie:(NSRect)die sample:(BMSample *)sample scale:(CGFloat)s {
    NSPoint c = NSMakePoint(NSMidX(die), NSMidY(die));
    NSColor *violet = [[BMTheme violet] colorWithAlphaComponent:0.65];
    NSColor *cyan = [[BMTheme cyan] colorWithAlphaComponent:0.58];
    NSColor *gold = [[BMTheme gold] colorWithAlphaComponent:0.7];
    NSColor *dim = [[BMTheme textDim] colorWithAlphaComponent:0.35];

    if ([sample.structure isEqualToString:@"resonator"]) {
        // Four readout resonators
        for (NSInteger i = 0; i < 4; i++) {
            CGFloat y = c.y + (i < 2 ? 0.55 : -0.55) * s + (i % 2 == 0 ? 0.18 : -0.18) * s;
            [self drawMeanderFrom:NSMakePoint(c.x - 1.15 * s, y) to:NSMakePoint(c.x + 1.15 * s, y)
                        amplitude:0.07 * s turns:18 color:(i % 2 == 0 ? violet : cyan) width:1.15];
        }
        // Qubit crosses
        for (NSInteger i = 0; i < 4; i++) {
            CGFloat x = c.x + (i % 2 == 0 ? -0.72 : 0.72) * s;
            CGFloat y = c.y + (i < 2 ? 0.12 : -0.12) * s;
            [self drawCrossAt:NSMakePoint(x, y) size:0.15 * s color:gold];
            NSBezierPath *feed = [NSBezierPath bezierPath];
            [feed moveToPoint:NSMakePoint(x, y)];
            [feed lineToPoint:NSMakePoint(c.x + (i % 2 == 0 ? -1.2 : 1.2) * s, y + (i < 2 ? 0.45 : -0.45) * s)];
            [dim setStroke];
            feed.lineWidth = 1.0;
            [feed stroke];
        }
        // Central bus
        NSBezierPath *bus = [NSBezierPath bezierPath];
        [bus moveToPoint:NSMakePoint(c.x - 1.35 * s, c.y)];
        [bus lineToPoint:NSMakePoint(c.x + 1.35 * s, c.y)];
        [[[BMTheme gold] colorWithAlphaComponent:0.35] setStroke];
        bus.lineWidth = MAX(1.4, 0.05 * s);
        [bus stroke];
        BMDrawTrackingText(@"TRANSMON ARRAY · 3 QUBITS", NSMakeRect(NSMinX(die) + 0.3 * s, NSMinY(die) + 0.3 * s, 220, 12), [BMTheme labelFont:8], [[NSColor whiteColor] colorWithAlphaComponent:0.4], 0.8, NSTextAlignmentLeft);
    } else if ([sample.structure isEqualToString:@"meander"]) {
        for (NSInteger row = 0; row < 6; row++) {
            CGFloat y = c.y + (row - 2.5) * 0.34 * s;
            [self drawMeanderFrom:NSMakePoint(c.x - 1.45 * s, y) to:NSMakePoint(c.x + 1.45 * s, y)
                        amplitude:0.075 * s turns:26 color:(row % 2 == 0 ? cyan : violet) width:1.0];
        }
        BMDrawTrackingText(@"MKID ARRAY · 16 PIXELS", NSMakeRect(NSMinX(die) + 0.3 * s, NSMinY(die) + 0.3 * s, 220, 12), [BMTheme labelFont:8], [[NSColor whiteColor] colorWithAlphaComponent:0.4], 0.8, NSTextAlignmentLeft);
    } else if ([sample.structure isEqualToString:@"nanowire"]) {
        for (NSInteger row = 0; row < 3; row++) {
            CGFloat y = c.y + (row - 1) * 0.42 * s;
            [self drawMeanderFrom:NSMakePoint(c.x - 0.95 * s, y) to:NSMakePoint(c.x + 0.95 * s, y)
                        amplitude:0.10 * s turns:30 color:cyan width:1.1];
        }
        NSBezierPath *line = [NSBezierPath bezierPath];
        [line moveToPoint:NSMakePoint(c.x - 0.95 * s, c.y + 0.42 * s)];
        [line lineToPoint:NSMakePoint(c.x - 0.95 * s, c.y - 0.42 * s)];
        [[[BMTheme gold] colorWithAlphaComponent:0.55] setStroke];
        line.lineWidth = 1.5;
        [line stroke];
        BMDrawTrackingText(@"SNSPD · NANOWIRE MEANDER", NSMakeRect(NSMinX(die) + 0.3 * s, NSMinY(die) + 0.3 * s, 220, 12), [BMTheme labelFont:8], [[NSColor whiteColor] colorWithAlphaComponent:0.4], 0.8, NSTextAlignmentLeft);
    } else if ([sample.structure isEqualToString:@"amplifier"]) {
        for (NSInteger i = 0; i < 2; i++) {
            CGFloat x = c.x + (i == 0 ? -0.75 : 0.75) * s;
            NSRect blk = NSMakeRect(x - 0.42 * s, c.y - 0.36 * s, 0.84 * s, 0.72 * s);
            BMFillRoundedRect(blk, 4, [[BMTheme colorWithHex:@"2B2E36"] colorWithAlphaComponent:0.9], [[BMTheme gold] colorWithAlphaComponent:0.65], 1.0);
            for (NSInteger j = 0; j < 4; j++) {
                NSRect finger = NSMakeRect(NSMinX(blk) + 0.12 * s + j * 0.16 * s, NSMinY(blk) + 0.16 * s, 0.07 * s, 0.40 * s);
                [[[BMTheme gold] colorWithAlphaComponent:0.55] setFill];
                BMFillRect(finger);
            }
            BMDrawText(i == 0 ? @"LNA 1" : @"LNA 2", NSMakeRect(NSMinX(blk), NSMinY(blk) - 16, NSWidth(blk), 14), [BMTheme monoFont:8 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentCenter);
        }
        for (NSInteger i = 0; i < 2; i++) {
            NSBezierPath *tl = [NSBezierPath bezierPath];
            CGFloat y = c.y + (i == 0 ? 0.16 : -0.16) * s;
            [tl moveToPoint:NSMakePoint(c.x - 1.65 * s, y)];
            [tl lineToPoint:NSMakePoint(c.x - 1.17 * s, y)];
            [tl moveToPoint:NSMakePoint(c.x + 1.17 * s, y)];
            [tl lineToPoint:NSMakePoint(c.x + 1.65 * s, y)];
            [[[BMTheme gold] colorWithAlphaComponent:0.6] setStroke];
            tl.lineWidth = MAX(1.5, 0.045 * s);
            [tl stroke];
        }
        BMDrawTrackingText(@"GaAs MMIC · 2-STAGE", NSMakeRect(NSMinX(die) + 0.3 * s, NSMinY(die) + 0.3 * s, 220, 12), [BMTheme labelFont:8], [[NSColor whiteColor] colorWithAlphaComponent:0.4], 0.8, NSTextAlignmentLeft);
    } else if ([sample.structure isEqualToString:@"waveguide"]) {
        for (NSInteger i = 0; i < 2; i++) {
            CGFloat y0 = c.y + (i == 0 ? 0.42 : -0.42) * s;
            NSBezierPath *wg = [NSBezierPath bezierPath];
            [wg moveToPoint:NSMakePoint(c.x - 1.45 * s, y0)];
            [wg curveToPoint:NSMakePoint(c.x + 1.45 * s, y0 + (i == 0 ? 0.12 : -0.12) * s)
                controlPoint1:NSMakePoint(c.x - 0.5 * s, y0 + (i == 0 ? 0.5 : -0.5) * s)
                controlPoint2:NSMakePoint(c.x + 0.5 * s, y0 + (i == 0 ? -0.25 : 0.25) * s)];
            [[[BMTheme cyan] colorWithAlphaComponent:0.55] setStroke];
            wg.lineWidth = MAX(1.6, 0.055 * s);
            [wg stroke];
            NSBezierPath *hi = [wg copy];
            [[[NSColor whiteColor] colorWithAlphaComponent:0.22] setStroke];
            hi.lineWidth = 0.7;
            [hi stroke];
            // Grating coupler
            for (NSInteger g = 0; g < 6; g++) {
                CGFloat gx = c.x - 1.55 * s + g * 0.045 * s;
                NSBezierPath *gl = [NSBezierPath bezierPath];
                [gl moveToPoint:NSMakePoint(gx, y0 - 0.13 * s)];
                [gl lineToPoint:NSMakePoint(gx, y0 + 0.13 * s)];
                [[[BMTheme green] colorWithAlphaComponent:0.55] setStroke];
                gl.lineWidth = 1.0;
                [gl stroke];
            }
        }
        BMDrawTrackingText(@"Si PHOTONIC · MZI + RING", NSMakeRect(NSMinX(die) + 0.3 * s, NSMinY(die) + 0.3 * s, 220, 12), [BMTheme labelFont:8], [[NSColor whiteColor] colorWithAlphaComponent:0.4], 0.8, NSTextAlignmentLeft);
    } else if ([sample.structure isEqualToString:@"freeform"]) {
        // Dashed placement zone
        CGFloat inset = [BMMachineLimits freeformDieInsetMM] * s;
        NSRect zone = NSInsetRect(die, inset, inset);
        NSBezierPath *zp = [NSBezierPath bezierPathWithRoundedRect:zone xRadius:4 yRadius:4];
        CGFloat dash[2] = {5.0, 5.0};
        [zp setLineDash:dash count:2 phase:0];
        [[[NSColor whiteColor] colorWithAlphaComponent:0.22] setStroke];
        zp.lineWidth = 1.0;
        [zp stroke];
        // Alignment lattice at the minimum contact spacing
        CGFloat spacing = [BMMachineLimits freeformMinSpacingMM] * s;
        NSInteger nx = (NSInteger)floor(NSWidth(zone) / spacing);
        NSInteger ny = (NSInteger)floor(NSHeight(zone) / spacing);
        CGFloat ox = NSMidX(zone) - (nx - 1) * spacing / 2.0;
        CGFloat oy = NSMidY(zone) - (ny - 1) * spacing / 2.0;
        for (NSInteger ix = 0; ix < nx; ix++) {
            for (NSInteger iy = 0; iy < ny; iy++) {
                NSPoint pt = NSMakePoint(ox + ix * spacing, oy + iy * spacing);
                NSRect dot = NSMakeRect(pt.x - 1.1, pt.y - 1.1, 2.2, 2.2);
                [[[NSColor whiteColor] colorWithAlphaComponent:0.15] setFill];
                [[NSBezierPath bezierPathWithOvalInRect:dot] fill];
            }
        }
        // Fiducial cross in the centre
        NSBezierPath *fc = [NSBezierPath bezierPath];
        [fc moveToPoint:NSMakePoint(c.x - 7, c.y)]; [fc lineToPoint:NSMakePoint(c.x + 7, c.y)];
        [fc moveToPoint:NSMakePoint(c.x, c.y - 7)]; [fc lineToPoint:NSMakePoint(c.x, c.y + 7)];
        [[[BMTheme colorWithHex:sample.accentHex] colorWithAlphaComponent:0.55] setStroke];
        fc.lineWidth = 1.0;
        [fc stroke];
        BMDrawTrackingText(@"FREEFORM PRACTICE AREA · AL", NSMakeRect(NSMinX(die) + 0.3 * s, NSMinY(die) + 0.27 * s, 230, 12), [BMTheme labelFont:8], [[NSColor whiteColor] colorWithAlphaComponent:0.45], 0.8, NSTextAlignmentLeft);
    } else {
        // calibration coupon
        for (NSInteger row = 0; row < 5; row++) {
            for (NSInteger col = 0; col < 4; col++) {
                CGFloat x = c.x + (col - 1.5) * 0.62 * s;
                CGFloat y = c.y + (row - 2.0) * 0.42 * s;
                NSRect r = NSMakeRect(x - 0.18 * s, y - 0.12 * s, 0.36 * s, 0.24 * s);
                BMFillRoundedRect(r, 2, [[BMTheme aluminium] colorWithAlphaComponent:0.35], [[NSColor whiteColor] colorWithAlphaComponent:0.22], 0.8);
            }
        }
        BMDrawTrackingText(@"CALIBRATION COUPON · 20 PADS", NSMakeRect(NSMinX(die) + 0.3 * s, NSMinY(die) + 0.3 * s, 230, 12), [BMTheme labelFont:8], [[NSColor whiteColor] colorWithAlphaComponent:0.4], 0.8, NSTextAlignmentLeft);
    }
}

#pragma mark - Pads and bonds

- (void)drawBondsWithEngine:(BMSimulationEngine *)engine sample:(BMSample *)sample scale:(CGFloat)s center:(NSPoint)c {
    BMNet *current = [engine currentNet];
    NSPoint tool = [self toolTipViewPointWithEngine:engine scale:s];

    // Existing wire loops
    for (BMNet *net in sample.nets) {
        NSMutableArray<NSValue *> *pts = [NSMutableArray array];
        NSInteger n = (NSInteger)net.bonds.count;
        if (n > 0) {
            for (NSInteger ord = 0; ord < n; ord++) {
                BMPad *pad = nil;
                if (ord == 0) pad = net.chipPad;
                else if (ord == n - 1 && n > 1) pad = net.linePad;
                else pad = net.stitchPad;
                [pts addObject:[NSValue valueWithPoint:[self viewPointForMM:pad.stagePoint]]];
            }
            if (net.closed) {
                // The just-severed loop rings down after the clamp snaps the
                // wire: its sag oscillates and damps out with the flash.
                CGFloat sag = 1.0;
                if (net == engine.severedNet && engine.severFlash > 0.0) {
                    sag = 1.0 + sin(engine.severAge * 30.0) * 0.32 * engine.severFlash;
                }
                [self drawWireThroughPoints:pts scale:s sag:sag];
                // Leftover tail stub hanging off the line pad after sever.
                if (n > 1) [self drawWireTailAtPad:net.linePad scale:s tailMil:engine.wireTailMil];
            } else if (net == current && engine.currentOrdinal > 0) {
                [pts addObject:[NSValue valueWithPoint:tool]];
                // During the final bond's pull-back the live wire goes taut.
                CGFloat sag = 1.0 - 0.55 * engine.severPull;
                [self drawWireThroughPoints:pts scale:s sag:sag];
            }
        }
    }

    // Pads
    BMPad *target = [engine currentTargetPad];
    CGFloat pulse = 0.55 + 0.35 * sin(self.time * 4.2);
    BOOL freeform = sample.freeform;
    BOOL selectMode = (self.freeformTool == BMFreeformToolSelect);
    for (BMNet *net in sample.nets) {
        NSArray<BMPad *> *pads = @[net.chipPad, net.linePad, net.stitchPad];
        for (BMPad *pad in pads) {
            NSRect r = [self rectForPad:pad];
            NSColor *metal = [self metalColorForPad:pad];
            // Drop shadow
            NSRect padShadow = NSMakeRect(r.origin.x + 1.4, r.origin.y - 2.0, r.size.width, r.size.height);
            BMFillRoundedRect(padShadow, 2.2, [[NSColor blackColor] colorWithAlphaComponent:0.48], nil, 0);
            NSBezierPath *rp = [NSBezierPath bezierPathWithRoundedRect:r xRadius:2.0 yRadius:2.0];
            NSGradient *pg = [[NSGradient alloc] initWithColors:@[[[NSColor whiteColor] colorWithAlphaComponent:0.38],
                                                                  [metal colorWithAlphaComponent:0.98],
                                                                  [[metal colorWithAlphaComponent:0.55] blendedColorWithFraction:0.5 ofColor:[NSColor blackColor]]]];
            [pg drawInBezierPath:rp relativeCenterPosition:NSMakePoint(-0.35, 0.4)];
            [[[NSColor whiteColor] colorWithAlphaComponent:0.40] setStroke];
            rp.lineWidth = 0.9;
            [rp stroke];
            // inner detail
            NSRect ir = NSInsetRect(r, r.size.width * 0.22, r.size.height * 0.22);
            [[[NSColor blackColor] colorWithAlphaComponent:0.14] setStroke];
            NSBezierPath *ip = [NSBezierPath bezierPathWithRect:ir];
            ip.lineWidth = 0.7;
            [ip stroke];

            if (pad.bonded) {
                // Wedge bond foot
                NSRect foot = NSMakeRect(NSMidX(r) - r.size.width * 0.36, NSMidY(r) - r.size.height * 0.22, r.size.width * 0.72, r.size.height * 0.44);
                BMFillRoundedRect(foot, NSHeight(foot) / 2.0, [[BMTheme colorWithHex:@"7D8794"] colorWithAlphaComponent:0.85], [[NSColor whiteColor] colorWithAlphaComponent:0.45], 0.7);
                [[[NSColor whiteColor] colorWithAlphaComponent:0.55] setFill];
                BMFillRect(NSMakeRect(NSMinX(foot) + 2, NSMidY(foot), NSWidth(foot) - 4, 0.8));
            }

            if (pad == target && engine.sampleLoaded && !engine.bonding && selectMode) {
                NSRect ring = NSInsetRect(r, -5.0, -5.0);
                [[[BMTheme amber] colorWithAlphaComponent:pulse] setStroke];
                NSBezierPath *rr = [NSBezierPath bezierPathWithRoundedRect:ring xRadius:3.5 yRadius:3.5];
                rr.lineWidth = 1.4;
                [rr stroke];
                // corner brackets
                NSBezierPath *br = [NSBezierPath bezierPath];
                CGFloat L = 5.0;
                NSPoint corners[4] = { {NSMinX(ring), NSMinY(ring)}, {NSMaxX(ring), NSMinY(ring)}, {NSMinX(ring), NSMaxY(ring)}, {NSMaxX(ring), NSMaxY(ring)} };
                for (int i = 0; i < 4; i++) {
                    CGFloat sx = (i % 2 == 0) ? 1 : -1;
                    CGFloat sy = (i / 2 == 0) ? 1 : -1;
                    [br moveToPoint:NSMakePoint(corners[i].x + sx * L, corners[i].y)];
                    [br lineToPoint:corners[i]];
                    [br lineToPoint:NSMakePoint(corners[i].x, corners[i].y + sy * L)];
                }
                [[[BMTheme amber] colorWithAlphaComponent:0.9] setStroke];
                br.lineWidth = 1.6;
                [br stroke];
            }
            if (pad == self.hoverPad) {
                BOOL removeHover = freeform && self.freeformTool == BMFreeformToolRemove;
                NSColor *hc = removeHover ? [BMTheme red] : [NSColor whiteColor];
                NSRect ring = NSInsetRect(r, removeHover ? -5.0 : -3.0, removeHover ? -5.0 : -3.0);
                [[hc colorWithAlphaComponent:removeHover ? 0.95 : 0.75] setStroke];
                NSBezierPath *rr = [NSBezierPath bezierPathWithRoundedRect:ring xRadius:3.0 yRadius:3.0];
                rr.lineWidth = removeHover ? 1.8 : 1.0;
                [rr stroke];
                if (removeHover) {
                    [[hc colorWithAlphaComponent:0.16] setFill];
                    [rr fill];
                }
            }

            if (self.zoom >= 56.0 || pad == target || pad == self.hoverPad || freeform) {
                NSFont *lf = [BMTheme monoFont:8 weight:NSFontWeightMedium];
                NSColor *lc = (pad == target) ? [BMTheme amber] : [[NSColor whiteColor] colorWithAlphaComponent:0.62];
                if (pad == self.hoverPad && freeform && self.freeformTool == BMFreeformToolRemove) lc = [BMTheme red];
                CGFloat ly = pad.lineSide ? NSMinY(r) - 15.0 : NSMaxY(r) + 3.0;
                if (freeform && !pad.lineSide) ly = NSMinY(r) - 16.0; // chip label below pad to avoid tool overlap
                BMDrawText(pad.label, NSMakeRect(NSMidX(r) - 34, ly, 68, 12), lf, lc, NSTextAlignmentCenter);
            }
        }
    }
}

- (void)drawWireThroughPoints:(NSArray<NSValue *> *)pts scale:(CGFloat)s sag:(CGFloat)sag {
    if (pts.count < 2) return;
    NSBezierPath *body = [NSBezierPath bezierPath];
    body.lineCapStyle = NSLineCapStyleRound;
    body.lineJoinStyle = NSLineJoinStyleRound;
    for (NSUInteger i = 0; i < pts.count - 1; i++) {
        NSPoint a = pts[i].pointValue;
        NSPoint b = pts[i + 1].pointValue;
        NSPoint mid = NSMakePoint((a.x + b.x) / 2.0, (a.y + b.y) / 2.0);
        NSPoint d = BMVSub(b, a);
        NSPoint n = NSMakePoint(-d.y, d.x);
        CGFloat len = BMVLen(n);
        if (len > 1e-6) n = BMVMul(n, 1.0 / len);
        if (n.y < 0) n = BMVMul(n, -1.0);
        NSPoint ctrl = BMVAdd(mid, BMVMul(n, 0.20 * s * sag));
        if (i == 0) [body moveToPoint:a];
        [body curveToPoint:b controlPoint1:NSMakePoint(a.x + (ctrl.x - a.x) * 0.66, a.y + (ctrl.y - a.y) * 0.66)
             controlPoint2:NSMakePoint(b.x + (ctrl.x - b.x) * 0.66, b.y + (ctrl.y - b.y) * 0.66)];
    }

    NSBezierPath *shadow = [body copy];
    NSAffineTransform *tf = [NSAffineTransform transform];
    [tf translateXBy:2.4 yBy:-3.0];
    [shadow transformUsingAffineTransform:tf];
    [[[NSColor blackColor] colorWithAlphaComponent:0.52] setStroke];
    shadow.lineWidth = MAX(2.0, 0.045 * s) + 0.8;
    [shadow stroke];

    // Dark contour gives the round wire a metallic rim
    NSBezierPath *rim = [body copy];
    [[[BMTheme colorWithHex:@"4A5563"] colorWithAlphaComponent:0.95] setStroke];
    rim.lineWidth = MAX(1.15, 0.028 * s) + 1.3;
    [rim stroke];

    [[BMTheme colorWithHex:@"DCE3EB"] setStroke];
    body.lineWidth = MAX(1.15, 0.028 * s);
    [body stroke];

    NSBezierPath *hi = [body copy];
    NSAffineTransform *th = [NSAffineTransform transform];
    [th translateXBy:-0.35 yBy:0.45];
    [hi transformUsingAffineTransform:th];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.85] setStroke];
    hi.lineWidth = 0.55;
    [hi stroke];

    // Specular glints along the span
    for (NSUInteger i = 0; i < pts.count - 1; i++) {
        NSPoint a = pts[i].pointValue;
        NSPoint b = pts[i + 1].pointValue;
        NSPoint mid = NSMakePoint((a.x + b.x) / 2.0, (a.y + b.y) / 2.0);
        NSPoint d = BMVSub(b, a);
        CGFloat span = BMVLen(d);
        if (span < 12.0) continue;
        NSPoint n = NSMakePoint(-d.y, d.x);
        if (n.y < 0) n = BMVMul(n, -1.0);
        if (BMVLen(n) > 1e-6) n = BMVMul(n, 1.0 / BMVLen(n));
        NSPoint gp = BMVAdd(mid, BMVMul(n, 0.14 * s + 0.8));
        CGFloat gw = MAX(2.0, MIN(6.0, span * 0.08));
        NSRect glint = NSMakeRect(gp.x - gw / 2.0, gp.y - 0.9, gw, 1.8);
        [[[NSColor whiteColor] colorWithAlphaComponent:0.55] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:glint] fill];
    }
}

// A short curled tail stub left on a pad after the clamp snaps the wire.
- (void)drawWireTailAtPad:(BMPad *)pad scale:(CGFloat)s tailMil:(CGFloat)tailMil {
    NSRect r = [self rectForPad:pad];
    NSPoint root = NSMakePoint(NSMidX(r) + r.size.width * 0.28, NSMidY(r) + r.size.height * 0.18);
    CGFloat len = MAX(7.0, MIN(22.0, 4.0 + tailMil * 2.4)) * (s / 42.0);
    CGFloat wob = sin(self.time * 2.6 + root.x * 0.05) * 0.8;
    NSBezierPath *path = [NSBezierPath bezierPath];
    [path moveToPoint:root];
    [path curveToPoint:NSMakePoint(root.x + len * 0.62, root.y + len * 0.55)
         controlPoint1:NSMakePoint(root.x + len * 0.18, root.y + len * 0.34)
         controlPoint2:NSMakePoint(root.x + len * 0.60 + wob, root.y + len * 0.42)];
    [path curveToPoint:NSMakePoint(root.x + len * 0.30 + wob, root.y + len * 0.95)
         controlPoint1:NSMakePoint(root.x + len * 0.64, root.y + len * 0.72)
         controlPoint2:NSMakePoint(root.x + len * 0.44, root.y + len * 0.98)];
    NSBezierPath *rim = [path copy];
    [[[BMTheme colorWithHex:@"4A5563"] colorWithAlphaComponent:0.95] setStroke];
    rim.lineWidth = MAX(1.15, 0.028 * s) + 1.3;
    [rim stroke];
    [[BMTheme colorWithHex:@"DCE3EB"] setStroke];
    path.lineWidth = MAX(1.15, 0.028 * s);
    [path stroke];
}

// Flash, sparks and the whipping stub right after the final bond severs the
// wire at the clamp. driven by engine.severFlash / severAge / severedNet.
- (void)drawSeverEffectsWithEngine:(BMSimulationEngine *)engine scale:(CGFloat)s {
    CGFloat flash = engine.severFlash;
    if (flash <= 0.0) return;

    // Snap flash and radial sparks at the pad where the loop was released.
    BMNet *net = engine.severedNet;
    if (net) {
        NSRect r = [self rectForPad:net.linePad];
        NSPoint at = NSMakePoint(NSMidX(r), NSMidY(r));
        BMDrawGlow(at, 12.0 + 26.0 * flash, [BMTheme amber], 0.5 * flash);
        BMDrawGlow(at, 4.0 + 9.0 * flash, [NSColor whiteColor], 0.7 * flash);
        CGFloat reach = (1.0 - flash) * 16.0 + 4.0;
        [[[NSColor whiteColor] colorWithAlphaComponent:0.85 * flash] setStroke];
        NSBezierPath *spark = [NSBezierPath bezierPath];
        for (NSInteger k = 0; k < 6; k++) {
            CGFloat ang = (CGFloat)k * (M_PI / 3.0) + engine.severAge * 1.5;
            NSPoint dir = NSMakePoint(cos(ang), sin(ang));
            [spark moveToPoint:NSMakePoint(at.x + dir.x * reach * 0.35, at.y + dir.y * reach * 0.35)];
            [spark lineToPoint:NSMakePoint(at.x + dir.x * reach, at.y + dir.y * reach)];
        }
        spark.lineWidth = MAX(0.8, 1.6 * flash);
        [spark stroke];
    }

    // The freed wire end whips at the clamp jaws, damped by the flash.
    NSPoint tip = [self toolTipViewPointWithEngine:engine scale:s];
    NSPoint root = NSMakePoint(tip.x + 1.0, tip.y + 1.47 * s);
    CGFloat whip = sin(engine.severAge * 26.0) * 5.0 * flash;
    CGFloat len = (0.5 + 0.5 * flash) * 14.0;
    NSBezierPath *stub = [NSBezierPath bezierPath];
    [stub moveToPoint:root];
    [stub curveToPoint:NSMakePoint(root.x + 3.0 + whip, root.y + len)
         controlPoint1:NSMakePoint(root.x + 2.5 + whip * 0.4, root.y + len * 0.45)
         controlPoint2:NSMakePoint(root.x + 4.0 + whip, root.y + len * 0.75)];
    NSBezierPath *stubRim = [stub copy];
    [[[BMTheme colorWithHex:@"4A5563"] colorWithAlphaComponent:0.9 * flash] setStroke];
    stubRim.lineWidth = MAX(1.15, 0.028 * s) + 1.2;
    [stubRim stroke];
    [[[BMTheme colorWithHex:@"E6ECF2"] colorWithAlphaComponent:flash] setStroke];
    stub.lineWidth = MAX(1.0, 0.024 * s);
    [stub stroke];
}

- (NSPoint)toolTipViewPointWithEngine:(BMSimulationEngine *)engine scale:(CGFloat)s {
    NSPoint tip = [self viewPointForMM:engine.toolPointMM];
    tip.y += engine.toolZ * 30.0;
    if (engine.ultrasonicOn) {
        tip.x += sin(engine.scrubPhase * 2.3) * 1.3 + sin(engine.scrubPhase * 7.1) * 0.4;
        tip.y += cos(engine.scrubPhase * 3.1) * 0.5;
    }
    return tip;
}

- (void)drawToolWithEngine:(BMSimulationEngine *)engine scale:(CGFloat)s center:(NSPoint)c {
    NSPoint base = [self viewPointForMM:engine.toolPointMM];
    NSPoint tip = [self toolTipViewPointWithEngine:engine scale:s];
    CGFloat z = [BMMachineLimits clamp:engine.toolZ min:0.0 max:1.0];

    // Ultrasonic vibration ghosting: faint offset copies of the wedge foot and shaft
    if (engine.ultrasonicOn) {
        CGFloat wTipG = [BMMachineLimits clamp:0.22 * s min:11.0 max:24.0];
        for (NSInteger g = -2; g <= 2; g++) {
            if (g == 0) continue;
            CGFloat dx = g * 2.2;
            CGFloat a = 0.15 - 0.035 * ABS(g);
            NSBezierPath *ghost = [NSBezierPath bezierPath];
            [ghost moveToPoint:NSMakePoint(tip.x - wTipG * 0.95 + dx, tip.y + 8.0)];
            [ghost lineToPoint:NSMakePoint(tip.x + wTipG * 0.95 + dx, tip.y + 8.0)];
            [ghost lineToPoint:NSMakePoint(tip.x + wTipG * 0.62 + dx, tip.y - 1.0)];
            [ghost lineToPoint:NSMakePoint(tip.x - wTipG * 0.62 + dx, tip.y - 1.0)];
            [ghost closePath];
            [[[BMTheme amber] colorWithAlphaComponent:a] setFill];
            [ghost fill];
            NSRect gs = NSMakeRect(tip.x - wTipG + dx, tip.y + 12.0, wTipG * 2.0, 0.42 * s);
            BMFillRoundedRect(gs, 3.0, [[BMTheme amber] colorWithAlphaComponent:a * 0.55], nil, 0);
        }
    }

    // Shadow on stage
    NSRect sh = NSMakeRect(base.x - 0.30 * s + 4.0 + z * 10.0, base.y - 0.09 * s - 5.0 - z * 6.0, 0.60 * s, 0.18 * s);
    BMFillRoundedRect(sh, sh.size.height / 2.0, [[NSColor blackColor] colorWithAlphaComponent:0.45 - 0.28 * z], nil, 0);

    if (z < 0.10) {
        BMDrawGlow(tip, 0.55 * s, [BMTheme amber], engine.ultrasonicOn ? 0.42 : 0.26);
    }

    // Shaft
    CGFloat topY = NSMaxY(self.bounds) + 40.0;
    CGFloat wTop = [BMMachineLimits clamp:0.48 * s min:22.0 max:48.0];
    CGFloat wTip = [BMMachineLimits clamp:0.22 * s min:11.0 max:24.0];
    CGFloat neckY = tip.y + 0.52 * s;
    NSBezierPath *shaft = [NSBezierPath bezierPath];
    [shaft moveToPoint:NSMakePoint(tip.x - wTip, tip.y + 6.0)];
    [shaft lineToPoint:NSMakePoint(tip.x - wTip * 1.15, neckY)];
    [shaft lineToPoint:NSMakePoint(tip.x - wTop, topY)];
    [shaft lineToPoint:NSMakePoint(tip.x + wTop, topY)];
    [shaft lineToPoint:NSMakePoint(tip.x + wTip * 1.15, neckY)];
    [shaft lineToPoint:NSMakePoint(tip.x + wTip, tip.y + 6.0)];
    [shaft closePath];
    NSGradient *sg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"4B535E"], [BMTheme colorWithHex:@"242A31"], [BMTheme colorWithHex:@"0D1014"]]];
    [sg drawInBezierPath:shaft angle:0];
    [[[NSColor blackColor] colorWithAlphaComponent:0.65] setStroke];
    shaft.lineWidth = 1.2;
    [shaft stroke];
    NSBezierPath *sl = [NSBezierPath bezierPath];
    [sl moveToPoint:NSMakePoint(tip.x - wTip * 0.55, tip.y + 10.0)];
    [sl lineToPoint:NSMakePoint(tip.x - wTop * 0.55, topY)];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.18] setStroke];
    sl.lineWidth = 1.4;
    [sl stroke];

    // Ceramic collar
    NSRect collar = NSMakeRect(tip.x - wTip * 1.45, neckY - 0.06 * s, wTip * 2.9, 0.20 * s);
    BMFillRoundedRect(collar, 3.0, [BMTheme ceramic], [[NSColor blackColor] colorWithAlphaComponent:0.55], 1.0);
    [[[NSColor blackColor] colorWithAlphaComponent:0.12] setFill];
    BMFillRect(NSMakeRect(NSMinX(collar) + 2, NSMaxY(collar) - 3.0, NSWidth(collar) - 4, 1.0));

    // Clamp jaws: they close on the wire at contact so the ultrasonic scrub
    // is anchored, reopen while the tool travels so wire slides through, and
    // clamp shut again during the final bond's pull-back that severs the wire.
    BOOL open = engine.bonding && engine.toolZ > 0.05 && engine.severPull <= 0.0;
    CGFloat jawGap = open ? 0.20 * s : 0.11 * s;
    CGFloat jawY = tip.y + 1.05 * s;
    for (NSInteger side = -1; side <= 1; side += 2) {
        CGFloat jx = tip.x + side * jawGap;
        CGFloat jw = 0.24 * s;
        NSRect jr = NSMakeRect(side < 0 ? jx - jw : jx, jawY, jw, 0.42 * s);
        BMFillRoundedRect(jr, 3.0, [BMTheme colorWithHex:@"3B424C"], [[NSColor whiteColor] colorWithAlphaComponent:0.22], 1.0);
        NSGradient *jg = [[NSGradient alloc] initWithColors:@[[[NSColor whiteColor] colorWithAlphaComponent:0.18], [[NSColor clearColor] colorWithAlphaComponent:0.0]]];
        [jg drawInRect:jr angle:90];
        NSPoint sc = NSMakePoint(side < 0 ? NSMaxX(jr) - jw * 0.3 : NSMinX(jr) + jw * 0.3, NSMidY(jr));
        BMDrawScrew(sc, MAX(2.0, jw * 0.22), side * 30);
    }
    // Wire feed through tool
    NSBezierPath *wire = [NSBezierPath bezierPath];
    [wire moveToPoint:NSMakePoint(tip.x + 1.0, topY)];
    [wire lineToPoint:NSMakePoint(tip.x + 1.0, tip.y + 4.0)];
    [[[NSColor blackColor] colorWithAlphaComponent:0.45] setStroke];
    wire.lineWidth = 2.6;
    [wire stroke];
    [[BMTheme colorWithHex:@"E6ECF2"] setStroke];
    wire.lineWidth = 1.1;
    [wire stroke];

    // Wedge foot
    NSBezierPath *foot = [NSBezierPath bezierPath];
    [foot moveToPoint:NSMakePoint(tip.x - wTip * 0.95, tip.y + 8.0)];
    [foot lineToPoint:NSMakePoint(tip.x + wTip * 0.95, tip.y + 8.0)];
    [foot lineToPoint:NSMakePoint(tip.x + wTip * 0.62, tip.y - 1.0)];
    [foot lineToPoint:NSMakePoint(tip.x - wTip * 0.62, tip.y - 1.0)];
    [foot closePath];
    NSGradient *fg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"D5DBE2"], [BMTheme colorWithHex:@"6B7480"], [BMTheme colorWithHex:@"2A3038"]]];
    [fg drawInBezierPath:foot angle:0];
    [[[NSColor blackColor] colorWithAlphaComponent:0.6] setStroke];
    foot.lineWidth = 1.0;
    [foot stroke];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.7] setFill];
    BMFillRect(NSMakeRect(tip.x - wTip * 0.35, tip.y + 2.0, wTip * 0.7, 1.0));

    if (engine.bonding && engine.bondElapsed < 0.18) {
        // Descending guide lines
        [[[BMTheme amber] colorWithAlphaComponent:0.45] setStroke];
        NSBezierPath *guide = [NSBezierPath bezierPath];
        [guide moveToPoint:NSMakePoint(tip.x, tip.y - 12)];
        [guide lineToPoint:NSMakePoint(tip.x, tip.y - 22 - 10 * (1 - engine.toolZ))];
        guide.lineWidth = 1.0;
        [guide stroke];
    }
}

- (void)drawSensorGrainInRect:(NSRect)rect alpha:(CGFloat)alpha {
    NSImage *noise = BMNoiseImage();
    const CGFloat tile = 180.0;
    [NSGraphicsContext saveGraphicsState];
    NSRectClip(rect);
    for (CGFloat y = NSMinY(rect); y < NSMaxY(rect); y += tile) {
        for (CGFloat x = NSMinX(rect); x < NSMaxX(rect); x += tile) {
            NSRect tr = NSMakeRect(x, y, tile, tile);
            [noise drawInRect:tr fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:alpha
                respectFlipped:YES hints:@{NSImageHintInterpolation: @(NSImageInterpolationNone)}];
        }
    }
    [NSGraphicsContext restoreGraphicsState];
}

- (void)drawIlluminationAndVignetteWithEngine:(BMSimulationEngine *)engine {
    NSRect b = self.bounds;
    CGFloat w = NSWidth(b), h = NSHeight(b);

    // Lens shading: warm core falling off into a cool, dark periphery
    CGFloat locs[3] = {0.0, 0.48, 1.0};
    NSArray<NSColor *> *lensCols = @[
        [[NSColor colorWithSRGBRed:1.0 green:0.92 blue:0.80 alpha:1.0] colorWithAlphaComponent:(engine.lampOn ? 0.09 : 0.035)],
        [[NSColor clearColor] colorWithAlphaComponent:0.0],
        [[NSColor colorWithSRGBRed:0.01 green:0.02 blue:0.05 alpha:1.0] colorWithAlphaComponent:0.46]
    ];
    NSGradient *lens = [[NSGradient alloc] initWithColors:lensCols atLocations:locs colorSpace:[NSColorSpace sRGBColorSpace]];
    [lens drawInRect:b relativeCenterPosition:NSZeroPoint];

    if (engine.lampOn) {
        CGFloat intensity = 0.55 + 0.45 * engine.lampIntensity;
        NSColor *warm = [NSColor colorWithSRGBRed:1.0 green:0.86 blue:0.66 alpha:1.0];
        // Ring-light reflection arcs at the top of the field
        NSRect ringOuter = NSMakeRect(NSMidX(b) - 230.0, NSMaxY(b) - 30.0, 460.0, 62.0);
        NSBezierPath *r1 = [NSBezierPath bezierPathWithOvalInRect:ringOuter];
        [[warm colorWithAlphaComponent:0.13 * intensity] setStroke];
        r1.lineWidth = 2.6;
        [r1 stroke];
        NSBezierPath *r2 = [NSBezierPath bezierPathWithOvalInRect:NSInsetRect(ringOuter, 14.0, 6.0)];
        [[warm colorWithAlphaComponent:0.08 * intensity] setStroke];
        r2.lineWidth = 1.4;
        [r2 stroke];
        // Hot spot where the ring light reflects off the platen
        BMDrawGlow(NSMakePoint(NSMidX(b), NSMaxY(b) - 4.0), MIN(w, 620.0) * 0.38, warm, 0.24 * intensity);
        // Anamorphic flare streak
        NSRect streak = NSMakeRect(NSMidX(b) - 190.0, NSMaxY(b) - 34.0, 380.0, 2.0);
        BMFillRoundedRect(streak, 1.0, [warm colorWithAlphaComponent:0.16 * intensity], nil, 0);
        BMDrawGlow(NSMakePoint(NSMidX(b) - w * 0.12, NSMaxY(b) - 20.0), MAX(w, h) * 0.72, warm, 0.10 * intensity + 0.03);
    } else {
        [[[NSColor blackColor] colorWithAlphaComponent:0.30] setFill];
        BMFillRect(b);
    }

    // Tiled sensor grain
    [self drawSensorGrainInRect:b alpha:(engine.lampOn ? 0.050 : 0.070)];

    // Vignette and defocus falloff
    BMDrawVignette(b, 0.74);
    if (self.focus < 0.98) {
        [[[NSColor blackColor] colorWithAlphaComponent:(1.0 - self.focus) * 0.24] setFill];
        BMFillRect(b);
    }
}

#pragma mark - HUD

- (void)drawGlassPanel:(NSRect)r {
    BMFillRoundedRect(r, 8.0, [[BMTheme colorWithHex:@"080B0F"] colorWithAlphaComponent:0.72], [[NSColor whiteColor] colorWithAlphaComponent:0.12], 1.0);
}

- (void)drawReticle {
    NSRect b = self.bounds;
    NSPoint c = NSMakePoint(NSMidX(b), NSMidY(b));
    [[[BMTheme amber] colorWithAlphaComponent:0.42] setStroke];
    NSBezierPath *h = [NSBezierPath bezierPath];
    [h moveToPoint:NSMakePoint(c.x - 30, c.y)]; [h lineToPoint:NSMakePoint(c.x - 9, c.y)];
    [h moveToPoint:NSMakePoint(c.x + 9, c.y)]; [h lineToPoint:NSMakePoint(c.x + 30, c.y)];
    h.lineWidth = 1.0;
    [h stroke];
    NSBezierPath *v = [NSBezierPath bezierPath];
    [v moveToPoint:NSMakePoint(c.x, c.y - 30)]; [v lineToPoint:NSMakePoint(c.x, c.y - 9)];
    [v moveToPoint:NSMakePoint(c.x, c.y + 9)]; [v lineToPoint:NSMakePoint(c.x, c.y + 30)];
    v.lineWidth = 1.0;
    [v stroke];
    NSBezierPath *ring = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - 22, c.y - 22, 44, 44)];
    [[[BMTheme amber] colorWithAlphaComponent:0.16] setStroke];
    ring.lineWidth = 1.0;
    [ring stroke];
}

- (void)drawHUDWithEngine:(BMSimulationEngine *)engine sample:(BMSample *)sample {
    NSRect b = self.bounds;
    // Top-left camera
    NSRect cam = NSMakeRect(16, NSMaxY(b) - 68, 196, 52);
    [self drawGlassPanel:cam];
    [[BMTheme green] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(NSMinX(cam) + 12, NSMaxY(cam) - 20, 6, 6)] fill];
    BMDrawTrackingText(@"CAM 1 · LIVE", NSMakeRect(NSMinX(cam) + 24, NSMaxY(cam) - 26, 150, 16), [BMTheme labelFont:10], [BMTheme text], 1.1, NSTextAlignmentLeft);
    BMDrawText([NSString stringWithFormat:@"%.0f× · 0.42 NA · RING LIGHT %@", self.zoom, engine.lampOn ? @"ON" : @"OFF"],
               NSMakeRect(NSMinX(cam) + 12, NSMinY(cam) + 8, 176, 14), [BMTheme monoFont:9 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);

    // Top-right sample
    NSRect info = NSMakeRect(NSMaxX(b) - 250, NSMaxY(b) - 68, 234, 52);
    [self drawGlassPanel:info];
    BMDrawText([NSString stringWithFormat:@"%@ · %@", sample.identifier, sample.lot], NSMakeRect(NSMinX(info) + 12, NSMaxY(info) - 24, 210, 14), [BMTheme monoFont:10 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
    BMDrawText([NSString stringWithFormat:@"%@ · %@", engine.session.recipe.identifier, [engine.session.recipe wireDescription]], NSMakeRect(NSMinX(info) + 12, NSMinY(info) + 17, 210, 13), [BMTheme monoFont:8.5 weight:NSFontWeightMedium], [BMTheme amber], NSTextAlignmentLeft);
    BMDrawText([NSString stringWithFormat:@"STAGE %.0f °C · VAC %.1f inHg", engine.stageTempActual, engine.vacuumInHg], NSMakeRect(NSMinX(info) + 12, NSMinY(info) + 5, 210, 13), [BMTheme monoFont:8.5 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);

    // Bottom-left scale bar
    CGFloat s = [self scale];
    CGFloat barLen = s; // 1 mm
    if (barLen < 36.0) barLen = s * 2.0;
    NSString *barLabel = barLen > s * 1.5 ? @"2 mm" : @"1 mm";
    NSRect scalePanel = NSMakeRect(16, 14, MAX(120, barLen + 28), 42);
    [self drawGlassPanel:scalePanel];
    CGFloat x0 = NSMinX(scalePanel) + 14, y0 = NSMinY(scalePanel) + 13;
    [[NSColor whiteColor] setStroke];
    NSBezierPath *bar = [NSBezierPath bezierPath];
    [bar moveToPoint:NSMakePoint(x0, y0)]; [bar lineToPoint:NSMakePoint(x0 + barLen, y0)];
    [bar moveToPoint:NSMakePoint(x0, y0 - 3)]; [bar lineToPoint:NSMakePoint(x0, y0 + 3)];
    [bar moveToPoint:NSMakePoint(x0 + barLen, y0 - 3)]; [bar lineToPoint:NSMakePoint(x0 + barLen, y0 + 3)];
    bar.lineWidth = 1.4;
    [bar stroke];
    BMDrawText(barLabel, NSMakeRect(x0, y0 + 7, barLen, 12), [BMTheme monoFont:9 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentCenter);

    // Bottom-right coordinates
    NSRect coord = NSMakeRect(NSMaxX(b) - 206, 14, 190, 42);
    [self drawGlassPanel:coord];
    BMDrawText([NSString stringWithFormat:@"X %+.2f  Y %+.2f mm", engine.toolPointMM.x, engine.toolPointMM.y],
               NSMakeRect(NSMinX(coord) + 12, NSMaxY(coord) - 20, 166, 13), [BMTheme monoFont:9 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentLeft);
    BMDrawText([NSString stringWithFormat:@"Z %.2f mm · FOCUS %.2f", engine.toolZ * 12.7, self.focus],
               NSMakeRect(NSMinX(coord) + 12, NSMinY(coord) + 6, 166, 13), [BMTheme monoFont:9 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
}

- (void)drawBondOverlayWithEngine:(BMSimulationEngine *)engine {
    NSRect b = self.bounds;
    if (engine.bonding) {
        BMNet *net = [engine currentNet];
        NSInteger set = [engine currentParameterSet];
        BMRecipe *r = engine.session.recipe;
        CGFloat p = (set == 2) ? r.power2 : r.power1;
        CGFloat t = (set == 2) ? r.time2 : r.time1;
        CGFloat f = (set == 2) ? r.force2 : r.force1;
        NSRect panel = NSMakeRect(NSMidX(b) - 156, NSMaxY(b) - 86, 312, 62);
        [self drawGlassPanel:panel];
        NSString *phase = engine.severPull > 0.0 ? @"PULL-BACK" : (engine.ultrasonicOn ? @"ULTRASONIC ON" : (engine.toolZ > 0.05 ? (engine.bondElapsed < 0.18 ? @"DESCENDING" : @"RETRACTING") : @"CONTACT"));
        BMDrawTrackingText([NSString stringWithFormat:@"%@ · %@", phase, net.label ?: @""], NSMakeRect(NSMinX(panel) + 14, NSMaxY(panel) - 24, 284, 14), [BMTheme labelFont:10], engine.severPull > 0.0 ? [BMTheme orange] : (engine.ultrasonicOn ? [BMTheme amber] : [BMTheme cyan]), 1.0, NSTextAlignmentLeft);
        BMDrawText([NSString stringWithFormat:@"%.2f W · %.0f ms · %.0f g · %.0f °C", p, t, f, engine.stageTempActual], NSMakeRect(NSMinX(panel) + 14, NSMinY(panel) + 21, 284, 14), [BMTheme monoFont:10 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentLeft);
        NSRect track = NSMakeRect(NSMinX(panel) + 14, NSMinY(panel) + 10, 284, 4);
        BMFillRoundedRect(track, 2, [BMTheme hairline], nil, 0);
        NSRect fill = NSMakeRect(NSMinX(track), NSMinY(track), NSWidth(track) * engine.bondProgress, 4);
        BMFillRoundedRect(fill, 2, [BMTheme amber], nil, 0);
    } else if (engine.state == BMMachineStateFault || engine.state == BMMachineStateEmergencyStop) {
        NSRect panel = NSMakeRect(NSMidX(b) - 170, NSMaxY(b) - 84, 340, 42);
        BMFillRoundedRect(panel, 8.0, [[BMTheme red] colorWithAlphaComponent:0.20], [[BMTheme red] colorWithAlphaComponent:0.75], 1.2);
        BMDrawTrackingText(engine.state == BMMachineStateEmergencyStop ? @"EMERGENCY STOP" : @"BOND FAULT", NSMakeRect(NSMinX(panel) + 14, NSMidY(panel) + 1, 312, 15), [BMTheme labelFont:11], [BMTheme red], 1.1, NSTextAlignmentCenter);
        BMDrawText(engine.hintMessage, NSMakeRect(NSMinX(panel) + 10, NSMinY(panel) + 6, 320, 13), [BMTheme textFont:10 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentCenter);
    }
}

- (void)drawFreeformToolbarWithEngine:(BMSimulationEngine *)engine sample:(BMSample *)sample {
    NSRect bar = [self freeformToolbarRect];
    BMFillRoundedRect(NSInsetRect(bar, 0.0, -3.0), 11.0, [[NSColor blackColor] colorWithAlphaComponent:0.32], nil, 0);
    BMFillRoundedRect(bar, 9.0, [[BMTheme colorWithHex:@"080B0F"] colorWithAlphaComponent:0.86], [[NSColor whiteColor] colorWithAlphaComponent:0.14], 1.0);
    NSArray<NSString *> *titles = @[@"SELECT", @"PLACE", @"REMOVE"];
    NSArray<NSString *> *keys = @[@"V", @"P", @"R"];
    NSArray<NSColor *> *cols = @[[BMTheme amber], [BMTheme green], [BMTheme red]];
    for (NSInteger t = 0; t < 3; t++) {
        NSRect seg = [self toolbarRectForTool:(BMFreeformTool)t];
        BOOL sel = (self.freeformTool == (BMFreeformTool)t);
        NSColor *c = cols[t];
        if (sel) {
            BMFillRoundedRect(seg, 6.0, [c colorWithAlphaComponent:0.18], [c colorWithAlphaComponent:0.85], 1.1);
        } else {
            BMFillRoundedRect(seg, 6.0, [[NSColor whiteColor] colorWithAlphaComponent:0.035], nil, 0);
        }
        NSColor *tc = sel ? c : [[BMTheme textDim] colorWithAlphaComponent:0.9];
        [c setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(NSMinX(seg) + 8, NSMidY(seg) - 2.5, 5, 5)] fill];
        BMDrawTrackingText(titles[t], NSMakeRect(NSMinX(seg) + 17, NSMinY(seg), NSWidth(seg) - 36, NSHeight(seg)), [BMTheme labelFont:8.5], tc, 0.8, NSTextAlignmentLeft);
        NSRect cap = NSMakeRect(NSMaxX(seg) - 21, NSMidY(seg) - 7, 15, 14);
        BMFillRoundedRect(cap, 3.0, [[NSColor whiteColor] colorWithAlphaComponent:sel ? 0.14 : 0.06], [[NSColor whiteColor] colorWithAlphaComponent:0.18], 0.8);
        BMDrawText(keys[t], cap, [BMTheme monoFont:7.5 weight:NSFontWeightSemibold], tc, NSTextAlignmentCenter);
    }
    // Contact counter pill above the toolbar
    NSString *count = [NSString stringWithFormat:@"%ld / %ld CONTACTS", (long)sample.nets.count, (long)[BMMachineLimits maxFreeformContacts]];
    NSRect pill = NSMakeRect(NSMidX(bar) - 64, NSMaxY(bar) + 6.0, 128, 17);
    BMFillRoundedRect(pill, 8.5, [[BMTheme colorWithHex:@"080B0F"] colorWithAlphaComponent:0.74], [[NSColor whiteColor] colorWithAlphaComponent:0.10], 0.8);
    BMDrawTrackingText(count, pill, [BMTheme labelFont:7.5], [BMTheme textDim], 0.8, NSTextAlignmentCenter);
}

- (void)drawPlacementGhostWithEngine:(BMSimulationEngine *)engine sample:(BMSample *)sample {
    if (!self.mouseInside) return;
    CGPoint mm = [self mmForViewPoint:self.hoverPoint];
    NSString *issue = [engine freeformPlacementIssueAtPointMM:mm];
    BOOL valid = (issue.length == 0);
    NSColor *tint = valid ? [BMTheme green] : [BMTheme red];
    CGFloat s = [self scale];

    NSPoint p = [self viewPointForMM:mm];
    CGFloat pw = [BMMachineLimits freeformChipPadWidthMM] * s;
    CGFloat ph = [BMMachineLimits freeformChipPadHeightMM] * s;
    NSRect chip = NSMakeRect(p.x - pw / 2.0, p.y - ph / 2.0, pw, ph);

    // Ghost stitch and line pads with a dashed wire route
    CGFloat dieW = sample.dieWidthMM;
    CGFloat sign = mm.x < 0 ? -1.0 : 1.0;
    NSPoint stitchP = [self viewPointForMM:CGPointMake(sign * (dieW / 2.0 + [BMMachineLimits freeformStitchOffsetMM]), mm.y)];
    NSPoint lineP = [self viewPointForMM:CGPointMake(sign * (dieW / 2.0 + [BMMachineLimits freeformLineOffsetMM]), mm.y)];
    NSRect stitchR = NSMakeRect(stitchP.x - 0.08 * s, stitchP.y - 0.11 * s, 0.16 * s, 0.22 * s);
    NSRect lineR = NSMakeRect(lineP.x - 0.10 * s, lineP.y - 0.13 * s, 0.20 * s, 0.26 * s);
    NSBezierPath *route = [NSBezierPath bezierPath];
    [route moveToPoint:p];
    [route lineToPoint:stitchP];
    [route lineToPoint:lineP];
    CGFloat dash[2] = {4.0, 3.5};
    [route setLineDash:dash count:2 phase:0];
    [[tint colorWithAlphaComponent:valid ? 0.55 : 0.30] setStroke];
    route.lineWidth = 1.1;
    [route stroke];
    BMFillRoundedRect(NSInsetRect(stitchR, -1, -1), 2.5, [[BMTheme gold] colorWithAlphaComponent:0.10], [tint colorWithAlphaComponent:valid ? 0.55 : 0.30], 1.0);
    BMFillRoundedRect(NSInsetRect(lineR, -1, -1), 2.5, [[BMTheme gold] colorWithAlphaComponent:0.10], [tint colorWithAlphaComponent:valid ? 0.55 : 0.30], 1.0);
    // Ghost chip pad
    BMFillRoundedRect(NSInsetRect(chip, -2, -2), 4.0, [tint colorWithAlphaComponent:0.20], [tint colorWithAlphaComponent:0.95], 1.6);
    NSBezierPath *cross = [NSBezierPath bezierPath];
    [cross moveToPoint:NSMakePoint(p.x - 9, p.y)]; [cross lineToPoint:NSMakePoint(p.x + 9, p.y)];
    [cross moveToPoint:NSMakePoint(p.x, p.y - 9)]; [cross lineToPoint:NSMakePoint(p.x, p.y + 9)];
    [[tint colorWithAlphaComponent:0.85] setStroke];
    cross.lineWidth = 1.0;
    [cross stroke];

    // Callout with coordinates or the placement issue
    NSString *label = valid ? [NSString stringWithFormat:@"%@ · X %+.2f · Y %+.2f mm", [engine nextFreeformLabel] ?: @"P1", mm.x, mm.y] : issue;
    NSFont *f = [BMTheme monoFont:9.5 weight:NSFontWeightMedium];
    NSDictionary *attrs = @{NSFontAttributeName: f};
    CGFloat tw = [label sizeWithAttributes:attrs].width + 20;
    CGFloat bx = p.x + 16, by = p.y + 16;
    if (bx + tw > NSMaxX(self.bounds) - 8) bx = p.x - tw - 16;
    if (by + 24 > NSMaxY(self.bounds) - 8) by = p.y - 24 - 16;
    if (bx < 8) bx = 8;
    if (by < 8) by = 8;
    NSRect tipR = NSMakeRect(bx, by, tw, 24);
    BMFillRoundedRect(tipR, 6.0, [[BMTheme colorWithHex:@"080B0F"] colorWithAlphaComponent:0.92], [tint colorWithAlphaComponent:0.75], 1.0);
    BMDrawText(label, NSMakeRect(bx + 10, by, tw - 20, 24), f, valid ? [BMTheme text] : [BMTheme red], NSTextAlignmentLeft);
}

- (void)drawHoverForPad:(BMPad *)pad atPoint:(NSPoint)p {
    NSRect b = self.bounds;
    BOOL removeMode = [self isFreeformActive] && self.freeformTool == BMFreeformToolRemove;
    NSString *state = pad.bonded ? @"BONDED" : @"OPEN";
    NSString *line1 = removeMode ? [NSString stringWithFormat:@"Remove %@?", pad.label] : [NSString stringWithFormat:@"%@ · %@", pad.label, pad.metal];
    NSString *line2 = removeMode
        ? [NSString stringWithFormat:@"%@ side · click to remove · %@", pad.lineSide ? @"LINE" : @"CHIP", state]
        : [NSString stringWithFormat:@"%@ · %@ side · %@", pad.lineSide ? @"LINE" : @"CHIP", state, pad.bonded ? [NSString stringWithFormat:@"Q %.0f%%", pad.bondQuality] : @"READY"];
    NSColor *accent = removeMode ? [BMTheme red] : [BMTheme amber];
    CGFloat w = removeMode ? 224 : 190, h = 44;
    CGFloat x = p.x + 16, y = p.y + 16;
    if (x + w > NSMaxX(b) - 8) x = p.x - w - 16;
    if (y + h > NSMaxY(b) - 8) y = p.y - h - 16;
    if (x < 8) x = 8;
    if (y < 8) y = 8;
    NSRect r = NSMakeRect(x, y, w, h);
    BMFillRoundedRect(r, 7, [[BMTheme colorWithHex:@"080B0F"] colorWithAlphaComponent:0.92], [accent colorWithAlphaComponent:0.45], 1.0);
    BMDrawText(line1, NSMakeRect(x + 10, y + 22, w - 20, 14), [BMTheme monoFont:10 weight:NSFontWeightSemibold], accent, NSTextAlignmentLeft);
    BMDrawText(line2, NSMakeRect(x + 10, y + 7, w - 20, 13), [BMTheme monoFont:8.5 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
}

@end
