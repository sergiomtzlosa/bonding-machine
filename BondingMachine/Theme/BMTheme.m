#import "BMTheme.h"

@implementation BMTheme

+ (NSColor *)colorWithHex:(NSString *)hex {
    NSString *s = [hex stringByReplacingOccurrencesOfString:@"#" withString:@""];
    unsigned int value = 0;
    [[NSScanner scannerWithString:s] scanHexInt:&value];
    CGFloat r = ((value >> 16) & 0xFF) / 255.0;
    CGFloat g = ((value >> 8) & 0xFF) / 255.0;
    CGFloat b = (value & 0xFF) / 255.0;
    return [NSColor colorWithSRGBRed:r green:g blue:b alpha:1.0];
}

+ (NSColor *)ink { return [self colorWithHex:@"0B0D10"]; }
+ (NSColor *)graphite { return [self colorWithHex:@"12151A"]; }
+ (NSColor *)panel { return [self colorWithHex:@"181C22"]; }
+ (NSColor *)panelHi { return [self colorWithHex:@"1F242C"]; }
+ (NSColor *)hairline { return [self colorWithHex:@"2A303A"]; }
+ (NSColor *)aluminium { return [self colorWithHex:@"B9C0C9"]; }
+ (NSColor *)aluminiumDark { return [self colorWithHex:@"6E7681"]; }
+ (NSColor *)text { return [self colorWithHex:@"E8ECF2"]; }
+ (NSColor *)textDim { return [self colorWithHex:@"8A93A0"]; }
+ (NSColor *)amber { return [self colorWithHex:@"FFB454"]; }
+ (NSColor *)amberDeep { return [self colorWithHex:@"E07B1A"]; }
+ (NSColor *)cyan { return [self colorWithHex:@"63D8FF"]; }
+ (NSColor *)green { return [self colorWithHex:@"5BE39B"]; }
+ (NSColor *)red { return [self colorWithHex:@"FF5F57"]; }
+ (NSColor *)orange { return [self colorWithHex:@"FF8A4C"]; }
+ (NSColor *)violet { return [self colorWithHex:@"A78BFA"]; }
+ (NSColor *)gold { return [self colorWithHex:@"E8C36A"]; }
+ (NSColor *)pcb { return [self colorWithHex:@"0E2A22"]; }
+ (NSColor *)ceramic { return [self colorWithHex:@"D8D2C4"]; }
+ (NSColor *)siliconA { return [self colorWithHex:@"263149"]; }
+ (NSColor *)siliconB { return [self colorWithHex:@"6B4C8A"]; }

+ (NSFont *)displayFont:(CGFloat)size weight:(NSFontWeight)weight {
    return [NSFont systemFontOfSize:size weight:weight];
}
+ (NSFont *)textFont:(CGFloat)size weight:(NSFontWeight)weight {
    return [NSFont systemFontOfSize:size weight:weight];
}
+ (NSFont *)monoFont:(CGFloat)size weight:(NSFontWeight)weight {
    return [NSFont monospacedSystemFontOfSize:size weight:weight];
}
+ (NSFont *)labelFont:(CGFloat)size {
    return [NSFont systemFontOfSize:size weight:NSFontWeightSemibold];
}

+ (NSColor *)colorForGrade:(BMBondGrade)grade {
    switch (grade) {
        case BMBondGradeA: return self.green;
        case BMBondGradeB: return self.cyan;
        case BMBondGradeC: return self.amber;
        case BMBondGradeD: return self.orange;
        default: return self.red;
    }
}

+ (NSString *)hexForGrade:(BMBondGrade)grade {
    switch (grade) {
        case BMBondGradeA: return @"#5BE39B";
        case BMBondGradeB: return @"#63D8FF";
        case BMBondGradeC: return @"#FFB454";
        case BMBondGradeD: return @"#FF8A4C";
        default: return @"#FF5F57";
    }
}

+ (NSColor *)colorForState:(BMMachineState)state {
    switch (state) {
        case BMMachineStateReady:
        case BMMachineStateMeasuring:
        case BMMachineStateComplete: return self.green;
        case BMMachineStateBoot:
        case BMMachineStateHeating:
        case BMMachineStateFirstBond:
        case BMMachineStateSecondBond:
        case BMMachineStateStitchBond:
        case BMMachineStateLooping:
        case BMMachineStateCooling: return self.amber;
        case BMMachineStateFault:
        case BMMachineStateEmergencyStop: return self.red;
        default: return self.textDim;
    }
}

@end

#pragma mark - Drawing helpers

void BMFillRect(NSRect rect) {
    if (NSIsEmptyRect(rect)) return;
    NSGraphicsContext *gc = [NSGraphicsContext currentContext];
    if (!gc) return;
    CGContextFillRect(gc.CGContext, NSRectToCGRect(rect));
}

void BMFillRoundedRect(NSRect rect, CGFloat radius, NSColor *fill, NSColor *stroke, CGFloat lineWidth) {
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
    if (fill) {
        [fill setFill];
        [path fill];
    }
    if (stroke) {
        [stroke setStroke];
        [path setLineWidth:lineWidth];
        [path stroke];
    }
}

void BMFillGradient(NSRect rect, NSArray<NSColor *> *colors, CGFloat angle) {
    if (colors.count == 0) return;
    NSGradient *gradient = [[NSGradient alloc] initWithColors:colors];
    [gradient drawInRect:rect angle:angle];
}

void BMDrawHairline(NSRect rect, NSColor *color) {
    [color setFill];
    BMFillRect(rect);
}

void BMDrawText(NSString *text, NSRect rect, NSFont *font, NSColor *color, NSTextAlignment align) {
    if (!text) return;
    if (!font) font = [NSFont systemFontOfSize:11 weight:NSFontWeightRegular];
    if (!color) color = [NSColor whiteColor];
    NSMutableParagraphStyle *p = [[NSMutableParagraphStyle alloc] init];
    p.alignment = align;
    p.lineBreakMode = NSLineBreakByTruncatingTail;
    NSDictionary *attrs = @{NSFontAttributeName: font, NSForegroundColorAttributeName: color, NSParagraphStyleAttributeName: p};
    NSSize size = [text sizeWithAttributes:attrs];
    NSRect r = rect;
    if (r.size.height > size.height) {
        r.origin.y += (r.size.height - size.height) / 2.0;
        r.size.height = size.height;
    }
    [text drawInRect:r withAttributes:attrs];
}

void BMDrawTrackingText(NSString *text, NSRect rect, NSFont *font, NSColor *color, CGFloat tracking, NSTextAlignment align) {
    if (!text) return;
    if (!font) font = [NSFont systemFontOfSize:10 weight:NSFontWeightSemibold];
    if (!color) color = [NSColor whiteColor];
    NSMutableParagraphStyle *p = [[NSMutableParagraphStyle alloc] init];
    p.alignment = align;
    p.lineBreakMode = NSLineBreakByTruncatingTail;
    NSDictionary *attrs = @{NSFontAttributeName: font, NSForegroundColorAttributeName: color,
                            NSParagraphStyleAttributeName: p, NSKernAttributeName: @(tracking)};
    NSSize size = [text sizeWithAttributes:attrs];
    NSRect r = rect;
    if (r.size.height > size.height) {
        r.origin.y += (r.size.height - size.height) / 2.0;
        r.size.height = size.height;
    }
    [text drawInRect:r withAttributes:attrs];
}

void BMDrawScrew(NSPoint center, CGFloat radius, CGFloat angle) {
    NSRect r = NSMakeRect(center.x - radius, center.y - radius, radius * 2, radius * 2);
    NSGradient *g = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"59606A"],
                                                          [BMTheme colorWithHex:@"2A2F36"],
                                                          [BMTheme colorWithHex:@"14171B"]]];
    [g drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:r] relativeCenterPosition:NSMakePoint(-0.3, 0.35)];
    NSBezierPath *rim = [NSBezierPath bezierPathWithOvalInRect:r];
    [[[BMTheme colorWithHex:@"0A0C0F"] colorWithAlphaComponent:0.9] setStroke];
    rim.lineWidth = 1.0;
    [rim stroke];
    NSAffineTransform *tf = [NSAffineTransform transform];
    [tf translateXBy:center.x yBy:center.y];
    [tf rotateByDegrees:angle];
    [tf translateXBy:-center.x yBy:-center.y];
    NSBezierPath *slot = [NSBezierPath bezierPathWithRoundedRect:NSMakeRect(center.x - radius * 0.62, center.y - radius * 0.13, radius * 1.24, radius * 0.26)
                                                        xRadius:radius * 0.10 yRadius:radius * 0.10];
    [slot transformUsingAffineTransform:tf];
    [[[BMTheme colorWithHex:@"0B0D10"] colorWithAlphaComponent:0.85] setFill];
    [slot fill];
    NSBezierPath *hi = BMArcPath(center, radius * 0.72, 40, 150, NO);
    [[[NSColor whiteColor] colorWithAlphaComponent:0.18] setStroke];
    hi.lineWidth = 0.8;
    [hi stroke];
}

void BMDrawPanel(NSRect rect, CGFloat radius) {
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
    NSGradient *g = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"1D2229"],
                                                          [BMTheme colorWithHex:@"14181D"]]];
    [g drawInBezierPath:path angle:-90];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.06] setStroke];
    path.lineWidth = 1.0;
    [path stroke];
    NSBezierPath *inner = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(rect, 0.75, 0.75) xRadius:radius yRadius:radius];
    [[BMTheme hairline] setStroke];
    inner.lineWidth = 1.0;
    [inner stroke];
}

void BMDrawCard(NSRect rect, CGFloat radius, BOOL selected) {
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
    NSGradient *g = [[NSGradient alloc] initWithColors:@[selected ? [BMTheme colorWithHex:@"262B33"] : [BMTheme colorWithHex:@"1A1F26"],
                                                          selected ? [BMTheme colorWithHex:@"1B2027"] : [BMTheme colorWithHex:@"15191F"]]];
    [g drawInBezierPath:path angle:-90];
    if (selected) {
        [[[BMTheme amber] colorWithAlphaComponent:0.85] setStroke];
        path.lineWidth = 1.3;
    } else {
        [[[NSColor whiteColor] colorWithAlphaComponent:0.07] setStroke];
        path.lineWidth = 1.0;
    }
    [path stroke];
}

void BMDrawGlow(NSPoint center, CGFloat radius, NSColor *color, CGFloat alpha) {
    NSRect r = NSMakeRect(center.x - radius, center.y - radius, radius * 2, radius * 2);
    NSGradient *g = [[NSGradient alloc] initWithColors:@[[color colorWithAlphaComponent:alpha],
                                                          [color colorWithAlphaComponent:alpha * 0.35],
                                                          [color colorWithAlphaComponent:0.0]]];
    [g drawInRect:r relativeCenterPosition:NSZeroPoint];
}

void BMDrawVignette(NSRect rect, CGFloat strength) {
    NSGradient *g = [[NSGradient alloc] initWithColors:@[[[NSColor blackColor] colorWithAlphaComponent:0.0],
                                                          [[NSColor blackColor] colorWithAlphaComponent:strength]]];
    [g drawInRect:rect relativeCenterPosition:NSZeroPoint];
}

NSImage *BMNoiseImage(void) {
    static NSImage *image = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        const NSInteger size = 160;
        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:size pixelsHigh:size
                                                                       bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO
                                                                      colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
        unsigned char *data = rep.bitmapData;
        uint32_t seed = 0xB0D1A001u;
        for (NSInteger i = 0; i < size * size; i++) {
            seed = seed * 1664525u + 1013904223u;
            unsigned char v = (unsigned char)((seed >> 16) & 0xFF);
            data[i * 4 + 0] = v;
            data[i * 4 + 1] = v;
            data[i * 4 + 2] = v;
            data[i * 4 + 3] = 255;
        }
        image = [[NSImage alloc] initWithSize:NSMakeSize(size, size)];
        [image addRepresentation:rep];
    });
    return image;
}

void BMDrawNoise(NSRect rect, CGFloat alpha) {
    NSImage *noise = BMNoiseImage();
    [noise drawInRect:rect fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:alpha
        respectFlipped:YES hints:@{NSImageHintInterpolation: @(NSImageInterpolationNone)}];
}

void BMDrawBrushedMetal(NSRect rect, CGFloat radius) {
    NSBezierPath *clip = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
    [NSGraphicsContext saveGraphicsState];
    [clip addClip];
    NSGradient *g = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"3A4049"],
                                                          [BMTheme colorWithHex:@"232830"],
                                                          [BMTheme colorWithHex:@"171B20"],
                                                          [BMTheme colorWithHex:@"2B3038"]]];
    [g drawInRect:rect angle:-90];
    uint32_t seed = 0x51A7C0DEu;
    for (CGFloat y = NSMinY(rect); y < NSMaxY(rect); y += 2.0) {
        seed = seed * 1664525u + 1013904223u;
        CGFloat a = 0.015 + 0.035 * ((seed >> 16) & 0xFF) / 255.0;
        [[[NSColor whiteColor] colorWithAlphaComponent:a] setFill];
        BMFillRect(NSMakeRect(NSMinX(rect), y, NSWidth(rect), 1.0));
    }
    [[[NSColor blackColor] colorWithAlphaComponent:0.25] setFill];
    BMFillRect(NSMakeRect(NSMinX(rect), NSMinY(rect), NSWidth(rect), 1.0));
    [NSGraphicsContext restoreGraphicsState];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.10] setStroke];
    clip.lineWidth = 1.0;
    [clip stroke];
}

void BMDrawPill(NSString *text, NSRect rect, NSColor *color, NSFont *font, BOOL filled) {
    if (filled) {
        BMFillRoundedRect(rect, NSHeight(rect) / 2.0, color, nil, 0);
        BMDrawText(text, rect, font, [BMTheme ink], NSTextAlignmentCenter);
    } else {
        BMFillRoundedRect(rect, NSHeight(rect) / 2.0, [color colorWithAlphaComponent:0.10], [color colorWithAlphaComponent:0.55], 1.0);
        BMDrawText(text, rect, font, color, NSTextAlignmentCenter);
    }
}

NSBezierPath *BMArcPath(NSPoint center, CGFloat radius, CGFloat startDeg, CGFloat endDeg, BOOL clockwise) {
    NSBezierPath *p = [NSBezierPath bezierPath];
    [p appendBezierPathWithArcWithCenter:center radius:radius startAngle:startDeg endAngle:endDeg clockwise:clockwise];
    return p;
}
