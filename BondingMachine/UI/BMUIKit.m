#import "BMUIKit.h"

@implementation BMFlippedView
- (BOOL)isFlipped { return YES; }
@end

@implementation BMInteractiveView
- (BOOL)isFlipped { return YES; }
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    NSTrackingArea *old = nil;
    for (NSTrackingArea *t in self.trackingAreas) if ([t.owner isEqual:self]) old = t;
    if (old) [self removeTrackingArea:old];
    NSTrackingArea *ta = [[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect owner:self userInfo:nil];
    [self addTrackingArea:ta];
}
- (void)mouseDown:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    if (self.onClick) self.onClick(p, event);
}
- (void)mouseMoved:(NSEvent *)event {
    if (self.onHover) self.onHover([self convertPoint:event.locationInWindow fromView:nil]);
}
- (void)mouseExited:(NSEvent *)event {
    if (self.onHover) self.onHover(NSMakePoint(-1, -1));
}
- (void)scrollWheel:(NSEvent *)event {
    if (self.onScroll) self.onScroll(event); else [super scrollWheel:event];
}
@end

@implementation BMCardClipView
- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        self.wantsLayer = YES;
        self.layer.cornerRadius = 10.0;
        self.layer.masksToBounds = YES;
        self.layer.borderWidth = 1.0;
        self.layer.borderColor = [[NSColor whiteColor] colorWithAlphaComponent:0.10].CGColor;
        self.layer.backgroundColor = [BMTheme ink].CGColor;
    }
    return self;
}
@end

void BMDrawWrappedText(NSString *text, NSRect rect, NSFont *font, NSColor *color, NSTextAlignment align, CGFloat lineSpacing) {
    if (!text.length) return;
    if (!font) font = [NSFont systemFontOfSize:11 weight:NSFontWeightRegular];
    if (!color) color = [NSColor whiteColor];
    NSMutableParagraphStyle *p = [[NSMutableParagraphStyle alloc] init];
    p.alignment = align;
    p.lineBreakMode = NSLineBreakByWordWrapping;
    p.lineSpacing = lineSpacing;
    NSDictionary *attrs = @{NSFontAttributeName: font, NSForegroundColorAttributeName: color, NSParagraphStyleAttributeName: p};
    [text drawWithRect:rect options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingTruncatesLastVisibleLine attributes:attrs];
}

void BMDrawGlassCard(NSRect rect, CGFloat radius) {
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
    NSGradient *g = [[NSGradient alloc] initWithColors:@[[[BMTheme colorWithHex:@"1C2129"] colorWithAlphaComponent:0.96],
                                                          [[BMTheme colorWithHex:@"13171C"] colorWithAlphaComponent:0.96]]];
    [g drawInBezierPath:path angle:-90];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.07] setStroke];
    path.lineWidth = 1.0;
    [path stroke];
}

void BMDrawGlassPanel(NSRect rect, CGFloat radius) {
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
    [[[BMTheme colorWithHex:@"090C10"] colorWithAlphaComponent:0.82] setFill];
    [path fill];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.10] setStroke];
    path.lineWidth = 1.0;
    [path stroke];
}

void BMDrawSectionLabel(NSString *text, NSRect rect, NSColor *color) {
    BMDrawTrackingText(text, rect, [BMTheme labelFont:10], color ?: [BMTheme textDim], 1.3, NSTextAlignmentLeft);
}

void BMPresentUtilityWindow(NSWindow *window) {
    if (!window) return;
    void (^present)(void) = ^{
        [window makeKeyAndOrderFront:nil];
        [NSApp activateIgnoringOtherApps:YES];
    };
    NSEvent *event = NSApp.currentEvent;
    if (event.type == NSEventTypeLeftMouseDown && event.window != nil) {
        __block id monitor = nil;
        monitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskLeftMouseUp handler:^NSEvent *(NSEvent *e) {
            id m = monitor;
            monitor = nil;
            if (m) [NSEvent removeMonitor:m];
            dispatch_async(dispatch_get_main_queue(), present);
            return e;
        }];
        return;
    }
    present();
}

NSString *BMFormatClock(NSDate *date) {
    static NSDateFormatter *fmt = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fmt = [[NSDateFormatter alloc] init];
        fmt.dateFormat = @"HH:mm:ss";
    });
    return [fmt stringFromDate:date ?: [NSDate date]];
}
