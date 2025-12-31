#import "BMRunLogView.h"
#import "BMTheme.h"
#import "BMUIKit.h"
#import "BMAccessibility.h"

static const CGFloat BMLogRowH = 22.0;
static const CGFloat BMLogRowsTop = 42.0;

@interface BMRunLogView ()
@property (nonatomic, strong) NSArray<BMLogEntry *> *entries;
@property (nonatomic, assign) NSInteger hoverRow;
@property (nonatomic, strong, nullable) NSTrackingArea *tracking;
@end

@implementation BMRunLogView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _entries = @[];
        _hoverRow = -1;
    }
    return self;
}

- (BOOL)isFlipped { return YES; }

- (void)setEngine:(BMSimulationEngine *)engine {
    _engine = engine;
    [self refresh];
}

- (void)refresh {
    BMSession *session = self.engine.session;
    NSArray<BMLogEntry *> *log = session.log;
    NSMutableArray<BMLogEntry *> *rev = [NSMutableArray array];
    for (NSInteger i = (NSInteger)log.count - 1; i >= 0 && rev.count < 7; i--) {
        BMLogEntry *e = log[(NSUInteger)i];
        if (e.kind == BMLogKindBond || e.kind == BMLogKindFault) [rev addObject:e];
    }
    // If few bond/fault rows, fill with recent info rows
    if (rev.count < 6) {
        NSMutableSet<BMLogEntry *> *have = [NSMutableSet setWithArray:rev];
        for (NSInteger i = (NSInteger)log.count - 1; i >= 0 && rev.count < 6; i--) {
            BMLogEntry *e = log[(NSUInteger)i];
            if (![have containsObject:e]) { [rev addObject:e]; [have addObject:e]; }
        }
    }
    self.entries = rev;
    [self setNeedsDisplay:YES];
}

- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (self.tracking) [self removeTrackingArea:self.tracking];
    self.tracking = [[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect owner:self userInfo:nil];
    [self addTrackingArea:self.tracking];
}

- (NSInteger)rowAtPoint:(NSPoint)p {
    if (p.y < BMLogRowsTop) return -1;
    NSInteger row = (NSInteger)floor((p.y - BMLogRowsTop) / BMLogRowH);
    if (row < 0 || row >= (NSInteger)self.entries.count) return -1;
    return row;
}

- (void)mouseMoved:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    NSInteger r = [self rowAtPoint:p];
    if (r != self.hoverRow) { self.hoverRow = r; [self setNeedsDisplay:YES]; }
}
- (void)mouseExited:(NSEvent *)event {
    if (self.hoverRow != -1) { self.hoverRow = -1; [self setNeedsDisplay:YES]; }
}
- (void)mouseDown:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    NSInteger r = [self rowAtPoint:p];
    if (r >= 0 && r < (NSInteger)self.entries.count && self.onSelectEntry) {
        self.onSelectEntry(self.entries[(NSUInteger)r]);
    }
}

#pragma mark - Accessibility

- (BOOL)isAccessibilityElement { return NO; }

- (NSArray *)accessibilityChildren {
    NSMutableArray *children = [NSMutableArray array];
    [children addObject:BMMakeAXStaticText(@"RUN LOG", @"runlog.header", BMScreenRectFromViewRect(self, NSMakeRect(16, 8, 90, 12)))];
    CGFloat W = NSWidth(self.bounds);
    if (self.entries.count == 0) {
        BMAccessibilityElement *empty = BMMakeAXStaticText(@"No bond activity yet — hold the bond lever (Space) to place the first bond.", @"runlog.empty", BMScreenRectFromViewRect(self, NSMakeRect(16, 56, W - 32, 18)));
        [children addObject:empty];
        return BMAccessibilityCacheChildren(self, children);
    }
    CGFloat maxRows = floor((NSHeight(self.bounds) - 42.0) / BMLogRowH);
    NSInteger rows = MIN((NSInteger)self.entries.count, (NSInteger)maxRows);
    for (NSInteger i = 0; i < rows; i++) {
        BMLogEntry *entry = self.entries[(NSUInteger)i];
        NSRect row = NSMakeRect(8, BMLogRowsTop + i * BMLogRowH, W - 16, BMLogRowH - 2);
        NSString *netText = entry.netLabel.length ? entry.netLabel : (entry.kind == BMLogKindFault ? @"FAULT" : (entry.kind == BMLogKindExperiment ? @"CRYO" : @"SYS"));
        NSMutableString *label = [NSMutableString stringWithFormat:@"%@ · %@", netText, entry.message ?: @""];
        if (entry.gradeText.length) [label appendFormat:@" · %@", entry.gradeText];
        BMLogEntry *captured = entry;
        BMAccessibilityElement *el = BMMakeAXButton(label, [NSString stringWithFormat:@"runlog.row.%ld", (long)i], BMScreenRectFromViewRect(self, row), ^BOOL{
            if (self.onSelectEntry) { self.onSelectEntry(captured); return YES; }
            return NO;
        });
        el.bmValue = entry.netLabel.length ? entry.netLabel : @"";
        [children addObject:el];
    }
    return BMAccessibilityCacheChildren(self, children);
}

- (id)accessibilityHitTest:(NSPoint)point {
    id hit = BMAccessibilityVirtualHitTest(self, point);
    if (hit) return hit;
    return [super accessibilityHitTest:point];
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMDrawCard(b, 10, NO);
    BMDrawSectionLabel(@"RUN LOG", NSMakeRect(16, 8, 90, 12), [BMTheme textDim]);
    BMDrawText(@"NEWEST FIRST · CLICK A ROW TO INSPECT", NSMakeRect(NSWidth(b) - 250, 8, 234, 12), [BMTheme labelFont:8], [[BMTheme textDim] colorWithAlphaComponent:0.7], NSTextAlignmentRight);

    // column headers
    CGFloat xTime = 16, xNet = 86, xGrade = 168, xStr = 218, xR = 286, xNote = 350;
    NSFont *hf = [BMTheme labelFont:8];
    NSColor *hc = [[BMTheme textDim] colorWithAlphaComponent:0.75];
    BMDrawTrackingText(@"TIME", NSMakeRect(xTime, 25, 60, 12), hf, hc, 0.8, NSTextAlignmentLeft);
    BMDrawTrackingText(@"NET", NSMakeRect(xNet, 25, 70, 12), hf, hc, 0.8, NSTextAlignmentLeft);
    BMDrawTrackingText(@"GRADE", NSMakeRect(xGrade, 25, 46, 12), hf, hc, 0.8, NSTextAlignmentLeft);
    BMDrawTrackingText(@"STRENGTH", NSMakeRect(xStr, 25, 64, 12), hf, hc, 0.8, NSTextAlignmentLeft);
    BMDrawTrackingText(@"R", NSMakeRect(xR, 25, 40, 12), hf, hc, 0.8, NSTextAlignmentLeft);
    BMDrawTrackingText(@"NOTE", NSMakeRect(xNote, 25, 120, 12), hf, hc, 0.8, NSTextAlignmentLeft);
    [[[BMTheme hairline] colorWithAlphaComponent:0.7] setFill];
    BMFillRect(NSMakeRect(12, 39, NSWidth(b) - 24, 1));

    if (self.entries.count == 0) {
        BMDrawText(@"No bond activity yet — hold the bond lever (Space) to place the first bond.", NSMakeRect(16, 56, NSWidth(b) - 32, 18), [BMTheme textFont:11 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft);
        return;
    }
    CGFloat maxRows = floor((NSHeight(b) - 42.0) / BMLogRowH);
    NSInteger rows = MIN((NSInteger)self.entries.count, (NSInteger)maxRows);
    for (NSInteger i = 0; i < rows; i++) {
        BMLogEntry *e = self.entries[(NSUInteger)i];
        CGFloat y = BMLogRowsTop + i * BMLogRowH;
        if (i == self.hoverRow) {
            BMFillRoundedRect(NSMakeRect(8, y, NSWidth(b) - 16, BMLogRowH - 2), 5, [[NSColor whiteColor] colorWithAlphaComponent:0.045], nil, 0);
        }
        if (i > 0) {
            [[[BMTheme hairline] colorWithAlphaComponent:0.35] setFill];
            BMFillRect(NSMakeRect(16, y - 1, NSWidth(b) - 32, 1));
        }
        CGFloat ty = y + 3;
        BMDrawText(BMFormatClock(e.timestamp), NSMakeRect(xTime, ty, 64, 15), [BMTheme monoFont:9 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft);
        NSColor *kindCol = e.kind == BMLogKindFault ? [BMTheme red] : (e.kind == BMLogKindExperiment ? [BMTheme cyan] : [BMTheme text]);
        if (e.netLabel.length) {
            BMDrawText(e.netLabel, NSMakeRect(xNet, ty, 78, 15), [BMTheme monoFont:9.5 weight:NSFontWeightSemibold], kindCol, NSTextAlignmentLeft);
        } else {
            BMDrawText(e.kind == BMLogKindFault ? @"FAULT" : (e.kind == BMLogKindExperiment ? @"CRYO" : @"SYS"), NSMakeRect(xNet, ty, 78, 15), [BMTheme labelFont:8.5], e.kind == BMLogKindFault ? [BMTheme red] : [BMTheme textDim], NSTextAlignmentLeft);
        }
        if (e.gradeText.length) {
            BMBondGrade g = BMBondGradeA;
            if ([e.gradeText hasPrefix:@"B"]) g = BMBondGradeB;
            else if ([e.gradeText hasPrefix:@"C"]) g = BMBondGradeC;
            else if ([e.gradeText hasPrefix:@"D"]) g = BMBondGradeD;
            else if ([e.gradeText hasPrefix:@"F"]) g = BMBondGradeF;
            NSColor *gc = [BMTheme colorForGrade:g];
            BMFillRoundedRect(NSMakeRect(xGrade, ty + 1, 20, 14), 4, [gc colorWithAlphaComponent:0.16], [gc colorWithAlphaComponent:0.55], 1.0);
            BMDrawText([e.gradeText substringToIndex:1], NSMakeRect(xGrade, ty + 0.5, 20, 14), [BMTheme monoFont:9 weight:NSFontWeightBold], gc, NSTextAlignmentCenter);
        } else {
            BMDrawText(@"—", NSMakeRect(xGrade, ty, 24, 15), [BMTheme monoFont:9 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft);
        }
        if (e.strengthGF > 0) BMDrawText([NSString stringWithFormat:@"%.1f gf", e.strengthGF], NSMakeRect(xStr, ty, 64, 15), [BMTheme monoFont:9 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentLeft);
        else BMDrawText(@"—", NSMakeRect(xStr, ty, 64, 15), [BMTheme monoFont:9 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft);
        if (e.resistanceMOhm > 0) BMDrawText([NSString stringWithFormat:@"%.1f mΩ", e.resistanceMOhm], NSMakeRect(xR, ty, 62, 15), [BMTheme monoFont:9 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentLeft);
        else BMDrawText(@"—", NSMakeRect(xR, ty, 62, 15), [BMTheme monoFont:9 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft);

        NSColor *noteCol = e.kind == BMLogKindFault ? [[BMTheme red] colorWithAlphaComponent:0.95] : (e.kind == BMLogKindBond ? [BMTheme text] : [BMTheme textDim]);
        NSMutableParagraphStyle *ps = [[NSMutableParagraphStyle alloc] init];
        ps.lineBreakMode = NSLineBreakByTruncatingTail;
        NSDictionary *attrs = @{NSFontAttributeName: [BMTheme textFont:10 weight:NSFontWeightMedium], NSForegroundColorAttributeName: noteCol, NSParagraphStyleAttributeName: ps};
        [e.message drawWithRect:NSMakeRect(xNote, ty + 0.5, NSWidth(b) - xNote - 14, 15) options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingTruncatesLastVisibleLine attributes:attrs];
    }
}

@end
