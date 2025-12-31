#import "BMToastView.h"
#import "BMTheme.h"

@interface BMToastView ()
@property (nonatomic, copy, readwrite) NSString *message;
@property (nonatomic, assign) CGFloat alpha;
@property (nonatomic, assign) NSInteger generation;
@end

@implementation BMToastView
- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _message = @"";
        _alpha = 0.0;
        self.hidden = YES;
        [self setAccessibilityElement:YES];
        [self setAccessibilityIdentifier:@"toast"];
        [self setAccessibilityRole:NSAccessibilityStaticTextRole];
    }
    return self;
}
- (BOOL)isFlipped { return YES; }
- (NSString *)accessibilityLabel { return self.message; }
- (id)accessibilityValue { return self.message ?: @""; }
- (NSView *)hitTest:(NSPoint)point { (void)point; return nil; }
- (void)showMessage:(NSString *)message duration:(NSTimeInterval)duration {
    self.message = message ?: @"";
    self.generation += 1;
    NSInteger gen = self.generation;
    self.hidden = NO;
    self.alpha = 1.0;
    [self setNeedsDisplay:YES];
    __weak BMToastView *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MAX(0.4, duration) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        BMToastView *s = ws;
        if (!s || s.generation != gen) return;
        [NSAnimationContext runAnimationGroup:^(NSAnimationContext *ctx) {
            ctx.duration = 0.25;
            s.animator.alphaValue = 0.0;
        } completionHandler:^{
            if (s.generation == gen) { s.hidden = YES; s.alpha = 0.0; }
        }];
    });
}
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    if (self.alpha <= 0.01 || self.message.length == 0) return;
    NSRect b = NSInsetRect(self.bounds, 1, 1);
    CGFloat a = self.alpha;
    NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:b xRadius:NSHeight(b) / 2.0 yRadius:NSHeight(b) / 2.0];
    [[[BMTheme colorWithHex:@"0B0E12"] colorWithAlphaComponent:0.94 * a] setFill];
    [p fill];
    [[[BMTheme amber] colorWithAlphaComponent:0.55 * a] setStroke];
    p.lineWidth = 1.0;
    [p stroke];
    [[BMTheme amber] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(NSMinX(b) + 14, NSMidY(b) - 3, 6, 6)] fill];
    BMDrawText(self.message, NSMakeRect(NSMinX(b) + 28, NSMinY(b), NSWidth(b) - 42, NSHeight(b)), [BMTheme textFont:11.5 weight:NSFontWeightMedium], [[BMTheme text] colorWithAlphaComponent:a], NSTextAlignmentLeft);
}
@end
