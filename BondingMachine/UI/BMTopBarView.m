#import "BMTopBarView.h"
#import "BMTheme.h"
#import "BMUIKit.h"
#import "BMAccessibility.h"
#import <math.h>

static const CGFloat BMTabStartX = 336.0;
static const CGFloat BMTabWidth = 102.0;
static const CGFloat BMTabHeight = 56.0;

@interface BMTopBarView ()
@property (nonatomic, assign) NSInteger hoverTab;
@property (nonatomic, assign) NSInteger hoverButton; // 0 none, 1 focus, 2 help, 3 operator
@property (nonatomic, strong, nullable) NSTrackingArea *tracking;
@end

@implementation BMTopBarView

+ (NSArray<NSString *> *)tabTitles {
    return @[@"Machine", @"Bonder", @"Inspection", @"Cryostat", @"Recipes"];
}

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _selectedTab = 1;
        _clockText = @"14:32:08";
        _operatorName = @"LAB-OP";
        _hoverTab = -1;
        _hoverButton = 0;
    }
    return self;
}

- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }

- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (self.tracking) [self removeTrackingArea:self.tracking];
    self.tracking = [[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect owner:self userInfo:nil];
    [self addTrackingArea:self.tracking];
}

- (NSRect)tabRect:(NSInteger)i {
    return NSMakeRect(BMTabStartX + i * BMTabWidth, 0, BMTabWidth, BMTabHeight);
}
- (NSRect)focusRect { return NSMakeRect(NSWidth(self.bounds) - 138, 14, 96, 28); }
- (NSRect)helpRect { return NSMakeRect(NSWidth(self.bounds) - 34, 15, 26, 26); }
- (NSRect)operatorRect { return NSMakeRect(NSWidth(self.bounds) - 238, 16, 92, 24); }

- (void)mouseMoved:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    NSInteger tab = -1;
    for (NSInteger i = 0; i < 5; i++) if (NSPointInRect(p, [self tabRect:i])) tab = i;
    NSInteger button = 0;
    if (NSPointInRect(p, [self focusRect])) button = 1;
    else if (NSPointInRect(p, [self helpRect])) button = 2;
    else if (NSPointInRect(p, [self operatorRect])) button = 3;
    if (tab != self.hoverTab || button != self.hoverButton) {
        self.hoverTab = tab;
        self.hoverButton = button;
        [self setNeedsDisplay:YES];
    }
}
- (void)mouseExited:(NSEvent *)event {
    if (self.hoverTab != -1 || self.hoverButton != 0) {
        self.hoverTab = -1;
        self.hoverButton = 0;
        [self setNeedsDisplay:YES];
    }
}
- (void)mouseDown:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    for (NSInteger i = 0; i < 5; i++) {
        if (NSPointInRect(p, [self tabRect:i])) {
            if (self.onSelectTab) self.onSelectTab(i);
            return;
        }
    }
    if (NSPointInRect(p, [self focusRect])) {
        if (self.onFocus) self.onFocus();
        return;
    }
    if (NSPointInRect(p, [self helpRect])) {
        if (self.onHelp) self.onHelp();
        return;
    }
    if (NSPointInRect(p, [self operatorRect])) {
        if (self.onPreferences) self.onPreferences();
        return;
    }
    [self.window performWindowDragWithEvent:event];
}

#pragma mark - Accessibility

- (BOOL)isAccessibilityElement { return NO; }
- (NSArray *)accessibilityChildren {
    NSMutableArray *children = [NSMutableArray array];
    NSArray<NSString *> *tabs = [BMTopBarView tabTitles];
    NSArray<NSString *> *tabIds = @[@"tab.machine", @"tab.bonder", @"tab.inspection", @"tab.cryostat", @"tab.recipes"];
    for (NSInteger i = 0; i < (NSInteger)tabs.count; i++) {
        BOOL selected = (i == self.selectedTab);
        BMAccessibilityElement *el = BMMakeAXButton(tabs[i], tabIds[(NSUInteger)i], BMScreenRectFromViewRect(self, [self tabRect:i]), ^BOOL{
            if (self.onSelectTab) { self.onSelectTab(i); return YES; }
            return NO;
        });
        el.bmValue = selected ? @"Selected" : @"Not selected";
        [children addObject:el];
    }
    BMAccessibilityElement *clock = BMMakeAXStaticText(self.clockText, @"topbar.clock", BMScreenRectFromViewRect(self, NSMakeRect(NSWidth(self.bounds) - 330, 18, 86, 20)));
    [children addObject:clock];

    NSString *opLabel = [NSString stringWithFormat:@"Operator · %@", self.operatorName ?: @"LAB"];
    BMAccessibilityElement *op = BMMakeAXButton(opLabel, @"topbar.operator", BMScreenRectFromViewRect(self, [self operatorRect]), ^BOOL{
        if (self.onPreferences) { self.onPreferences(); return YES; }
        return NO;
    });
    [children addObject:op];

    BOOL focus = self.focusMode;
    BMAccessibilityElement *focusEl = BMMakeAXButton(focus ? @"Exit Focus" : @"Focus", @"topbar.focus", BMScreenRectFromViewRect(self, [self focusRect]), ^BOOL{
        if (self.onFocus) { self.onFocus(); return YES; }
        return NO;
    });
    focusEl.bmValue = focus ? @"On" : @"Off";
    [children addObject:focusEl];

    BMAccessibilityElement *help = BMMakeAXButton(@"Help", @"topbar.help", BMScreenRectFromViewRect(self, [self helpRect]), ^BOOL{
        if (self.onHelp) { self.onHelp(); return YES; }
        return NO;
    });
    [children addObject:help];
    return BMAccessibilityCacheChildren(self, children);
}

- (id)accessibilityHitTest:(NSPoint)point {
    id hit = BMAccessibilityVirtualHitTest(self, point);
    if (hit) return hit;
    return [super accessibilityHitTest:point];
}

- (void)drawTabIcon:(NSInteger)tab inRect:(NSRect)r color:(NSColor *)color {
    [color setStroke];
    [color setFill];
    NSPoint c = NSMakePoint(NSMidX(r), NSMidY(r));
    CGFloat s = 5.2;
    if (tab == 0) {
        // cube
        NSBezierPath *p = [NSBezierPath bezierPath];
        [p moveToPoint:NSMakePoint(c.x, c.y + s)];
        [p lineToPoint:NSMakePoint(c.x + s, c.y + s * 0.5)];
        [p lineToPoint:NSMakePoint(c.x + s, c.y - s * 0.5)];
        [p lineToPoint:NSMakePoint(c.x, c.y - s)];
        [p lineToPoint:NSMakePoint(c.x - s, c.y - s * 0.5)];
        [p lineToPoint:NSMakePoint(c.x - s, c.y + s * 0.5)];
        [p closePath];
        p.lineWidth = 1.25;
        [p stroke];
        NSBezierPath *in = [NSBezierPath bezierPath];
        [in moveToPoint:NSMakePoint(c.x, c.y + s)];
        [in lineToPoint:NSMakePoint(c.x, c.y)];
        [in lineToPoint:NSMakePoint(c.x + s, c.y - s * 0.5)];
        [in moveToPoint:NSMakePoint(c.x, c.y)];
        [in lineToPoint:NSMakePoint(c.x - s, c.y - s * 0.5)];
        in.lineWidth = 1.1;
        [in stroke];
    } else if (tab == 1) {
        // wedge tool over pad
        NSBezierPath *p = [NSBezierPath bezierPath];
        [p moveToPoint:NSMakePoint(c.x - 1.5, c.y + s)];
        [p lineToPoint:NSMakePoint(c.x + 1.5, c.y + s)];
        [p lineToPoint:NSMakePoint(c.x + 0.8, c.y - 1.0)];
        [p lineToPoint:NSMakePoint(c.x - 0.8, c.y - 1.0)];
        [p closePath];
        p.lineWidth = 1.2;
        [p stroke];
        NSRect pad = NSMakeRect(c.x - s, c.y - s + 1.2, s * 2, 2.6);
        BMFillRoundedRect(pad, 1.2, color, nil, 0);
        NSBezierPath *arc = [NSBezierPath bezierPath];
        [arc appendBezierPathWithArcWithCenter:NSMakePoint(c.x - 2.4, c.y + 0.2) radius:4.2 startAngle:10 endAngle:170 clockwise:NO];
        arc.lineWidth = 1.1;
        [arc stroke];
    } else if (tab == 2) {
        // magnifier with check
        NSBezierPath *o = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - 4.6, c.y - 4.6, 8.2, 8.2)];
        o.lineWidth = 1.3;
        [o stroke];
        NSBezierPath *h = [NSBezierPath bezierPath];
        [h moveToPoint:NSMakePoint(c.x + 2.2, c.y - 2.2)];
        [h lineToPoint:NSMakePoint(c.x + 5.4, c.y - 5.4)];
        h.lineWidth = 1.6;
        h.lineCapStyle = NSLineCapStyleRound;
        [h stroke];
        NSBezierPath *ck = [NSBezierPath bezierPath];
        [ck moveToPoint:NSMakePoint(c.x - 2.4, c.y + 0.1)];
        [ck lineToPoint:NSMakePoint(c.x - 0.6, c.y - 1.7)];
        [ck lineToPoint:NSMakePoint(c.x + 2.0, c.y + 1.5)];
        ck.lineWidth = 1.3;
        ck.lineCapStyle = NSLineCapStyleRound;
        ck.lineJoinStyle = NSLineJoinStyleRound;
        [ck stroke];
    } else if (tab == 3) {
        // snowflake / cryo
        for (NSInteger i = 0; i < 3; i++) {
            CGFloat a = i * M_PI / 3.0 + M_PI / 2.0;
            NSBezierPath *l = [NSBezierPath bezierPath];
            [l moveToPoint:NSMakePoint(c.x - cos(a) * s, c.y - sin(a) * s)];
            [l lineToPoint:NSMakePoint(c.x + cos(a) * s, c.y + sin(a) * s)];
            l.lineWidth = 1.25;
            l.lineCapStyle = NSLineCapStyleRound;
            [l stroke];
        }
        NSBezierPath *o = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - 1.7, c.y - 1.7, 3.4, 3.4)];
        [o fill];
    } else {
        // recipe list
        for (NSInteger i = 0; i < 3; i++) {
            CGFloat y = c.y + s - 1.0 - i * 4.2;
            NSBezierPath *dot = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - s, y - 1.0, 2.0, 2.0)];
            [dot fill];
            NSBezierPath *l = [NSBezierPath bezierPath];
            [l moveToPoint:NSMakePoint(c.x - 1.8, y)];
            [l lineToPoint:NSMakePoint(c.x + s, y)];
            l.lineWidth = 1.3;
            l.lineCapStyle = NSLineCapStyleRound;
            [l stroke];
        }
    }
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMFillGradient(b, @[[BMTheme colorWithHex:@"191E25"], [BMTheme colorWithHex:@"111419"]], -90);
    [[[NSColor whiteColor] colorWithAlphaComponent:0.035] setFill];
    BMFillRect(NSMakeRect(0, 0, NSWidth(b), 1));
    [[BMTheme hairline] setFill];
    BMFillRect(NSMakeRect(0, NSHeight(b) - 1, NSWidth(b), 1));

    // Screenshot-only traffic lights
    if (self.screenshotMode) {
        NSArray<NSColor *> *cols = @[[BMTheme colorWithHex:@"FF5F57"], [BMTheme colorWithHex:@"FEBC2E"], [BMTheme colorWithHex:@"28C840"]];
        for (NSInteger i = 0; i < 3; i++) {
            NSPoint c = NSMakePoint(22 + i * 20, 28);
            NSRect r = NSMakeRect(c.x - 6.5, c.y - 6.5, 13, 13);
            [cols[i] setFill];
            [[NSBezierPath bezierPathWithOvalInRect:r] fill];
            [[[NSColor blackColor] colorWithAlphaComponent:0.25] setStroke];
            NSBezierPath *edge = [NSBezierPath bezierPathWithOvalInRect:r];
            edge.lineWidth = 0.8;
            [edge stroke];
            [[[NSColor whiteColor] colorWithAlphaComponent:0.28] setFill];
            [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - 4.2, c.y + 0.8, 5.0, 2.6)] fill];
        }
    }

    // App mark
    NSRect mark = NSMakeRect(86, 13, 30, 30);
    NSBezierPath *mp = [NSBezierPath bezierPathWithRoundedRect:mark xRadius:8 yRadius:8];
    NSGradient *mg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"3A3F78"], [BMTheme colorWithHex:@"5B3F7E"], [BMTheme colorWithHex:@"1B2230"]]];
    [mg drawInBezierPath:mp angle:-55];
    [[[BMTheme amber] colorWithAlphaComponent:0.9] setStroke];
    NSBezierPath *loop = [NSBezierPath bezierPath];
    [loop moveToPoint:NSMakePoint(95, 33)];
    [loop curveToPoint:NSMakePoint(108, 33) controlPoint1:NSMakePoint(97, 17) controlPoint2:NSMakePoint(105, 18)];
    loop.lineWidth = 1.8;
    loop.lineCapStyle = NSLineCapStyleRound;
    [loop stroke];
    [[BMTheme gold] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(92.5, 30.5, 5, 5)] fill];
    [[BMTheme aluminium] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(105.5, 30.5, 5, 5)] fill];
    [[[BMTheme amber] colorWithAlphaComponent:0.95] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(104.5, 17.5, 6, 6)] fill];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.22] setStroke];
    mp.lineWidth = 1.0;
    [mp stroke];

    // Wordmark
    BMDrawTrackingText(@"BONDING MACHINE", NSMakeRect(126, 12, 230, 18), [BMTheme displayFont:14.5 weight:NSFontWeightBold], [BMTheme text], 2.2, NSTextAlignmentLeft);
    BMDrawTrackingText(@"THERMOSONIC WEDGE BONDER · BM-01", NSMakeRect(126, 31, 230, 12), [BMTheme labelFont:8], [BMTheme textDim], 1.15, NSTextAlignmentLeft);

    // Tabs
    NSArray<NSString *> *tabs = [BMTopBarView tabTitles];
    for (NSInteger i = 0; i < (NSInteger)tabs.count; i++) {
        NSRect tr = [self tabRect:i];
        BOOL selected = (i == self.selectedTab);
        BOOL hover = (i == self.hoverTab);
        if (selected) {
            NSGradient *sg = [[NSGradient alloc] initWithColors:@[[[BMTheme amber] colorWithAlphaComponent:0.0], [[BMTheme amber] colorWithAlphaComponent:0.09]]];
            [sg drawInRect:NSInsetRect(tr, 4, 6) angle:-90];
        } else if (hover) {
            BMFillRoundedRect(NSInsetRect(tr, 4, 6), 7, [[NSColor whiteColor] colorWithAlphaComponent:0.045], nil, 0);
        }
        NSColor *col = selected ? [BMTheme amber] : (hover ? [BMTheme text] : [BMTheme textDim]);
        NSRect iconR = NSMakeRect(NSMinX(tr) + 12, 20, 16, 16);
        [self drawTabIcon:i inRect:iconR color:col];
        BMDrawText(tabs[i], NSMakeRect(NSMinX(tr) + 32, 19, BMTabWidth - 36, 18), [BMTheme textFont:12.5 weight:selected ? NSFontWeightSemibold : NSFontWeightMedium], col, NSTextAlignmentLeft);
        if (selected) {
            BMFillRoundedRect(NSMakeRect(NSMinX(tr) + 12, NSHeight(b) - 4, BMTabWidth - 24, 2.5), 1.25, [BMTheme amber], nil, 0);
        }
    }

    // Clock
    BMDrawText(self.clockText, NSMakeRect(NSWidth(b) - 330, 18, 86, 20), [BMTheme monoFont:12.5 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentRight);

    // Operator chip
    NSRect op = [self operatorRect];
    BMFillRoundedRect(op, 12, self.hoverButton == 3 ? [[BMTheme panelHi] colorWithAlphaComponent:0.9] : [[BMTheme panel] colorWithAlphaComponent:0.7], [[BMTheme hairline] colorWithAlphaComponent:0.9], 1.0);
    [[BMTheme green] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(NSMinX(op) + 9, NSMidY(op) - 2.5, 5, 5)] fill];
    BMDrawTrackingText([NSString stringWithFormat:@"OP · %@", self.operatorName ?: @"LAB"], NSMakeRect(NSMinX(op) + 20, NSMinY(op) + 1, NSWidth(op) - 26, 22), [BMTheme labelFont:8.2], [BMTheme text], 0.7, NSTextAlignmentLeft);

    // Focus button
    NSRect fr = [self focusRect];
    BOOL focusActive = self.focusMode;
    NSColor *fc = focusActive ? [BMTheme amber] : (self.hoverButton == 1 ? [BMTheme text] : [BMTheme textDim]);
    BMFillRoundedRect(fr, 7, focusActive ? [[BMTheme amber] colorWithAlphaComponent:0.14] : (self.hoverButton == 1 ? [[NSColor whiteColor] colorWithAlphaComponent:0.06] : [[BMTheme panel] colorWithAlphaComponent:0.55]),
                      focusActive ? [[BMTheme amber] colorWithAlphaComponent:0.65] : [[BMTheme hairline] colorWithAlphaComponent:0.9], 1.0);
    // expand glyph
    NSRect gr = NSMakeRect(NSMinX(fr) + 10, NSMidY(fr) - 5, 10, 10);
    [fc setStroke];
    NSBezierPath *gl = [NSBezierPath bezierPath];
    [gl moveToPoint:NSMakePoint(NSMinX(gr), NSMinY(gr) + 3)]; [gl lineToPoint:NSMakePoint(NSMinX(gr), NSMinY(gr))]; [gl lineToPoint:NSMakePoint(NSMinX(gr) + 3, NSMinY(gr))];
    [gl moveToPoint:NSMakePoint(NSMaxX(gr) - 3, NSMinY(gr))]; [gl lineToPoint:NSMakePoint(NSMaxX(gr), NSMinY(gr))]; [gl lineToPoint:NSMakePoint(NSMaxX(gr), NSMinY(gr) + 3)];
    [gl moveToPoint:NSMakePoint(NSMinX(gr), NSMaxY(gr) - 3)]; [gl lineToPoint:NSMakePoint(NSMinX(gr), NSMaxY(gr))]; [gl lineToPoint:NSMakePoint(NSMinX(gr) + 3, NSMaxY(gr))];
    [gl moveToPoint:NSMakePoint(NSMaxX(gr) - 3, NSMaxY(gr))]; [gl lineToPoint:NSMakePoint(NSMaxX(gr), NSMaxY(gr))]; [gl lineToPoint:NSMakePoint(NSMaxX(gr), NSMaxY(gr) - 3)];
    gl.lineWidth = 1.2;
    [gl stroke];
    BMDrawText(focusActive ? @"Exit Focus" : @"Focus", NSMakeRect(NSMinX(fr) + 25, NSMinY(fr), NSWidth(fr) - 30, NSHeight(fr)), [BMTheme textFont:10.5 weight:NSFontWeightSemibold], fc, NSTextAlignmentLeft);

    // Help button
    NSRect hr = [self helpRect];
    if (self.hoverButton == 2) {
        [[[NSColor whiteColor] colorWithAlphaComponent:0.07] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:hr] fill];
    }
    [[[BMTheme textDim] colorWithAlphaComponent:0.8] setStroke];
    NSBezierPath *ho = [NSBezierPath bezierPathWithOvalInRect:NSInsetRect(hr, 3, 3)];
    ho.lineWidth = 1.2;
    [ho stroke];
    BMDrawText(@"?", hr, [BMTheme displayFont:13 weight:NSFontWeightSemibold], self.hoverButton == 2 ? [BMTheme text] : [BMTheme textDim], NSTextAlignmentCenter);
}

@end
