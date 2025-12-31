#import "BMControls.h"
#import <math.h>

static CGFloat BMClampUnit(CGFloat v) { return fmax(0.0, fmin(1.0, v)); }

#pragma mark - BMLEDDisplay

@interface BMLEDDisplay ()
@property (nonatomic, assign) NSInteger digits;
@end

@implementation BMLEDDisplay
- (instancetype)initWithDigits:(NSInteger)digits unit:(NSString *)unit accent:(NSColor *)accent {
    self = [super initWithFrame:NSZeroRect];
    if (self) {
        _digits = digits;
        _digitCount = digits;
        _unit = [unit copy] ?: @"";
        _accent = accent ?: [BMTheme amber];
        _text = @"0";
        _enabled = YES;
        self.translatesAutoresizingMaskIntoConstraints = YES;
        [self setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
        [self setAccessibilityElement:YES];
    }
    return self;
}
- (NSString *)accessibilityRole { return NSAccessibilityStaticTextRole; }
- (id)accessibilityValue {
    NSString *t = self.text ?: @"";
    NSString *u = self.unit ?: @"";
    if (u.length) return [NSString stringWithFormat:@"%@ %@", t, u];
    return t;
}
- (BOOL)isAccessibilityEnabled { return self.enabled; }
- (NSSize)intrinsicContentSize {
    CGFloat unitW = [self.unit sizeWithAttributes:@{NSFontAttributeName: [BMTheme labelFont:9]}].width;
    return NSMakeSize(18 + self.digits * 13 + 8 + unitW + 8, 34);
}
- (void)setText:(NSString *)text {
    _text = [text copy] ?: @"";
    [self setNeedsDisplay:YES];
}
- (void)setUnit:(NSString *)unit {
    _unit = [unit copy] ?: @"";
    [self invalidateIntrinsicContentSize];
    [self setNeedsDisplay:YES];
}
- (void)setAccent:(NSColor *)accent {
    _accent = accent ?: [BMTheme amber];
    [self setNeedsDisplay:YES];
}
- (void)setEnabled:(BOOL)enabled {
    _enabled = enabled;
    [self setNeedsDisplay:YES];
}

- (void)drawSegmentMask:(uint8_t)mask rect:(NSRect)r color:(NSColor *)color width:(CGFloat)w glow:(BOOL)glow {
    CGFloat x = NSMinX(r), y = NSMinY(r), ww = NSWidth(r), hh = NSHeight(r);
    CGFloat t = w;
    NSArray<NSValue *> *segs = @[
        [NSValue valueWithPoint:NSMakePoint(x + t, y + hh)],           // a
        [NSValue valueWithPoint:NSMakePoint(x + ww, y + hh - t)],      // b
        [NSValue valueWithPoint:NSMakePoint(x + ww, y + t)],           // c
        [NSValue valueWithPoint:NSMakePoint(x + t, y)],                // d
        [NSValue valueWithPoint:NSMakePoint(x, y + t)],                // e
        [NSValue valueWithPoint:NSMakePoint(x, y + hh - t)],           // f
        [NSValue valueWithPoint:NSMakePoint(x + t, y + hh / 2.0)]      // g
    ];
    NSArray<NSValue *> *ends = @[
        [NSValue valueWithPoint:NSMakePoint(x + ww - t, y + hh)],
        [NSValue valueWithPoint:NSMakePoint(x + ww, y + hh / 2.0 + t)],
        [NSValue valueWithPoint:NSMakePoint(x + ww, y + hh / 2.0 - t)],
        [NSValue valueWithPoint:NSMakePoint(x + ww - t, y)],
        [NSValue valueWithPoint:NSMakePoint(x, y + hh / 2.0 - t)],
        [NSValue valueWithPoint:NSMakePoint(x, y + hh / 2.0 + t)],
        [NSValue valueWithPoint:NSMakePoint(x + ww - t, y + hh / 2.0)]
    ];
    for (NSInteger i = 0; i < 7; i++) {
        if (!(mask & (1 << i))) continue;
        NSBezierPath *p = [NSBezierPath bezierPath];
        p.lineCapStyle = NSLineCapStyleRound;
        p.lineJoinStyle = NSLineJoinStyleRound;
        [p moveToPoint:segs[i].pointValue];
        [p lineToPoint:ends[i].pointValue];
        if (glow) {
            [[color colorWithAlphaComponent:0.22] setStroke];
            p.lineWidth = t + 4.0;
            [p stroke];
        }
        [color setStroke];
        p.lineWidth = t;
        [p stroke];
    }
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMFillRoundedRect(b, 6.0, [BMTheme colorWithHex:@"080A0D"], [[NSColor whiteColor] colorWithAlphaComponent:0.08], 1.0);
    NSRect inner = NSInsetRect(b, 1.5, 1.5);
    BMFillRoundedRect(inner, 5.0, nil, [[BMTheme hairline] colorWithAlphaComponent:0.55], 1.0);

    NSColor *lit = self.enabled ? self.accent : [[BMTheme textDim] colorWithAlphaComponent:0.5];
    NSColor *ghost = [[BMTheme textDim] colorWithAlphaComponent:0.10];

    static const uint8_t map[10] = {63, 6, 91, 79, 102, 109, 125, 7, 127, 111};
    NSString *text = self.text.length ? self.text : @"0";
    CGFloat digitW = 8.0, digitH = 18.0, t = 2.1;
    CGFloat x = 11.0;
    CGFloat y = (NSHeight(b) - digitH) / 2.0 + 1.0;

    for (NSUInteger i = 0; i < text.length; i++) {
        unichar c = [text characterAtIndex:i];
        if (c >= '0' && c <= '9') {
            NSRect r = NSMakeRect(x, y, digitW, digitH);
            // ghost segments
            for (NSInteger s = 0; s < 7; s++) {
                [self drawSegmentMask:(uint8_t)(1 << s) rect:r color:ghost width:t glow:NO];
            }
            [self drawSegmentMask:map[c - '0'] rect:r color:lit width:t glow:self.enabled];
            x += digitW + 4.5;
        } else if (c == '.') {
            [lit setFill];
            NSRect dot = NSMakeRect(x - 2.5, y - 0.5, 2.6, 2.6);
            [[NSBezierPath bezierPathWithOvalInRect:dot] fill];
            x += 3.0;
        } else if (c == '-') {
            NSBezierPath *p = [NSBezierPath bezierPath];
            p.lineCapStyle = NSLineCapStyleRound;
            [p moveToPoint:NSMakePoint(x + 1.5, y + digitH / 2.0)];
            [p lineToPoint:NSMakePoint(x + digitW - 1.0, y + digitH / 2.0)];
            [lit setStroke];
            p.lineWidth = t;
            [p stroke];
            x += digitW + 4.5;
        } else if (c == ' ') {
            x += 6.0;
        } else {
            x += 6.0;
        }
    }
    if (self.unit.length) {
        NSFont *uf = [BMTheme labelFont:9];
        NSDictionary *attrs = @{NSFontAttributeName: uf, NSForegroundColorAttributeName: [[BMTheme textDim] colorWithAlphaComponent:0.95]};
        NSSize us = [self.unit sizeWithAttributes:attrs];
        [self.unit drawAtPoint:NSMakePoint(NSWidth(b) - us.width - 7.0, (NSHeight(b) - us.height) / 2.0 + 0.5) withAttributes:attrs];
    }
}
@end

#pragma mark - BMKnob

@interface BMKnob ()
@property (nonatomic, assign) BOOL tracking;
@property (nonatomic, assign) CGFloat dragStartY;
@property (nonatomic, assign) CGFloat dragStartValue;
@property (nonatomic, assign) NSInteger lastDetent;
@property (nonatomic, assign) BOOL focused;
@end

@implementation BMKnob
- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _minValue = 0; _maxValue = 1; _step = 0.01; _value = 0; _defaultValue = 0; _fineStep = 0.001;
        _enabled = YES;
        _accent = [BMTheme amber];
        self.translatesAutoresizingMaskIntoConstraints = YES;
        [self setAccessibilityElement:YES];
    }
    return self;
}
- (NSSize)intrinsicContentSize { return NSMakeSize(56, 56); }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)becomeFirstResponder { self.focused = YES; [self setNeedsDisplay:YES]; return [super becomeFirstResponder]; }
- (BOOL)resignFirstResponder { self.focused = NO; [self setNeedsDisplay:YES]; return [super resignFirstResponder]; }
- (NSString *)accessibilityRole { return NSAccessibilitySliderRole; }
- (id)accessibilityValue { return @(self.value); }
- (id)accessibilityMinValue { return @(self.minValue); }
- (id)accessibilityMaxValue { return @(self.maxValue); }
- (BOOL)isAccessibilityEnabled { return self.enabled; }
- (BOOL)accessibilityPerformPress {
    if (!self.enabled) return NO;
    [self applyValue:self.defaultValue haptic:YES];
    return YES;
}
- (BOOL)accessibilityPerformIncrement {
    if (!self.enabled) return NO;
    CGFloat amount = fmax(self.step, (self.maxValue - self.minValue) * 0.01);
    [self applyValue:self.value + amount haptic:YES];
    return YES;
}
- (BOOL)accessibilityPerformDecrement {
    if (!self.enabled) return NO;
    CGFloat amount = fmax(self.step, (self.maxValue - self.minValue) * 0.01);
    [self applyValue:self.value - amount haptic:YES];
    return YES;
}

- (void)setEnabled:(BOOL)enabled { _enabled = enabled; [self setNeedsDisplay:YES]; }
- (void)setAccent:(NSColor *)accent { _accent = accent ?: [BMTheme amber]; [self setNeedsDisplay:YES]; }

- (CGFloat)snap:(CGFloat)v {
    CGFloat clamped = fmax(self.minValue, fmin(self.maxValue, v));
    if (self.step > 0) {
        clamped = self.minValue + round((clamped - self.minValue) / self.step) * self.step;
        clamped = fmax(self.minValue, fmin(self.maxValue, clamped));
    }
    return clamped;
}
- (void)setValue:(CGFloat)value { [self setValue:value notify:NO]; }
- (void)setValue:(CGFloat)value notify:(BOOL)notify {
    CGFloat snapped = [self snap:value];
    if (fabs(snapped - _value) < 1e-9) return;
    _value = snapped;
    [self setNeedsDisplay:YES];
    if (notify && self.onChange) self.onChange(_value);
}
- (void)applyValue:(CGFloat)v haptic:(BOOL)haptic {
    CGFloat snapped = [self snap:v];
    NSInteger detent = (self.step > 0) ? (NSInteger)llround((snapped - self.minValue) / self.step) : 0;
    if (fabs(snapped - _value) > 1e-9) {
        _value = snapped;
        if (haptic && detent != self.lastDetent) {
            [[NSHapticFeedbackManager defaultPerformer] performFeedbackPattern:NSHapticFeedbackPatternAlignment performanceTime:NSHapticFeedbackPerformanceTimeNow];
        }
        self.lastDetent = detent;
        [self setNeedsDisplay:YES];
        if (self.onChange) self.onChange(_value);
    }
}

- (void)mouseDown:(NSEvent *)event {
    if (!self.enabled) return;
    [self.window makeFirstResponder:self];
    if (event.clickCount == 2) {
        [self applyValue:self.defaultValue haptic:YES];
        return;
    }
    self.tracking = YES;
    self.dragStartY = event.locationInWindow.y;
    self.dragStartValue = self.value;
    self.lastDetent = (self.step > 0) ? (NSInteger)llround((self.value - self.minValue) / self.step) : 0;
    [self setNeedsDisplay:YES];
}
- (void)mouseDragged:(NSEvent *)event {
    if (!self.tracking || !self.enabled) return;
    CGFloat dy = event.locationInWindow.y - self.dragStartY;
    CGFloat range = self.maxValue - self.minValue;
    CGFloat sensitivity = (range > 10.0) ? 0.75 : 0.008;
    if (event.modifierFlags & NSEventModifierFlagShift) sensitivity *= 0.18;
    CGFloat v = self.dragStartValue + dy * sensitivity;
    [self applyValue:v haptic:YES];
}
- (void)mouseUp:(NSEvent *)event {
    self.tracking = NO;
    [self setNeedsDisplay:YES];
}
- (void)scrollWheel:(NSEvent *)event {
    if (!self.enabled) return;
    CGFloat dy = event.scrollingDeltaY;
    if (event.hasPreciseScrollingDeltas) dy *= 0.18;
    CGFloat dir = dy >= 0 ? 1.0 : -1.0;
    CGFloat amount = fmax(self.step * 2.0, (self.maxValue - self.minValue) * 0.01);
    if (event.modifierFlags & NSEventModifierFlagShift) amount = self.step;
    [self applyValue:self.value + dir * amount haptic:YES];
}
- (void)keyDown:(NSEvent *)event {
    if (!self.enabled) return;
    unichar c = event.charactersIgnoringModifiers.length ? [event.charactersIgnoringModifiers characterAtIndex:0] : 0;
    CGFloat amount = fmax(self.step, (self.maxValue - self.minValue) * 0.01);
    if (event.modifierFlags & NSEventModifierFlagShift) amount = self.step;
    if (c == NSLeftArrowFunctionKey || c == NSDownArrowFunctionKey) {
        [self applyValue:self.value - amount haptic:YES];
    } else if (c == NSRightArrowFunctionKey || c == NSUpArrowFunctionKey) {
        [self applyValue:self.value + amount haptic:YES];
    } else {
        [super keyDown:event];
    }
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    NSPoint c = NSMakePoint(NSMidX(b), NSMidY(b));
    CGFloat R = MIN(NSWidth(b), NSHeight(b)) / 2.0 - 3.0;
    CGFloat alpha = self.enabled ? 1.0 : 0.38;

    // Shadow
    NSBezierPath *shadow = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - R - 1, c.y - R - 3, (R + 1) * 2, (R + 1) * 2)];
    [[[NSColor blackColor] colorWithAlphaComponent:0.45] setFill];
    [shadow fill];

    // Knurled rim
    for (NSInteger i = 0; i < 40; i++) {
        CGFloat a = (CGFloat)i / 40.0 * M_PI * 2.0;
        CGFloat r1 = R - 2.5, r2 = R + 1.0;
        NSBezierPath *tick = [NSBezierPath bezierPath];
        [tick moveToPoint:NSMakePoint(c.x + cos(a) * r1, c.y + sin(a) * r1)];
        [tick lineToPoint:NSMakePoint(c.x + cos(a) * r2, c.y + sin(a) * r2)];
        [[[NSColor whiteColor] colorWithAlphaComponent:(i % 2 == 0 ? 0.22 : 0.10) * alpha] setStroke];
        tick.lineWidth = 1.0;
        [tick stroke];
    }

    // Outer body
    NSRect outer = NSMakeRect(c.x - R, c.y - R, R * 2, R * 2);
    NSGradient *body = [[NSGradient alloc] initWithColors:@[[[BMTheme colorWithHex:@"4A515B"] colorWithAlphaComponent:alpha],
                                                              [[BMTheme colorWithHex:@"22272E"] colorWithAlphaComponent:alpha],
                                                              [[BMTheme colorWithHex:@"101317"] colorWithAlphaComponent:alpha]]];
    [body drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:outer] relativeCenterPosition:NSMakePoint(-0.35, 0.4)];

    // Cap
    CGFloat cr = R * 0.70;
    NSRect capRect = NSMakeRect(c.x - cr, c.y - cr, cr * 2, cr * 2);
    NSGradient *cap = [[NSGradient alloc] initWithColors:@[[[BMTheme colorWithHex:@"6E7782"] colorWithAlphaComponent:alpha],
                                                             [[BMTheme colorWithHex:@"2D333B"] colorWithAlphaComponent:alpha],
                                                             [[BMTheme colorWithHex:@"171B20"] colorWithAlphaComponent:alpha]]];
    [cap drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:capRect] relativeCenterPosition:NSMakePoint(-0.35, 0.45)];
    [[[NSColor blackColor] colorWithAlphaComponent:0.55] setStroke];
    NSBezierPath *capEdge = [NSBezierPath bezierPathWithOvalInRect:capRect];
    capEdge.lineWidth = 1.2;
    [capEdge stroke];

    // Value arc
    CGFloat t = (self.maxValue > self.minValue) ? (self.value - self.minValue) / (self.maxValue - self.minValue) : 0;
    t = BMClampUnit(t);
    CGFloat arcR = R - 1.0;
    NSBezierPath *track = [NSBezierPath bezierPath];
    [track appendBezierPathWithArcWithCenter:c radius:arcR startAngle:225 endAngle:-45 clockwise:YES];
    [[[BMTheme hairline] colorWithAlphaComponent:0.9] setStroke];
    track.lineWidth = 2.4;
    track.lineCapStyle = NSLineCapStyleRound;
    [track stroke];
    if (t > 0.002) {
        CGFloat endA = 225.0 - 270.0 * t;
        NSBezierPath *active = [NSBezierPath bezierPath];
        [active appendBezierPathWithArcWithCenter:c radius:arcR startAngle:225 endAngle:endA clockwise:YES];
        [[self.accent colorWithAlphaComponent:0.95 * alpha] setStroke];
        active.lineWidth = 2.4;
        active.lineCapStyle = NSLineCapStyleRound;
        [active stroke];
    }

    // Indicator
    CGFloat angle = (225.0 - 270.0 * t) * M_PI / 180.0;
    NSBezierPath *ind = [NSBezierPath bezierPath];
    ind.lineCapStyle = NSLineCapStyleRound;
    [ind moveToPoint:NSMakePoint(c.x + cos(angle) * cr * 0.20, c.y + sin(angle) * cr * 0.20)];
    [ind lineToPoint:NSMakePoint(c.x + cos(angle) * cr * 0.78, c.y + sin(angle) * cr * 0.78)];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.92 * alpha] setStroke];
    ind.lineWidth = 2.0;
    [ind stroke];
    [[self.accent colorWithAlphaComponent:0.95 * alpha] setFill];
    NSRect dot = NSMakeRect(c.x + cos(angle) * cr * 0.78 - 1.8, c.y + sin(angle) * cr * 0.78 - 1.8, 3.6, 3.6);
    [[NSBezierPath bezierPathWithOvalInRect:dot] fill];

    // Center highlight
    [[[NSColor whiteColor] colorWithAlphaComponent:0.10 * alpha] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - cr * 0.45, c.y + cr * 0.15, cr * 0.9, cr * 0.45)] fill];

    if (self.focused) {
        NSBezierPath *ring = [NSBezierPath bezierPathWithOvalInRect:NSInsetRect(outer, -2, -2)];
        [[[BMTheme amber] colorWithAlphaComponent:0.8] setStroke];
        ring.lineWidth = 1.5;
        [ring stroke];
    }
}
@end

#pragma mark - BMToggleSwitch

@implementation BMToggleSwitch
- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _enabled = YES; _accent = [BMTheme amber];
        self.translatesAutoresizingMaskIntoConstraints = YES;
        [self setAccessibilityElement:YES];
    }
    return self;
}
- (NSSize)intrinsicContentSize { return NSMakeSize(44, 24); }
- (BOOL)acceptsFirstResponder { return YES; }
- (NSString *)accessibilityRole { return NSAccessibilityCheckBoxRole; }
- (id)accessibilityValue { return @(self.on); }
- (BOOL)isAccessibilityEnabled { return self.enabled; }
- (BOOL)accessibilityPerformPress {
    if (!self.enabled) return NO;
    [self setOn:!self.on notify:YES];
    [[NSHapticFeedbackManager defaultPerformer] performFeedbackPattern:NSHapticFeedbackPatternAlignment performanceTime:NSHapticFeedbackPerformanceTimeNow];
    return YES;
}
- (void)setEnabled:(BOOL)enabled { _enabled = enabled; [self setNeedsDisplay:YES]; }
- (void)setOn:(BOOL)on { [self setOn:on notify:NO]; }
- (void)setOn:(BOOL)on notify:(BOOL)notify {
    if (_on == on) return;
    _on = on;
    [self setNeedsDisplay:YES];
    if (notify && self.onChange) self.onChange(_on);
}
- (void)mouseDown:(NSEvent *)event {
    if (!self.enabled) return;
    [self.window makeFirstResponder:self];
    [self setOn:!self.on notify:YES];
    [[NSHapticFeedbackManager defaultPerformer] performFeedbackPattern:NSHapticFeedbackPatternAlignment performanceTime:NSHapticFeedbackPerformanceTimeNow];
}
- (void)keyDown:(NSEvent *)event {
    if (!self.enabled) return;
    unichar c = event.charactersIgnoringModifiers.length ? [event.charactersIgnoringModifiers characterAtIndex:0] : 0;
    if (c == ' ' || c == NSRightArrowFunctionKey || c == NSLeftArrowFunctionKey) [self setOn:!self.on notify:YES];
    else [super keyDown:event];
}
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    CGFloat alpha = self.enabled ? 1.0 : 0.35;
    NSRect track = NSMakeRect(NSMidX(b) - 20, NSMidY(b) - 10, 40, 20);
    BMFillRoundedRect(track, 10, [[BMTheme colorWithHex:@"0A0C0F"] colorWithAlphaComponent:alpha],
                      [[NSColor whiteColor] colorWithAlphaComponent:0.10 * alpha], 1.0);
    if (self.on) {
        BMFillRoundedRect(NSInsetRect(track, 2, 2), 8, [self.accent colorWithAlphaComponent:0.22 * alpha], nil, 0);
    }
    CGFloat kx = self.on ? NSMaxX(track) - 11 : NSMinX(track) + 11;
    NSPoint c = NSMakePoint(kx, NSMidY(track));
    NSRect kr = NSMakeRect(c.x - 8, c.y - 8, 16, 16);
    if (self.on) {
        [[self.accent colorWithAlphaComponent:0.35] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(kr, -2, -2)] fill];
    }
    NSGradient *g = [[NSGradient alloc] initWithColors:@[[[BMTheme colorWithHex:@"D7DCE2"] colorWithAlphaComponent:alpha],
                                                          [[BMTheme colorWithHex:@"6E7681"] colorWithAlphaComponent:alpha],
                                                          [[BMTheme colorWithHex:@"343A42"] colorWithAlphaComponent:alpha]]];
    [g drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:kr] relativeCenterPosition:NSMakePoint(-0.3, 0.35)];
    [[[NSColor blackColor] colorWithAlphaComponent:0.5] setStroke];
    NSBezierPath *edge = [NSBezierPath bezierPathWithOvalInRect:kr];
    edge.lineWidth = 0.8;
    [edge stroke];
    if (self.on) {
        [[[NSColor whiteColor] colorWithAlphaComponent:0.5] setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - 3, c.y + 1, 6, 4)] fill];
    }
}
@end

#pragma mark - BMPushButton

@interface BMPushButton ()
@property (nonatomic, assign) BOOL pressed;
@property (nonatomic, assign) BOOL hovering;
@property (nonatomic, strong) NSTrackingArea *trackingArea;
@end

@implementation BMPushButton
- (instancetype)initWithTitle:(NSString *)title style:(BMPushButtonStyle)style {
    self = [super initWithFrame:NSZeroRect];
    if (self) {
        _title = [title copy];
        _style = style;
        _enabled = YES;
        self.translatesAutoresizingMaskIntoConstraints = YES;
        [self setAccessibilityElement:YES];
    }
    return self;
}
- (NSSize)intrinsicContentSize { return NSMakeSize(100, self.subtitle.length ? 42 : 30); }
- (BOOL)acceptsFirstResponder { return YES; }
- (NSString *)accessibilityRole { return NSAccessibilityButtonRole; }
- (NSString *)accessibilityLabel { return self.title; }
- (BOOL)isAccessibilityEnabled { return self.enabled; }
- (BOOL)accessibilityPerformPress {
    if (!self.enabled) return NO;
    if (self.holdBehavior) {
        if (self.onHoldBegan) self.onHoldBegan();
        __weak BMPushButton *ws = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.06 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            BMPushButton *s = ws;
            if (s && s.onHoldEnded) s.onHoldEnded();
        });
    } else {
        self.pressed = YES;
        [self setNeedsDisplay:YES];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            self.pressed = NO;
            [self setNeedsDisplay:YES];
        });
        if (self.onPress) self.onPress();
    }
    return YES;
}
- (void)setTitle:(NSString *)title { _title = [title copy]; [self setNeedsDisplay:YES]; }
- (void)setSubtitle:(NSString *)subtitle { _subtitle = [subtitle copy]; [self invalidateIntrinsicContentSize]; [self setNeedsDisplay:YES]; }
- (void)setEnabled:(BOOL)enabled { _enabled = enabled; [self setNeedsDisplay:YES]; }
- (void)setStyle:(BMPushButtonStyle)style { _style = style; [self setNeedsDisplay:YES]; }
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (self.trackingArea) [self removeTrackingArea:self.trackingArea];
    self.trackingArea = [[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect owner:self userInfo:nil];
    [self addTrackingArea:self.trackingArea];
}
- (void)mouseEntered:(NSEvent *)event { self.hovering = YES; [self setNeedsDisplay:YES]; }
- (void)mouseExited:(NSEvent *)event { self.hovering = NO; [self setNeedsDisplay:YES]; }

- (void)beginHold {
    if (self.holdBehavior) {
        if (self.onHoldBegan) self.onHoldBegan();
    }
}
- (void)endHold {
    if (self.holdBehavior) {
        if (self.onHoldEnded) self.onHoldEnded();
    }
}
- (void)mouseDown:(NSEvent *)event {
    if (!self.enabled) return;
    [self.window makeFirstResponder:self];
    self.pressed = YES;
    [self setNeedsDisplay:YES];
    if (self.holdBehavior) [self beginHold];
}
- (void)mouseUp:(NSEvent *)event {
    if (!self.pressed) return;
    self.pressed = NO;
    [self setNeedsDisplay:YES];
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    BOOL inside = NSPointInRect(p, self.bounds);
    if (self.holdBehavior) {
        [self endHold];
    } else if (inside && self.enabled) {
        if (self.onPress) self.onPress();
    }
}
- (void)keyDown:(NSEvent *)event {
    if (!self.enabled) return;
    unichar c = event.charactersIgnoringModifiers.length ? [event.charactersIgnoringModifiers characterAtIndex:0] : 0;
    if (c == ' ' || c == '\r' || c == 3) {
        if (self.holdBehavior) {
            if (!event.isARepeat) { self.pressed = YES; [self setNeedsDisplay:YES]; [self beginHold]; }
        } else if (!event.isARepeat) {
            self.pressed = YES; [self setNeedsDisplay:YES];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                self.pressed = NO; [self setNeedsDisplay:YES];
            });
            if (self.onPress) self.onPress();
        }
    } else {
        [super keyDown:event];
    }
}
- (void)keyUp:(NSEvent *)event {
    if (!self.enabled) return;
    unichar c = event.charactersIgnoringModifiers.length ? [event.charactersIgnoringModifiers characterAtIndex:0] : 0;
    if (self.holdBehavior && c == ' ') {
        self.pressed = NO; [self setNeedsDisplay:YES];
        [self endHold];
    } else {
        [super keyUp:event];
    }
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = NSInsetRect(self.bounds, 0.5, 0.5);
    CGFloat radius = MIN(8.0, NSHeight(b) / 2.0);
    NSColor *c1 = nil, *c2 = nil, *border = nil, *textColor = nil;
    switch (self.style) {
        case BMPushButtonStylePrimary:
            c1 = [BMTheme colorWithHex:@"FFC46B"]; c2 = [BMTheme amberDeep]; border = [BMTheme colorWithHex:@"FFE0A8"]; textColor = [BMTheme ink]; break;
        case BMPushButtonStyleDanger:
            c1 = [BMTheme colorWithHex:@"FF766E"]; c2 = [BMTheme colorWithHex:@"B92E28"]; border = [BMTheme colorWithHex:@"FFB0AA"]; textColor = [NSColor whiteColor]; break;
        case BMPushButtonStyleCyan:
            c1 = [BMTheme colorWithHex:@"8BE6FF"]; c2 = [BMTheme colorWithHex:@"239FCB"]; border = [BMTheme colorWithHex:@"C4F3FF"]; textColor = [BMTheme ink]; break;
        case BMPushButtonStyleGhost:
            c1 = [[BMTheme panelHi] colorWithAlphaComponent:0.4]; c2 = [[BMTheme panel] colorWithAlphaComponent:0.4]; border = [BMTheme hairline]; textColor = [BMTheme textDim]; break;
        default:
            c1 = [BMTheme colorWithHex:@"2C333C"]; c2 = [BMTheme colorWithHex:@"1A1F26"]; border = [BMTheme colorWithHex:@"3A424D"]; textColor = [BMTheme text]; break;
    }
    CGFloat alpha = self.enabled ? 1.0 : 0.38;
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:b xRadius:radius yRadius:radius];
    NSGradient *g = [[NSGradient alloc] initWithColors:@[[c1 colorWithAlphaComponent:alpha], [c2 colorWithAlphaComponent:alpha]]];
    [g drawInBezierPath:path angle:-90];
    if (self.hovering && self.enabled) {
        [[[NSColor whiteColor] colorWithAlphaComponent:0.08] setFill];
        [path fill];
    }
    if (self.pressed) {
        [[[NSColor blackColor] colorWithAlphaComponent:0.22] setFill];
        [path fill];
    }
    [[border colorWithAlphaComponent:0.65 * alpha] setStroke];
    path.lineWidth = 1.0;
    [path stroke];
    if (self.style == BMPushButtonStylePrimary || self.style == BMPushButtonStyleCyan) {
        NSRect hi = NSMakeRect(NSMinX(b) + 6, NSMaxY(b) - 2.2, NSWidth(b) - 12, 1.0);
        [[[NSColor whiteColor] colorWithAlphaComponent:0.55 * alpha] setFill];
        BMFillRect(hi);
    }
    CGFloat dy = self.pressed ? -1.0 : 0.0;
    if (self.subtitle.length) {
        BMDrawText(self.title, NSMakeRect(NSMinX(b), NSMidY(b) - 1 + dy, NSWidth(b), 18), [BMTheme displayFont:12 weight:NSFontWeightSemibold], [textColor colorWithAlphaComponent:alpha], NSTextAlignmentCenter);
        BMDrawText(self.subtitle, NSMakeRect(NSMinX(b), NSMinY(b) + 4 + dy, NSWidth(b), 14), [BMTheme textFont:9 weight:NSFontWeightMedium], [textColor colorWithAlphaComponent:0.62 * alpha], NSTextAlignmentCenter);
    } else {
        BMDrawText(self.title, NSMakeRect(NSMinX(b), NSMinY(b) + dy, NSWidth(b), NSHeight(b)), [BMTheme displayFont:11.5 weight:NSFontWeightSemibold], [textColor colorWithAlphaComponent:alpha], NSTextAlignmentCenter);
    }
    if (self.pressed && self.holdBehavior) {
        BMDrawGlow(NSMakePoint(NSMidX(b), NSMidY(b)), NSWidth(b) * 0.6, [BMTheme amber], 0.18);
    }
}
@end

#pragma mark - BMRotarySwitch

@implementation BMRotarySwitch
- (instancetype)initWithPositions:(NSArray<NSString *> *)positions {
    self = [super initWithFrame:NSZeroRect];
    if (self) {
        _positions = [positions copy] ?: @[@"1-2-2", @"1-1-2", @"1-2-1"];
        _selectedIndex = 0;
        _enabled = YES;
        _accent = [BMTheme amber];
        self.translatesAutoresizingMaskIntoConstraints = YES;
        [self setAccessibilityElement:YES];
    }
    return self;
}
- (NSSize)intrinsicContentSize { return NSMakeSize(106, 32); }
- (BOOL)acceptsFirstResponder { return YES; }
- (NSString *)accessibilityRole { return NSAccessibilityButtonRole; }
- (id)accessibilityValue {
    if (self.selectedIndex < 0 || self.selectedIndex >= (NSInteger)self.positions.count) return @"";
    return self.positions[(NSUInteger)self.selectedIndex];
}
- (BOOL)isAccessibilityEnabled { return self.enabled; }
- (void)cycleBy:(NSInteger)delta {
    NSInteger n = (NSInteger)self.positions.count;
    if (n == 0) return;
    NSInteger next = ((self.selectedIndex + delta) % n + n) % n;
    if (next == self.selectedIndex) return;
    [self setSelectedIndex:next];
    [[NSHapticFeedbackManager defaultPerformer] performFeedbackPattern:NSHapticFeedbackPatternAlignment performanceTime:NSHapticFeedbackPerformanceTimeNow];
    if (self.onChange) self.onChange(self.selectedIndex);
}
- (BOOL)accessibilityPerformPress {
    if (!self.enabled) return NO;
    [self cycleBy:1];
    return YES;
}
- (BOOL)accessibilityPerformIncrement {
    if (!self.enabled) return NO;
    [self cycleBy:1];
    return YES;
}
- (BOOL)accessibilityPerformDecrement {
    if (!self.enabled) return NO;
    [self cycleBy:-1];
    return YES;
}
- (void)setEnabled:(BOOL)enabled { _enabled = enabled; [self setNeedsDisplay:YES]; }
- (void)setSelectedIndex:(NSInteger)selectedIndex {
    if (self.positions.count == 0) return;
    _selectedIndex = ((selectedIndex % (NSInteger)self.positions.count) + (NSInteger)self.positions.count) % (NSInteger)self.positions.count;
    [self setNeedsDisplay:YES];
}
- (void)mouseDown:(NSEvent *)event {
    if (!self.enabled) return;
    [self.window makeFirstResponder:self];
    NSInteger next = (self.selectedIndex + 1) % (NSInteger)self.positions.count;
    if (event.modifierFlags & NSEventModifierFlagOption) next = (self.selectedIndex + (NSInteger)self.positions.count - 1) % (NSInteger)self.positions.count;
    if (next == self.selectedIndex) return;
    [self setSelectedIndex:next];
    [[NSHapticFeedbackManager defaultPerformer] performFeedbackPattern:NSHapticFeedbackPatternAlignment performanceTime:NSHapticFeedbackPerformanceTimeNow];
    if (self.onChange) self.onChange(self.selectedIndex);
}
- (void)scrollWheel:(NSEvent *)event {
    if (!self.enabled) return;
    NSInteger next = (self.selectedIndex + (event.scrollingDeltaY >= 0 ? 1 : -1) + (NSInteger)self.positions.count) % (NSInteger)self.positions.count;
    if (next != self.selectedIndex) {
        [self setSelectedIndex:next];
        if (self.onChange) self.onChange(self.selectedIndex);
    }
}
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    CGFloat alpha = self.enabled ? 1.0 : 0.4;
    BMFillRoundedRect(NSInsetRect(b, 0.5, 0.5), 6, [[BMTheme colorWithHex:@"0B0E12"] colorWithAlphaComponent:alpha], [[NSColor whiteColor] colorWithAlphaComponent:0.09 * alpha], 1.0);
    NSPoint c = NSMakePoint(NSMinX(b) + 17, NSMidY(b));
    NSRect kr = NSMakeRect(c.x - 11, c.y - 11, 22, 22);
    NSGradient *g = [[NSGradient alloc] initWithColors:@[[[BMTheme colorWithHex:@"6C7580"] colorWithAlphaComponent:alpha],
                                                          [[BMTheme colorWithHex:@"252A31"] colorWithAlphaComponent:alpha]]];
    [g drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:kr] relativeCenterPosition:NSMakePoint(-0.3, 0.35)];
    NSInteger n = MAX(1, (NSInteger)self.positions.count);
    CGFloat offset = (CGFloat)self.selectedIndex - (CGFloat)(n - 1) / 2.0;
    CGFloat angle = (90.0 + offset * 38.0) * M_PI / 180.0;
    NSBezierPath *ind = [NSBezierPath bezierPath];
    [ind moveToPoint:c];
    [ind lineToPoint:NSMakePoint(c.x + cos(angle) * 8.0, c.y + sin(angle) * 8.0)];
    [[[BMTheme amber] colorWithAlphaComponent:alpha] setStroke];
    ind.lineWidth = 1.8;
    ind.lineCapStyle = NSLineCapStyleRound;
    [ind stroke];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.7 * alpha] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - 1.5, c.y - 1.5, 3, 3)] fill];
    NSString *label = self.positions[self.selectedIndex];
    BMDrawText(label, NSMakeRect(NSMinX(b) + 34, NSMinY(b), NSWidth(b) - 40, NSHeight(b)), [BMTheme monoFont:11 weight:NSFontWeightSemibold], [[BMTheme text] colorWithAlphaComponent:alpha], NSTextAlignmentLeft);
}
@end

#pragma mark - BMLamp

@implementation BMLamp
- (instancetype)initWithColor:(NSColor *)color {
    self = [super initWithFrame:NSZeroRect];
    if (self) {
        _color = color ?: [BMTheme green];
        _on = NO;
        self.translatesAutoresizingMaskIntoConstraints = YES;
        [self setAccessibilityElement:YES];
    }
    return self;
}
- (NSSize)intrinsicContentSize { return NSMakeSize(14, 14); }
- (NSString *)accessibilityRole { return NSAccessibilityStaticTextRole; }
- (id)accessibilityValue { return self.on ? @"On" : @"Off"; }
- (void)setOn:(BOOL)on { _on = on; [self setNeedsDisplay:YES]; }
- (void)setColor:(NSColor *)color { _color = color ?: [BMTheme green]; [self setNeedsDisplay:YES]; }
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSPoint c = NSMakePoint(NSMidX(self.bounds), NSMidY(self.bounds));
    if (self.on) BMDrawGlow(c, 13, self.color, 0.55);
    NSRect r = NSMakeRect(c.x - 4.5, c.y - 4.5, 9, 9);
    NSColor *base = self.on ? self.color : [[BMTheme colorWithHex:@"2A3038"] colorWithAlphaComponent:0.9];
    NSGradient *g = [[NSGradient alloc] initWithColors:@[[[NSColor whiteColor] colorWithAlphaComponent:self.on ? 0.65 : 0.15],
                                                          base,
                                                          [base colorWithAlphaComponent:0.6]]];
    [g drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:r] relativeCenterPosition:NSMakePoint(-0.3, 0.4)];
    [[[NSColor blackColor] colorWithAlphaComponent:0.6] setStroke];
    NSBezierPath *edge = [NSBezierPath bezierPathWithOvalInRect:r];
    edge.lineWidth = 1.0;
    [edge stroke];
}
@end

#pragma mark - BMAnalogMeter

@implementation BMAnalogMeter
- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _minValue = 0; _maxValue = 30; _value = 0.5; _label = @"VACUUM"; _unit = @"inHg"; _decimals = 1;
        _accent = [BMTheme red];
        self.translatesAutoresizingMaskIntoConstraints = YES;
        [self setAccessibilityElement:YES];
    }
    return self;
}
- (NSSize)intrinsicContentSize { return NSMakeSize(104, 60); }
- (NSString *)accessibilityRole { return NSAccessibilityStaticTextRole; }
- (NSString *)accessibilityLabel {
    NSString *ext = [super accessibilityLabel];
    return ext.length ? ext : (self.label ?: @"");
}
- (id)accessibilityValue {
    CGFloat real = self.minValue + (self.maxValue - self.minValue) * BMClampUnit(self.value);
    return [NSString stringWithFormat:@"%.*f %@", (int)self.decimals, real, self.unit];
}
- (void)setValue:(CGFloat)value { _value = value; [self setNeedsDisplay:YES]; }
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMFillRoundedRect(NSInsetRect(b, 0.5, 0.5), 6, [BMTheme colorWithHex:@"0B0E12"], [[NSColor whiteColor] colorWithAlphaComponent:0.09], 1.0);
    NSPoint pivot = NSMakePoint(NSMidX(b), NSMinY(b) + 17);
    CGFloat R = MIN(NSWidth(b) * 0.42, NSHeight(b) * 0.62);
    NSBezierPath *arc = [NSBezierPath bezierPath];
    [arc appendBezierPathWithArcWithCenter:pivot radius:R startAngle:205 endAngle:-25 clockwise:YES];
    [[[BMTheme hairline] colorWithAlphaComponent:0.9] setStroke];
    arc.lineWidth = 1.4;
    [arc stroke];
    for (NSInteger i = 0; i <= 10; i++) {
        CGFloat a = (205.0 - 230.0 * (CGFloat)i / 10.0) * M_PI / 180.0;
        CGFloat r1 = R - (i % 5 == 0 ? 4.5 : 2.5);
        NSBezierPath *tick = [NSBezierPath bezierPath];
        [tick moveToPoint:NSMakePoint(pivot.x + cos(a) * r1, pivot.y + sin(a) * r1)];
        [tick lineToPoint:NSMakePoint(pivot.x + cos(a) * R, pivot.y + sin(a) * R)];
        [[[BMTheme textDim] colorWithAlphaComponent:i % 5 == 0 ? 0.8 : 0.4] setStroke];
        tick.lineWidth = 1.0;
        [tick stroke];
    }
    CGFloat t = BMClampUnit(self.value);
    CGFloat na = (205.0 - 230.0 * t) * M_PI / 180.0;
    NSBezierPath *needle = [NSBezierPath bezierPath];
    [needle moveToPoint:NSMakePoint(pivot.x - cos(na) * 4, pivot.y - sin(na) * 4)];
    [needle lineToPoint:NSMakePoint(pivot.x + cos(na) * (R - 1), pivot.y + sin(na) * (R - 1))];
    [self.accent setStroke];
    needle.lineWidth = 1.6;
    needle.lineCapStyle = NSLineCapStyleRound;
    [needle stroke];
    [[BMTheme aluminium] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(pivot.x - 3.5, pivot.y - 3.5, 7, 7)] fill];
    [[BMTheme colorWithHex:@"0B0E12"] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(pivot.x - 1.5, pivot.y - 1.5, 3, 3)] fill];
    BMDrawTrackingText(self.label, NSMakeRect(NSMinX(b) + 7, NSMaxY(b) - 17, NSWidth(b) - 14, 12), [BMTheme labelFont:8], [BMTheme textDim], 0.8, NSTextAlignmentLeft);
    CGFloat real = self.minValue + (self.maxValue - self.minValue) * t;
    NSString *val = [NSString stringWithFormat:@"%.*f %@", (int)self.decimals, real, self.unit];
    BMDrawText(val, NSMakeRect(NSMinX(b) + 4, NSMinY(b) + 2, NSWidth(b) - 8, 13), [BMTheme monoFont:9 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentCenter);
}
@end

#pragma mark - BMSegmentedBar

@implementation BMSegmentedBar
- (instancetype)initWithSegments:(NSInteger)segments color:(NSColor *)color {
    self = [super initWithFrame:NSZeroRect];
    if (self) {
        _segments = MAX(1, segments);
        _color = color ?: [BMTheme green];
        _value = 0;
        self.translatesAutoresizingMaskIntoConstraints = YES;
        [self setAccessibilityElement:YES];
    }
    return self;
}
- (NSSize)intrinsicContentSize { return NSMakeSize(110, 8); }
- (NSString *)accessibilityRole { return NSAccessibilityProgressIndicatorRole; }
- (id)accessibilityValue { return @(self.value); }
- (void)setValue:(CGFloat)value { _value = BMClampUnit(value); [self setNeedsDisplay:YES]; }
- (void)setColor:(NSColor *)color { _color = color ?: [BMTheme green]; [self setNeedsDisplay:YES]; }
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    CGFloat gap = 2.0;
    CGFloat sw = (NSWidth(b) - gap * (self.segments - 1)) / (CGFloat)self.segments;
    NSInteger lit = (NSInteger)llround(self.value * self.segments);
    for (NSInteger i = 0; i < self.segments; i++) {
        NSRect r = NSMakeRect(NSMinX(b) + i * (sw + gap), NSMinY(b) + 1, sw, NSHeight(b) - 2);
        NSColor *c = (i < lit) ? self.color : [[BMTheme hairline] colorWithAlphaComponent:0.8];
        BMFillRoundedRect(r, 1.5, c, nil, 0);
    }
}
@end

#pragma mark - BMPlotView

static NSString *BMFormatTick(CGFloat v, BOOL logScale) {
    if (logScale) {
        if (fabs(v) < 1e-9) return @"1";
        if (v >= 1) return [NSString stringWithFormat:@"%.0f", pow(10.0, v)];
        NSInteger exp = (NSInteger)llround(v);
        return [NSString stringWithFormat:@"10%ld", (long)exp];
    }
    CGFloat a = fabs(v);
    if (a >= 1000) return [NSString stringWithFormat:@"%.1fk", v / 1000.0];
    if (a >= 100) return [NSString stringWithFormat:@"%.0f", v];
    if (a >= 10) return [NSString stringWithFormat:@"%.1f", v];
    if (a >= 1) return [NSString stringWithFormat:@"%.2f", v];
    if (a >= 0.01) return [NSString stringWithFormat:@"%.3f", v];
    return [NSString stringWithFormat:@"%.1e", v];
}

@implementation BMPlotView
- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _xValues = @[]; _yValues = @[]; _y2Values = @[];
        _title = @""; _xLabel = @""; _yLabel = @""; _legend1 = @""; _legend2 = @"";
        _color1 = [BMTheme cyan]; _color2 = [BMTheme amber];
        _visibleFraction = 1.0;
        _emptyText = @"No data";
        self.translatesAutoresizingMaskIntoConstraints = YES;
        [self setAccessibilityElement:YES];
    }
    return self;
}
- (NSSize)intrinsicContentSize { return NSMakeSize(360, 220); }
- (NSString *)accessibilityRole { return NSAccessibilityStaticTextRole; }
- (NSString *)accessibilityLabel {
    NSString *ext = [super accessibilityLabel];
    if (ext.length) return ext;
    return self.title.length ? self.title : @"Plot";
}
- (id)accessibilityValue {
    NSUInteger n = MIN(self.xValues.count, self.yValues.count);
    if (n < 2) return self.emptyText ?: @"No data";
    return [NSString stringWithFormat:@"%lu points", (unsigned long)n];
}
- (void)setXValues:(NSArray<NSNumber *> *)xValues { _xValues = xValues ?: @[]; [self setNeedsDisplay:YES]; }
- (void)setYValues:(NSArray<NSNumber *> *)yValues { _yValues = yValues ?: @[]; [self setNeedsDisplay:YES]; }
- (void)setY2Values:(NSArray<NSNumber *> *)y2Values { _y2Values = y2Values ?: @[]; [self setNeedsDisplay:YES]; }
- (void)setTitle:(NSString *)title { _title = [title copy] ?: @""; [self setNeedsDisplay:YES]; }
- (void)setVisibleFraction:(CGFloat)f { _visibleFraction = BMClampUnit(f); [self setNeedsDisplay:YES]; }
- (void)setEmptyText:(NSString *)t { _emptyText = [t copy] ?: @""; [self setNeedsDisplay:YES]; }

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMDrawCard(b, 10, NO);
    if (self.title.length) {
        BMDrawText(self.title, NSMakeRect(14, NSMaxY(b) - 26, NSWidth(b) - 28, 18), [BMTheme displayFont:12 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
    }
    CGFloat legendX = NSMaxX(b) - 14;
    if (self.legend2.length) {
        NSDictionary *a = @{NSFontAttributeName: [BMTheme textFont:9 weight:NSFontWeightMedium], NSForegroundColorAttributeName: [BMTheme textDim]};
        CGFloat w = [self.legend2 sizeWithAttributes:a].width;
        legendX -= w;
        [self.legend2 drawAtPoint:NSMakePoint(legendX, NSMaxY(b) - 23) withAttributes:a];
        [[self.color2 colorWithAlphaComponent:0.9] setFill];
        BMFillRect(NSMakeRect(legendX - 14, NSMaxY(b) - 17, 10, 2));
        legendX -= 22;
    }
    if (self.legend1.length) {
        NSDictionary *a = @{NSFontAttributeName: [BMTheme textFont:9 weight:NSFontWeightMedium], NSForegroundColorAttributeName: [BMTheme textDim]};
        CGFloat w = [self.legend1 sizeWithAttributes:a].width;
        legendX -= w;
        [self.legend1 drawAtPoint:NSMakePoint(legendX, NSMaxY(b) - 23) withAttributes:a];
        [[self.color1 colorWithAlphaComponent:0.9] setFill];
        BMFillRect(NSMakeRect(legendX - 14, NSMaxY(b) - 17, 10, 2));
    }

    NSRect plot = NSMakeRect(46, 30, NSWidth(b) - 60, NSHeight(b) - 66);
    if (NSWidth(plot) < 40 || NSHeight(plot) < 30) return;

    // grid
    for (NSInteger i = 0; i <= 4; i++) {
        CGFloat y = NSMinY(plot) + NSHeight(plot) * (CGFloat)i / 4.0;
        [[[BMTheme hairline] colorWithAlphaComponent:0.55] setFill];
        BMFillRect(NSMakeRect(NSMinX(plot), y, NSWidth(plot), 1.0));
        CGFloat x = NSMinX(plot) + NSWidth(plot) * (CGFloat)i / 4.0;
        BMFillRect(NSMakeRect(x, NSMinY(plot), 1.0, NSHeight(plot)));
    }
    [[[BMTheme hairline] colorWithAlphaComponent:0.9] setStroke];
    NSBezierPath *axis = [NSBezierPath bezierPathWithRect:plot];
    axis.lineWidth = 1.0;
    [axis stroke];

    if (self.xValues.count < 2 || self.yValues.count < 2) {
        BMDrawText(self.emptyText, plot, [BMTheme textFont:11 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentCenter);
        return;
    }

    NSUInteger n = MIN(self.xValues.count, self.yValues.count);
    NSMutableArray<NSNumber *> *xs = [NSMutableArray arrayWithCapacity:n];
    NSMutableArray<NSNumber *> *ys = [NSMutableArray arrayWithCapacity:n];
    NSMutableArray<NSNumber *> *y2s = [NSMutableArray array];
    for (NSUInteger i = 0; i < n; i++) {
        CGFloat xv = self.xValues[i].doubleValue;
        CGFloat yv = self.yValues[i].doubleValue;
        if (self.xLog && xv <= 0) continue;
        if (self.yLog && yv <= 0) continue;
        [xs addObject:@(self.xLog ? log10(xv) : xv)];
        [ys addObject:@(self.yLog ? log10(yv) : yv)];
        if (i < self.y2Values.count) {
            CGFloat y2 = self.y2Values[i].doubleValue;
            if (!self.yLog || y2 > 0) [y2s addObject:@(self.yLog ? log10(y2) : y2)];
        }
    }
    if (xs.count < 2) return;
    CGFloat xMin = xs.firstObject.doubleValue, xMax = xs.firstObject.doubleValue;
    CGFloat yMin = ys.firstObject.doubleValue, yMax = ys.firstObject.doubleValue;
    for (NSNumber *v in xs) { xMin = fmin(xMin, v.doubleValue); xMax = fmax(xMax, v.doubleValue); }
    for (NSNumber *v in ys) { yMin = fmin(yMin, v.doubleValue); yMax = fmax(yMax, v.doubleValue); }
    for (NSNumber *v in y2s) { yMin = fmin(yMin, v.doubleValue); yMax = fmax(yMax, v.doubleValue); }
    if (xMax - xMin < 1e-9) { xMax = xMin + 1; }
    if (yMax - yMin < 1e-9) { yMax = yMin + 1; }
    CGFloat xPad = (xMax - xMin) * 0.02, yPad = (yMax - yMin) * 0.08;
    xMin -= xPad; xMax += xPad; yMin -= yPad; yMax += yPad;

    // y labels
    for (NSInteger i = 0; i <= 4; i++) {
        CGFloat v = yMin + (yMax - yMin) * (CGFloat)i / 4.0;
        CGFloat y = NSMinY(plot) + NSHeight(plot) * (CGFloat)i / 4.0;
        BMDrawText(BMFormatTick(v, self.yLog), NSMakeRect(4, y - 7, 38, 14), [BMTheme monoFont:8 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentRight);
    }
    // x labels
    for (NSInteger i = 0; i <= 4; i++) {
        CGFloat v = xMin + (xMax - xMin) * (CGFloat)i / 4.0;
        CGFloat x = NSMinX(plot) + NSWidth(plot) * (CGFloat)i / 4.0;
        BMDrawText(BMFormatTick(v, self.xLog), NSMakeRect(x - 28, 8, 56, 14), [BMTheme monoFont:8 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentCenter);
    }
    if (self.yLabel.length) {
        BMDrawTrackingText(self.yLabel, NSMakeRect(4, NSMaxY(plot) + 2, 80, 12), [BMTheme labelFont:8], [BMTheme textDim], 0.5, NSTextAlignmentLeft);
    }
    if (self.xLabel.length) {
        BMDrawText(self.xLabel, NSMakeRect(NSMaxX(plot) - 70, NSMinY(b) + 2, 70, 12), [BMTheme textFont:8 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentRight);
    }

    NSUInteger visible = (NSUInteger)MAX(2.0, ceil((CGFloat)xs.count * self.visibleFraction));
    visible = MIN(visible, xs.count);

    // y2
    if (y2s.count >= 2) {
        NSBezierPath *p2 = [NSBezierPath bezierPath];
        NSUInteger n2 = MIN(visible, y2s.count);
        for (NSUInteger i = 0; i < n2; i++) {
            CGFloat x = NSMinX(plot) + (xs[i].doubleValue - xMin) / (xMax - xMin) * NSWidth(plot);
            CGFloat y = NSMinY(plot) + (y2s[i].doubleValue - yMin) / (yMax - yMin) * NSHeight(plot);
            if (i == 0) [p2 moveToPoint:NSMakePoint(x, y)]; else [p2 lineToPoint:NSMakePoint(x, y)];
        }
        CGFloat dash[2] = {4.0, 3.0};
        [p2 setLineDash:dash count:2 phase:0];
        [p2 setLineWidth:1.4];
        p2.lineJoinStyle = NSLineJoinStyleRound;
        [[self.color2 colorWithAlphaComponent:0.9] setStroke];
        [p2 stroke];
    }

    // y1
    NSBezierPath *p = [NSBezierPath bezierPath];
    for (NSUInteger i = 0; i < visible; i++) {
        CGFloat x = NSMinX(plot) + (xs[i].doubleValue - xMin) / (xMax - xMin) * NSWidth(plot);
        CGFloat y = NSMinY(plot) + (ys[i].doubleValue - yMin) / (yMax - yMin) * NSHeight(plot);
        if (i == 0) [p moveToPoint:NSMakePoint(x, y)]; else [p lineToPoint:NSMakePoint(x, y)];
    }
    if (self.showFill) {
        NSBezierPath *fill = [p copy];
        CGFloat lastX = NSMinX(plot) + (xs[visible - 1].doubleValue - xMin) / (xMax - xMin) * NSWidth(plot);
        CGFloat firstX = NSMinX(plot) + (xs[0].doubleValue - xMin) / (xMax - xMin) * NSWidth(plot);
        [fill lineToPoint:NSMakePoint(lastX, NSMinY(plot))];
        [fill lineToPoint:NSMakePoint(firstX, NSMinY(plot))];
        [fill closePath];
        [[self.color1 colorWithAlphaComponent:0.12] setFill];
        [fill fill];
    }
    [p setLineWidth:1.8];
    p.lineJoinStyle = NSLineJoinStyleRound;
    p.lineCapStyle = NSLineCapStyleRound;
    [[self.color1 colorWithAlphaComponent:0.95] setStroke];
    [p stroke];
}
@end

#pragma mark - BMDonutView

@implementation BMDonutView
- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _fraction = 0; _centerText = @""; _caption = @""; _color = [BMTheme green];
        self.translatesAutoresizingMaskIntoConstraints = YES;
        [self setAccessibilityElement:YES];
    }
    return self;
}
- (NSSize)intrinsicContentSize { return NSMakeSize(140, 140); }
- (NSString *)accessibilityRole { return NSAccessibilityStaticTextRole; }
- (NSString *)accessibilityLabel {
    NSString *ext = [super accessibilityLabel];
    if (ext.length) return ext;
    return self.caption.length ? self.caption : @"Meter";
}
- (id)accessibilityValue { return self.centerText ?: @""; }
- (void)setFraction:(CGFloat)fraction { _fraction = BMClampUnit(fraction); [self setNeedsDisplay:YES]; }
- (void)setCenterText:(NSString *)centerText { _centerText = [centerText copy] ?: @""; [self setNeedsDisplay:YES]; }
- (void)setCaption:(NSString *)caption { _caption = [caption copy] ?: @""; [self setNeedsDisplay:YES]; }
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    CGFloat R = MIN(NSWidth(b), NSHeight(b)) / 2.0 - 14;
    NSPoint c = NSMakePoint(NSMidX(b), NSMidY(b));
    NSBezierPath *track = BMArcPath(c, R, 90, -270, YES);
    [[[BMTheme hairline] colorWithAlphaComponent:0.85] setStroke];
    track.lineWidth = 8.0;
    track.lineCapStyle = NSLineCapStyleRound;
    [track stroke];
    if (self.fraction > 0.001) {
        NSBezierPath *arc = BMArcPath(c, R, 90, 90 - 360.0 * self.fraction, YES);
        [[self.color colorWithAlphaComponent:0.95] setStroke];
        arc.lineWidth = 8.0;
        arc.lineCapStyle = NSLineCapStyleRound;
        [arc stroke];
    }
    BMDrawText(self.centerText, NSMakeRect(NSMinX(b), NSMidY(b) - 6, NSWidth(b), 30), [BMTheme monoFont:24 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentCenter);
    BMDrawText(self.caption, NSMakeRect(NSMinX(b), NSMidY(b) - 28, NSWidth(b), 16), [BMTheme labelFont:9], [BMTheme textDim], NSTextAlignmentCenter);
}
@end
