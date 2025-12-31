#import "BMStatusStripView.h"
#import "BMTheme.h"
#import "BMUIKit.h"
#import "BMAccessibility.h"
#import <math.h>

@implementation BMStatusStripView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _clockText = @"14:32:08";
        _guidedHints = YES;
    }
    return self;
}

- (BOOL)isFlipped { return YES; }

#pragma mark - Accessibility

- (BOOL)isAccessibilityElement { return NO; }

- (NSArray *)accessibilityChildren {
    BMSimulationEngine *e = self.engine;
    BMMachineState state = e ? e.state : BMMachineStateOff;
    NSString *stateText = e ? [e stateText] : @"OFF";
    if (e.estop) { state = BMMachineStateEmergencyStop; stateText = @"E-STOP"; }
    CGFloat W = NSWidth(self.bounds);
    NSMutableArray *children = [NSMutableArray array];
    BMAccessibilityElement *stateEl = BMMakeAXStaticText(stateText, @"status.state", BMScreenRectFromViewRect(self, NSMakeRect(32, 6, 110, 16)));
    stateEl.bmValue = stateText;
    [children addObject:stateEl];

    NSString *vac = [NSString stringWithFormat:@"%.1f inHg", e ? e.vacuumInHg : 0.0];
    [children addObject:BMMakeAXStaticTextLabeled(@"VACUUM", vac, @"status.vacuum", BMScreenRectFromViewRect(self, NSMakeRect(148, 6, 130, 16)))];

    NSString *stage = [NSString stringWithFormat:@"%.0f °C", e ? e.stageTempActual : 22.0];
    [children addObject:BMMakeAXStaticTextLabeled(@"STAGE", stage, @"status.stage", BMScreenRectFromViewRect(self, NSMakeRect(300, 6, 110, 16)))];

    NSString *wire = (e && e.session) ? [NSString stringWithFormat:@"%@ %.0f µm", e.session.recipe.wireMaterial, e.session.recipe.wireDiameterUM] : @"—";
    [children addObject:BMMakeAXStaticTextLabeled(@"WIRE", wire, @"status.wire", BMScreenRectFromViewRect(self, NSMakeRect(430, 6, 120, 16)))];

    NSInteger closed = e && e.session ? e.session.closedNetCount : 0;
    NSInteger total = e && e.session ? (NSInteger)e.session.sample.nets.count : 0;
    NSString *nets = total > 0 ? [NSString stringWithFormat:@"%ld/%ld", (long)closed, (long)total] : @"—";
    [children addObject:BMMakeAXStaticTextLabeled(@"NETS", nets, @"status.nets", BMScreenRectFromViewRect(self, NSMakeRect(572, 6, 80, 16)))];

    NSString *hint = (self.guidedHints && e && e.hintMessage.length) ? e.hintMessage : @"";
    BMAccessibilityElement *hintEl = BMMakeAXStaticTextLabeled(@"Hint", hint, @"status.hint", BMScreenRectFromViewRect(self, NSMakeRect(668, 6, MAX(80.0, W - 16 - 80 - 16 - 668), 16)));
    hintEl.bmValue = hint;
    [children addObject:hintEl];

    [children addObject:BMMakeAXStaticText(self.clockText, @"status.clock", BMScreenRectFromViewRect(self, NSMakeRect(W - 96, 6, 80, 16)))];
    return BMAccessibilityCacheChildren(self, children);
}

- (id)accessibilityHitTest:(NSPoint)point {
    id hit = BMAccessibilityVirtualHitTest(self, point);
    if (hit) return hit;
    return [super accessibilityHitTest:point];
}

- (void)setEngine:(BMSimulationEngine *)engine {
    _engine = engine;
    [self setNeedsDisplay:YES];
}

- (CGFloat)drawMetricAtX:(CGFloat)x label:(NSString *)label value:(NSString *)value color:(NSColor *)color {
    NSDictionary *la = @{NSFontAttributeName: [BMTheme labelFont:8.5], NSForegroundColorAttributeName: [BMTheme textDim], NSKernAttributeName: @(1.0)};
    NSDictionary *va = @{NSFontAttributeName: [BMTheme monoFont:10.5 weight:NSFontWeightMedium], NSForegroundColorAttributeName: color};
    NSSize ls = [label sizeWithAttributes:la];
    NSSize vs = [value sizeWithAttributes:va];
    [label drawAtPoint:NSMakePoint(x, 8.5) withAttributes:la];
    [value drawAtPoint:NSMakePoint(x + ls.width + 7, 7.0) withAttributes:va];
    return x + ls.width + 7 + vs.width;
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMFillGradient(b, @[[BMTheme colorWithHex:@"0F1216"], [BMTheme colorWithHex:@"0A0C0F"]], -90);
    [[BMTheme hairline] setFill];
    BMFillRect(NSMakeRect(0, 0, NSWidth(b), 1));

    BMSimulationEngine *e = self.engine;
    BMMachineState state = e ? e.state : BMMachineStateOff;
    NSColor *stateColor = [BMTheme colorForState:state];
    NSString *stateText = e ? [e stateText] : @"OFF";
    if (e.estop) { state = BMMachineStateEmergencyStop; stateColor = [BMTheme red]; stateText = @"E-STOP"; }

    // state lamp
    NSPoint lamp = NSMakePoint(22, 14.5);
    if (state != BMMachineStateOff) BMDrawGlow(lamp, 10, stateColor, 0.45);
    [stateColor setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(lamp.x - 4, lamp.y - 4, 8, 8)] fill];
    [[[NSColor blackColor] colorWithAlphaComponent:0.5] setStroke];
    NSBezierPath *ring = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(lamp.x - 4, lamp.y - 4, 8, 8)];
    ring.lineWidth = 0.8;
    [ring stroke];
    BMDrawTrackingText(stateText, NSMakeRect(32, 6, 110, 16), [BMTheme labelFont:10], stateColor, 1.1, NSTextAlignmentLeft);

    CGFloat x = 148;
    // separators + metrics
    [[[BMTheme hairline] colorWithAlphaComponent:0.9] setFill];
    BMFillRect(NSMakeRect(x - 12, 7, 1, 14));

    BOOL vacOk = e && e.vacuumInHg >= 20.0;
    NSString *vac = [NSString stringWithFormat:@"%.1f inHg", e ? e.vacuumInHg : 0.0];
    x = [self drawMetricAtX:x label:@"VACUUM" value:vac color:vacOk ? [BMTheme cyan] : [BMTheme textDim]];
    x += 22;
    NSString *stage = [NSString stringWithFormat:@"%.0f °C", e ? e.stageTempActual : 22.0];
    NSColor *stageCol = (e && e.heaterOn) ? [BMTheme amber] : [BMTheme textDim];
    x = [self drawMetricAtX:x label:@"STAGE" value:stage color:stageCol];
    x += 22;
    NSString *wire = (e && e.session) ? [NSString stringWithFormat:@"%@ %.0f µm", e.session.recipe.wireMaterial, e.session.recipe.wireDiameterUM] : @"—";
    x = [self drawMetricAtX:x label:@"WIRE" value:wire color:[BMTheme text]];
    x += 22;
    NSInteger closed = e && e.session ? e.session.closedNetCount : 0;
    NSInteger total = e && e.session ? (NSInteger)e.session.sample.nets.count : 0;
    NSString *nets = total > 0 ? [NSString stringWithFormat:@"%ld/%ld", (long)closed, (long)total] : @"—";
    x = [self drawMetricAtX:x label:@"NETS" value:nets color:(total > 0 && closed == total) ? [BMTheme green] : [BMTheme text]];
    x += 22;

    // hint
    CGFloat clockW = 80;
    CGFloat clockX = NSWidth(b) - 16 - clockW;
    if (self.guidedHints && e && e.hintMessage.length) {
        CGFloat hintX = x + 6;
        CGFloat hintW = clockX - 16 - hintX;
        if (hintW > 80) {
            [[[BMTheme hairline] colorWithAlphaComponent:0.9] setFill];
            BMFillRect(NSMakeRect(x - 8, 7, 1, 14));
            BMDrawText(e.hintMessage, NSMakeRect(hintX, 6, hintW, 16), [BMTheme textFont:10.5 weight:NSFontWeightMedium], [[BMTheme amber] colorWithAlphaComponent:0.82], NSTextAlignmentLeft);
        }
    }
    BMDrawText(self.clockText, NSMakeRect(clockX, 6, clockW, 16), [BMTheme monoFont:10.5 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentRight);
}

@end
