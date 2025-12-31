#import "BMInspectionViewController.h"
#import "BMTheme.h"
#import "BMUIKit.h"
#import "BMControls.h"
#import "BMBondPhysics.h"
#import "BMRootViewController.h"
#import "BMAccessibility.h"
#import <math.h>

static const CGFloat kInspW = 820.0, kInspH = 816.0;
static NSRect BMIRect(NSRect r, CGFloat x, CGFloat y, CGFloat w, CGFloat h) { return NSMakeRect(r.origin.x + x, r.origin.y + y, w, h); }

static NSColor *BMIMetalColor(NSString *metal) {
    if ([metal isEqualToString:@"Au"]) return [BMTheme gold];
    if ([metal isEqualToString:@"Al"]) return [BMTheme aluminium];
    if ([metal isEqualToString:@"NbTiN"] || [metal isEqualToString:@"Nb"]) return [BMTheme colorWithHex:@"C7B37B"];
    return [BMTheme aluminium];
}

@interface BMInspectionViewController ()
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
- (NSArray<NSValue *> *)filterChipRectsInTableRect:(NSRect)tr;
- (NSRect)galleryTileRect:(NSInteger)i inRect:(NSRect)r;
- (NSRect)mapPadRectForKind:(NSInteger)kind netIndex:(NSInteger)idx inRect:(NSRect)r;
@end

@interface BMInspectionView : BMFlippedView
@property (nonatomic, weak, nullable) BMInspectionViewController *controller;
@end

@implementation BMInspectionView
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMFillGradient(b, @[[BMTheme colorWithHex:@"0D1014"], [BMTheme colorWithHex:@"090B0E"]], -90);
    [self.controller drawWorkspace];
}
- (void)mouseDown:(NSEvent *)event {
    [self.window makeFirstResponder:self];
    [self.controller handleClickAtPoint:[self convertPoint:event.locationInWindow fromView:nil] event:event];
}
- (void)mouseMoved:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    NSRect tr = NSMakeRect(560, 214, 248, 590);
    NSInteger row = -1;
    if (p.x >= tr.origin.x && p.x <= NSMaxX(tr) && p.y >= tr.origin.y + 74 && p.y <= NSMaxY(tr) - 8) {
        row = (NSInteger)floor((p.y - (tr.origin.y + 74)) / 26.0);
    }
    if (row != self.controller.hoverRow) {
        self.controller.hoverRow = row;
        [self setNeedsDisplay:YES];
    }
}
- (void)mouseExited:(NSEvent *)event {
    if (self.controller.hoverRow != -1) { self.controller.hoverRow = -1; [self setNeedsDisplay:YES]; }
}
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    for (NSTrackingArea *t in self.trackingAreas) if (t.owner == self) [self removeTrackingArea:t];
    NSTrackingArea *ta = [[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect owner:self userInfo:nil];
    [self addTrackingArea:ta];
}
- (void)scrollWheel:(NSEvent *)event { [self.controller handleScroll:event]; }

#pragma mark - Accessibility

- (BOOL)isAccessibilityElement { return NO; }

- (NSArray *)accessibilityChildren {
    BMInspectionViewController *c = self.controller;
    NSMutableArray *children = [NSMutableArray arrayWithArray:BMAccessibilityRealChildren(self)];
    BMSimulationEngine *e = c.engine;
    BMSession *s = e.session;
    if (!e || !s) { return BMAccessibilityCacheChildren(self, children); }
    BMSample *sample = s.sample;
    NSArray<BMBond *> *bonds = s.bonds;
    NSInteger sel = c.selectedBondIndex;

    // Header
    NSString *sub = [NSString stringWithFormat:@"%@ · %@ · %ld BONDS · YIELD %.1f%%", sample.identifier, sample.lot, (long)bonds.count, s.yieldPercent];
    [children addObject:BMMakeAXStaticTextLabeled(@"Inspection", sub, @"inspection.header", BMScreenRectFromViewRect(self, NSMakeRect(16, 35, 430, 16)))];

    // Yield card (12, 64, 224, 178)
    [children addObject:BMMakeAXStaticTextLabeled(@"Yield", [NSString stringWithFormat:@"%.1f%%", s.yieldPercent], @"inspection.yield", BMScreenRectFromViewRect(self, NSMakeRect(12 + 20, 64 + 76, 72, 32)))];
    [children addObject:BMMakeAXStaticTextLabeled(@"Yield stats", [NSString stringWithFormat:@"GOOD %ld/%ld · AVG Q %.1f%% · %.1f gf", (long)s.goodBondCount, (long)bonds.count, s.averageQuality, s.averageStrengthGF], @"inspection.yieldStats", BMScreenRectFromViewRect(self, NSMakeRect(12 + 12, 64 + 154, 200, 12)))];

    // Net continuity card (12, 562, 224, 242)
    BOOL all = [e allNetsClosed];
    NSString *contValue = all ? @"ALL CLOSED" : [NSString stringWithFormat:@"%ld/%ld CLOSED", (long)s.closedNetCount, (long)sample.nets.count];
    [children addObject:BMMakeAXStaticTextLabeled(@"Net continuity", contValue, @"inspection.continuity", BMScreenRectFromViewRect(self, NSMakeRect(12 + 14, 562 + 10, 196, 12)))];
    for (NSInteger i = 0; i < (NSInteger)sample.nets.count && i < 12; i++) {
        BMNet *net = sample.nets[(NSUInteger)i];
        NSString *val = net.closed ? [NSString stringWithFormat:@"%.1f mΩ", net.resistanceMOhm] : (net.damaged ? @"DAMAGED" : @"OPEN");
        [children addObject:BMMakeAXStaticTextLabeled([NSString stringWithFormat:@"%@ continuity", net.label], val, [NSString stringWithFormat:@"inspection.net.%ld", (long)i], BMScreenRectFromViewRect(self, NSMakeRect(12 + 12, 562 + 32 + i * 16.5, 200, 15)))];
    }

    // Bond map pads (card at 12, 250, 224, 304)
    NSRect mapCard = NSMakeRect(12, 250, 224, 304);
    NSInteger netCount = (NSInteger)sample.nets.count;
    for (NSInteger bi = 0; bi < (NSInteger)bonds.count; bi++) {
        BMBond *b = bonds[(NSUInteger)bi];
        if (b.netIndex < 0 || b.netIndex >= netCount) continue;
        BMNet *net = sample.nets[(NSUInteger)b.netIndex];
        NSInteger kind = 0;
        if (b.ordinal == 0) kind = 0;
        else if (b.ordinal == (NSInteger)net.bonds.count - 1) kind = 2;
        else kind = 1;
        NSRect pr = [c mapPadRectForKind:kind netIndex:b.netIndex inRect:mapCard];
        NSString *kindText = kind == 0 ? @"chip pad" : (kind == 2 ? @"line pad" : @"stitch pad");
        NSString *label = [NSString stringWithFormat:@"%@ %@ · GRADE %@", net.label, kindText, [b gradeText]];
        NSInteger bondIndex = bi;
        BMAccessibilityElement *el = BMMakeAXButton(label, [NSString stringWithFormat:@"inspection.map.%ld", (long)bi], BMScreenRectFromViewRect(self, NSInsetRect(pr, -4, -4)), ^BOOL{
            c.selectedBondIndex = bondIndex;
            [c refresh];
            return YES;
        });
        el.bmValue = (bi == sel) ? @"Selected" : @"Not selected";
        [children addObject:el];
    }

    // Selected bond detail + pull readout
    BMBond *sb = (sel >= 0 && sel < (NSInteger)bonds.count) ? bonds[(NSUInteger)sel] : nil;
    NSString *detail;
    if (!sb) {
        detail = @"NO BONDS IN THIS SESSION";
    } else {
        BMNet *net = sample.nets[(NSUInteger)sb.netIndex];
        NSString *ord = sb.ordinal == 0 ? @"1ST BOND" : (sb.ordinal == (NSInteger)net.bonds.count - 1 ? @"2ND BOND" : @"STITCH");
        BOOL defect = sb.defect.length > 0 && ![sb.defect isEqualToString:@"—"];
        NSString *pull = sb.pulled ? [NSString stringWithFormat:@"Pull tested · %.1f gf · %@", sb.strengthGF, [sb breakModeText]]
                                    : [NSString stringWithFormat:@"Damage index %.2f · %@", sb.damage, sb.stitch ? @"stitch bond" : @"wedge bond"];
        detail = [NSString stringWithFormat:@"%@ · %@ · GRADE %@ · Q %.1f%% · %.2f W · %.0f ms · %.0f g · %.0f °C · %.1f gf · %.1f mΩ · %@ · %@",
                  net.label, ord, [sb gradeText], sb.quality, sb.power, sb.timeMS, sb.forceG, sb.temperatureC, sb.strengthGF, sb.resistanceMOhm,
                  defect ? [NSString stringWithFormat:@"DEFECT · %@", sb.defect] : @"No defect detected", pull];
    }
    [children addObject:BMMakeAXStaticTextLabeled(@"Bond detail", detail, @"inspection.detail", BMScreenRectFromViewRect(self, NSMakeRect(246 + 12, 64 + 32, 304 - 24, 340)))];

    NSString *pullValue;
    if (c.pullAnimating) pullValue = [NSString stringWithFormat:@"FORCE RAMP · %.1f gf", c.pullNeedleGF];
    else if (sb && sb.pulled) {
        NSString *verdict = sb.strengthGF >= 5.0 ? @"PASS ≥ 5.0 gf" : (sb.strengthGF >= 3.0 ? @"MARGINAL" : @"FAIL < 3.0 gf");
        pullValue = [NSString stringWithFormat:@"%.1f gf · %@ · %@", sb.strengthGF, [[sb breakModeText] uppercaseString], verdict];
    } else pullValue = @"INTACT";
    [children addObject:BMMakeAXStaticTextLabeled(@"Pull test", pullValue, @"inspection.pullReadout", BMScreenRectFromViewRect(self, NSMakeRect(246 + 16, 456 + 38, 304 - 32, 130)))];

    // Defect gallery (246, 656, 304, 148)
    NSRect galleryRect = NSMakeRect(246, 656, 304, 148);
    NSArray<NSString *> *tileNames = @[@"Non-stick", @"Weak bond", @"Cratering", @"Pad lift", @"Loop sag", @"Heel crack", @"Not severed", @"Short tail"];
    NSArray<NSString *> *tips = @[
        @"Non-stick: insufficient ultrasonic energy or force leaves the wire unattached to the pad.",
        @"Weak bond: under-processed wedge with low strength; heel or wire breaks below 5 gf.",
        @"Cratering: excessive power, force or temperature damages the pad and underlying die.",
        @"Pad lift: over-force or poor metallization lifts the pad during bonding or pull test.",
        @"Loop sag: low loop height lets the wire touch the die edge or neighbouring structures.",
        @"Heel crack: work-hardened heel from too much ultrasonic energy; breaks at low force.",
        @"Not severed: clamp pull-back below 15 % leaves the wire attached after the second bond.",
        @"Short tail: tail under 2 mil cannot start the next first bond; jog wire to reset the tail."
    ];
    for (NSInteger i = 0; i < 8; i++) {
        NSString *tip = tips[(NSUInteger)i];
        BMAccessibilityElement *el = BMMakeAXButton(tileNames[(NSUInteger)i], [NSString stringWithFormat:@"inspection.gallery.%ld", (long)i], BMScreenRectFromViewRect(self, [c galleryTileRect:i inRect:galleryRect]), ^BOOL{
            if (c.onToast) c.onToast(tip);
            return YES;
        });
        el.bmValue = tip;
        [children addObject:el];
    }

    // 4-wire resistance card (560, 64, 248, 142)
    [children addObject:BMMakeAXStaticTextLabeled(@"4-wire resistance", [NSString stringWithFormat:@"%.1f mΩ", s.totalResistanceMOhm], @"inspection.resistance", BMScreenRectFromViewRect(self, NSMakeRect(560 + 12, 64 + 29, 224, 26)))];
    [children addObject:BMMakeAXStaticTextLabeled(@"Resistance detail", [NSString stringWithFormat:@"%ld NETS · %ld BONDS · KELVIN", (long)s.closedNetCount, (long)bonds.count], @"inspection.resistanceStats", BMScreenRectFromViewRect(self, NSMakeRect(560 + 12, 64 + 57, 224, 12)))];
    if (e.resistanceMeasureProgress > 0.0) {
        [children addObject:BMMakeAXStaticTextLabeled(@"Resistance progress", [NSString stringWithFormat:@"MEASURING · %.0f%%", MIN(1.0, e.resistanceMeasureProgress) * 100.0], @"inspection.resistanceProgress", BMScreenRectFromViewRect(self, NSMakeRect(560 + 12, 64 + 77, 224, 20)))];
    }

    // Bond table card (560, 214, 248, 590)
    NSRect tr = NSMakeRect(560, 214, 248, 590);
    NSArray<NSString *> *chipNames = @[@"All", @"A", @"B", @"Issues"];
    NSArray<NSString *> *chipIds = @[@"inspection.filter.all", @"inspection.filter.a", @"inspection.filter.b", @"inspection.filter.issues"];
    NSArray<NSValue *> *chips = [c filterChipRectsInTableRect:tr];
    for (NSInteger i = 0; i < 4; i++) {
        NSInteger filterIdx = i;
        BMAccessibilityElement *el = BMMakeAXButton(chipNames[(NSUInteger)i], chipIds[(NSUInteger)i], BMScreenRectFromViewRect(self, chips[(NSUInteger)i].rectValue), ^BOOL{
            c.filterIndex = filterIdx;
            c.tableScroll = 0;
            [self setNeedsDisplay:YES];
            return YES;
        });
        el.bmValue = (i == c.filterIndex) ? @"Selected" : @"Not selected";
        [children addObject:el];
    }
    NSArray<NSNumber *> *filtered = [c filteredIndices];
    NSInteger visible = 19;
    NSInteger rowY0 = 214 + 74;
    NSInteger shown = 0;
    for (NSInteger row = 0; row < visible; row++) {
        NSInteger fi = c.tableScroll + row;
        if (fi >= (NSInteger)filtered.count) break;
        NSInteger bondIdx = filtered[(NSUInteger)fi].integerValue;
        if (bondIdx < 0 || bondIdx >= (NSInteger)bonds.count) continue;
        BMBond *b = bonds[(NSUInteger)bondIdx];
        BMNet *net = sample.nets[(NSUInteger)b.netIndex];
        NSString *ord = b.ordinal == 0 ? @"1st" : (b.ordinal == (NSInteger)net.bonds.count - 1 ? @"2nd" : @"st");
        NSString *label = [NSString stringWithFormat:@"#%ld %@ %@ · GRADE %@ · Q %.0f · STR %.1f gf · R %.1f mΩ",
                           (long)(bondIdx + 1), net.label, ord, [b gradeText], b.quality, b.strengthGF, b.resistanceMOhm];
        NSInteger capturedBond = bondIdx;
        BMAccessibilityElement *el = BMMakeAXButton(label, [NSString stringWithFormat:@"inspection.row.%ld", (long)row], BMScreenRectFromViewRect(self, NSMakeRect(560, rowY0 + row * 26.0, 248, 24)), ^BOOL{
            c.selectedBondIndex = capturedBond;
            [c refresh];
            return YES;
        });
        NSMutableString *val = [NSMutableString stringWithFormat:@"Bond %ld · %@ · %@", (long)(bondIdx + 1), net.label, ord];
        if (bondIdx == sel) [val appendString:@" · Selected"];
        el.bmValue = val;
        [children addObject:el];
        shown++;
    }
    NSString *tableValue = [NSString stringWithFormat:@"%ld BONDS · %ld SHOWN · FILTER %@ · ROW OFFSET %ld",
                            (long)bonds.count, (long)shown, chipNames[(NSUInteger)MAX(0, MIN(3, c.filterIndex))], (long)c.tableScroll];
    [children addObject:BMMakeAXStaticTextLabeled(@"Bond table", tableValue, @"inspection.table", BMScreenRectFromViewRect(self, NSMakeRect(560 + 14, 214 + 10, 120, 12)))];
    return BMAccessibilityCacheChildren(self, children);
}

- (id)accessibilityHitTest:(NSPoint)point {
    id hit = BMAccessibilityVirtualHitTest(self, point);
    if (hit) return hit;
    return [super accessibilityHitTest:point];
}
@end

@implementation BMInspectionViewController

- (instancetype)init {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _selectedBondIndex = -1;
        _filterIndex = 0;
        _hoverRow = -1;
        _mapRects = [NSMutableArray array];
        _mapBondIndices = [NSMutableArray array];
    }
    return self;
}

- (void)loadView {
    BMInspectionView *v = [[BMInspectionView alloc] initWithFrame:NSMakeRect(0, 0, kInspW, kInspH)];
    v.controller = self;
    v.autoresizingMask = NSViewNotSizable;
    self.view = v;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    __weak BMInspectionViewController *ws = self;
    self.pullButton = [[BMPushButton alloc] initWithTitle:@"PULL TEST" style:BMPushButtonStylePrimary];
    self.pullButton.toolTip = @"Destructive pull test on the selected bond (1.2 s force ramp)";
    self.pullButton.onPress = ^{ [ws requestPullTest]; };
    self.pullButton.accessibilityIdentifier = @"inspection.pull";
    [self.view addSubview:self.pullButton];
    self.measureButton = [[BMPushButton alloc] initWithTitle:@"MEASURE R" style:BMPushButtonStyleCyan];
    self.measureButton.toolTip = @"Run a 4-wire Kelvin resistance measurement across all closed nets";
    self.measureButton.onPress = ^{
        BMInspectionViewController *s = ws; if (!s) return;
        BMSimulationEngine *e = s.engine;
        if (!e || !e.session) return;
        if (e.bonding) { if (s.onToast) s.onToast(@"Bond sequence in progress"); return; }
        [e measureResistance];
        if (s.onToast) s.onToast(@"4-wire resistance · measuring…");
        [s refresh];
    };
    self.measureButton.accessibilityIdentifier = @"inspection.measure";
    [self.view addSubview:self.measureButton];
    self.exportButton = [[BMPushButton alloc] initWithTitle:@"EXPORT CSV" style:BMPushButtonStyleDark];
    self.exportButton.toolTip = @"Export the complete bond log as CSV";
    self.exportButton.onPress = ^{ BMInspectionViewController *s = ws; if (s.onExportCSV) s.onExportCSV(); };
    self.exportButton.accessibilityIdentifier = @"inspection.export";
    [self.view addSubview:self.exportButton];
    [self layoutButtons];
}

- (void)viewDidLayout {
    [super viewDidLayout];
    [self layoutButtons];
}

- (void)layoutButtons {
    self.pullButton.frame = NSMakeRect(462, 16, 104, 32);
    self.measureButton.frame = NSMakeRect(574, 16, 104, 32);
    self.exportButton.frame = NSMakeRect(686, 16, 122, 32);
}

- (void)setEngine:(BMSimulationEngine *)engine {
    _engine = engine;
    [self resetSelection];
    [self refresh];
}

- (void)resetSelection {
    self.selectedBondIndex = (self.engine.session.bonds.count > 0) ? 0 : -1;
    self.filterIndex = 0;
    self.tableScroll = 0;
    self.pullAnimating = NO;
    self.pullProgress = 0;
    self.pullNeedleGF = 0;
    [self.view setNeedsDisplay:YES];
}

- (void)selectBondAtIndex:(NSInteger)index {
    NSArray<BMBond *> *bonds = self.engine.session.bonds;
    if (bonds.count == 0) { self.selectedBondIndex = -1; return; }
    index = MAX(0, MIN((NSInteger)bonds.count - 1, index));
    self.selectedBondIndex = index;
    self.filterIndex = 0;
    NSArray<NSNumber *> *filtered = [self filteredIndices];
    NSUInteger row = [filtered indexOfObject:@(index)];
    NSInteger visible = 19;
    if (row != NSNotFound) {
        NSInteger r = (NSInteger)row;
        if (r < self.tableScroll) self.tableScroll = r;
        if (r >= self.tableScroll + visible) self.tableScroll = r - visible + 1;
    }
    [self refresh];
    [self.view setNeedsDisplay:YES];
}

- (BMBond *)selectedBond {
    NSArray<BMBond *> *bonds = self.engine.session.bonds;
    if (self.selectedBondIndex < 0 || self.selectedBondIndex >= (NSInteger)bonds.count) return nil;
    return bonds[(NSUInteger)self.selectedBondIndex];
}

- (void)refresh {
    BMSession *session = self.engine.session;
    if (!session) {
        self.selectedBondIndex = -1;
        [self.view setNeedsDisplay:YES];
        self.pullButton.enabled = NO;
        self.measureButton.enabled = NO;
        self.exportButton.enabled = NO;
        return;
    }
    NSInteger count = (NSInteger)session.bonds.count;
    if (count == 0) self.selectedBondIndex = -1;
    else if (self.selectedBondIndex < 0 || self.selectedBondIndex >= count) self.selectedBondIndex = 0;
    if (self.pullAnimating) {
        if (self.pullBondIndex < 0 || self.pullBondIndex >= count) self.pullAnimating = NO;
    }
    BMBond *bond = [self selectedBond];
    self.pullButton.enabled = bond != nil && !bond.pulled && !self.pullAnimating && !self.engine.bonding;
    self.measureButton.enabled = !self.engine.bonding && self.engine.resistanceMeasureProgress <= 0.0;
    self.exportButton.enabled = session != nil;
    [self.view setNeedsDisplay:YES];
}

- (NSArray<NSNumber *> *)filteredIndices {
    NSMutableArray<NSNumber *> *out = [NSMutableArray array];
    NSArray<BMBond *> *bonds = self.engine.session.bonds;
    for (NSInteger i = 0; i < (NSInteger)bonds.count; i++) {
        BMBond *b = bonds[(NSUInteger)i];
        BOOL ok = YES;
        if (self.filterIndex == 1) ok = (b.grade == BMBondGradeA);
        else if (self.filterIndex == 2) ok = (b.grade == BMBondGradeB);
        else if (self.filterIndex == 3) ok = (b.grade >= BMBondGradeC);
        if (ok) [out addObject:@(i)];
    }
    return out;
}

- (void)tick:(NSTimeInterval)dt {
    if (self.pullAnimating) {
        NSArray<BMBond *> *bonds = self.engine.session.bonds;
        if (self.pullBondIndex < 0 || self.pullBondIndex >= (NSInteger)bonds.count) {
            self.pullAnimating = NO;
        } else {
            self.pullProgress += (CGFloat)(dt / 1.2);
            if (self.pullProgress >= 1.0) {
                self.pullProgress = 1.0;
                self.pullAnimating = NO;
                BMBond *bond = bonds[(NSUInteger)self.pullBondIndex];
                [self.engine pullTestBond:bond];
                self.pullNeedleGF = bond.strengthGF;
                if (self.onToast) self.onToast([NSString stringWithFormat:@"Pull test · %.1f gf · %@", bond.strengthGF, [bond breakModeText]]);
                [self refresh];
            } else {
                self.pullNeedleGF = self.pullProgress * self.pullPeakGF;
                [self.view setNeedsDisplay:YES];
            }
        }
    }
    if (self.engine.resistanceMeasureProgress > 0.0) [self.view setNeedsDisplay:YES];
}

#pragma mark - Actions

- (void)requestPullTest {
    BMBond *bond = [self selectedBond];
    if (!bond) { if (self.onToast) self.onToast(@"No bond selected"); return; }
    if (bond.pulled) { if (self.onToast) self.onToast(@"Bond already tested — select an intact bond"); return; }
    if (self.pullAnimating) return;
    if (self.engine.bonding) { if (self.onToast) self.onToast(@"Bond sequence in progress"); return; }
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = [NSString stringWithFormat:@"Pull test %@ bond %ld?", self.engine.session.sample.nets[bond.netIndex].label, (long)(bond.ordinal + 1)];
    alert.informativeText = @"Pull testing is destructive. The wire is pulled to failure and the bond is permanently deformed. A pad lift or crater also flags the net.";
    [alert addButtonWithTitle:@"Pull Test"];
    [alert addButtonWithTitle:@"Cancel"];
    __weak BMInspectionViewController *ws = self;
    void (^go)(void) = ^{
        BMInspectionViewController *s = ws; if (!s) return;
        s.pullBondIndex = s.selectedBondIndex;
        s.pullPeakGF = bond.strengthGF * 1.04 + 0.15;
        s.pullProgress = 0;
        s.pullNeedleGF = 0;
        s.pullAnimating = YES;
        if (s.onToast) s.onToast(@"Pull test · force ramp 0 → failure");
        [s refresh];
    };
    NSWindow *window = self.view.window;
    if (window) {
        [alert beginSheetModalForWindow:window completionHandler:^(NSModalResponse response) {
            if (response == NSAlertFirstButtonReturn) go();
        }];
    } else if ([alert runModal] == NSAlertFirstButtonReturn) {
        go();
    }
}

- (NSArray<NSValue *> *)filterChipRectsInTableRect:(NSRect)tr {
    NSArray<NSNumber *> *widths = @[@42, @28, @28, @54];
    NSMutableArray<NSValue *> *rects = [NSMutableArray array];
    CGFloat x = tr.origin.x + 12;
    for (NSNumber *w in widths) {
        [rects addObject:[NSValue valueWithRect:NSMakeRect(x, tr.origin.y + 30, w.doubleValue, 20)]];
        x += w.doubleValue + 6;
    }
    return rects;
}

- (NSRect)galleryTileRect:(NSInteger)i inRect:(NSRect)r {
    CGFloat tw = (r.size.width - 20.0 - 18.0) / 4.0;
    NSInteger col = i % 4, row = i / 4;
    return NSMakeRect(r.origin.x + 10 + col * (tw + 6.0), r.origin.y + 30 + row * 58.0, tw, 52);
}

- (void)handleClickAtPoint:(NSPoint)p event:(NSEvent *)event {
    // Map pads
    for (NSUInteger i = 0; i < self.mapRects.count; i++) {
        NSRect r = self.mapRects[i].rectValue;
        if (NSPointInRect(p, NSInsetRect(r, -3, -4))) {
            self.selectedBondIndex = self.mapBondIndices[i].integerValue;
            [self refresh];
            return;
        }
    }
    // Table filter chips
    NSRect tr = NSMakeRect(560, 214, 248, 590);
    NSArray<NSValue *> *chips = [self filterChipRectsInTableRect:tr];
    for (NSInteger i = 0; i < (NSInteger)chips.count; i++) {
        if (NSPointInRect(p, chips[(NSUInteger)i].rectValue)) {
            self.filterIndex = i;
            self.tableScroll = 0;
            [self.view setNeedsDisplay:YES];
            return;
        }
    }
    // Table rows
    if (p.x >= tr.origin.x && p.x <= NSMaxX(tr) && p.y >= tr.origin.y + 74 && p.y <= NSMaxY(tr) - 8) {
        NSInteger row = (NSInteger)floor((p.y - (tr.origin.y + 74)) / 26.0);
        NSArray<NSNumber *> *filtered = [self filteredIndices];
        NSInteger idx = self.tableScroll + row;
        if (row >= 0 && row < 19 && idx < (NSInteger)filtered.count) {
            self.selectedBondIndex = filtered[(NSUInteger)idx].integerValue;
            [self refresh];
            return;
        }
    }
    // Defect gallery
    NSRect gr = NSMakeRect(246, 656, 304, 148);
    NSArray<NSString *> *tips = @[
        @"Non-stick: insufficient ultrasonic energy or force leaves the wire unattached to the pad.",
        @"Weak bond: under-processed wedge with low strength; heel or wire breaks below 5 gf.",
        @"Cratering: excessive power, force or temperature damages the pad and underlying die.",
        @"Pad lift: over-force or poor metallization lifts the pad during bonding or pull test.",
        @"Loop sag: low loop height lets the wire touch the die edge or neighbouring structures.",
        @"Heel crack: work-hardened heel from too much ultrasonic energy; breaks at low force.",
        @"Not severed: clamp pull-back below 15 % leaves the wire attached after the second bond.",
        @"Short tail: tail under 2 mil cannot start the next first bond; jog wire to reset the tail."
    ];
    for (NSInteger i = 0; i < 8; i++) {
        if (NSPointInRect(p, [self galleryTileRect:i inRect:gr])) {
            if (self.onToast) self.onToast(tips[(NSUInteger)i]);
            return;
        }
    }
}

- (void)handleScroll:(NSEvent *)event {
    NSArray<NSNumber *> *filtered = [self filteredIndices];
    NSInteger maxScroll = MAX(0, (NSInteger)filtered.count - 19);
    CGFloat dy = event.scrollingDeltaY;
    if (fabs(dy) < 0.01) return;
    NSInteger step = event.hasPreciseScrollingDeltas ? MAX(1, (NSInteger)round(fabs(dy) / 18.0)) : 1;
    NSInteger next = self.tableScroll + (dy > 0 ? -step : step);
    next = MAX(0, MIN(maxScroll, next));
    if (next != self.tableScroll) {
        self.tableScroll = next;
        [self.view setNeedsDisplay:YES];
    }
}

#pragma mark - Drawing

- (void)drawHeader {
    BMDrawTrackingText(@"INSPECTION", NSMakeRect(16, 10, 200, 22), [BMTheme displayFont:17 weight:NSFontWeightBold], [BMTheme text], 1.2, NSTextAlignmentLeft);
    BMSession *s = self.engine.session;
    NSString *sub = [NSString stringWithFormat:@"%@ · %@ · %ld BONDS · YIELD %.1f%%", s.sample.identifier, s.sample.lot, (long)s.bonds.count, s.yieldPercent];
    BMDrawText(sub, NSMakeRect(16, 35, 430, 16), [BMTheme monoFont:9.5 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
    [[[BMTheme hairline] colorWithAlphaComponent:0.7] setFill];
    BMFillRect(NSMakeRect(12, 61, kInspW - 24, 1));
}

- (void)drawYieldCard:(NSRect)r session:(BMSession *)session {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"YIELD & GRADES", BMIRect(r, 14, 10, 150, 12), [BMTheme textDim]);
    BMDrawText(@"GRADE A / TOTAL", BMIRect(r, 110, 10, 100, 12), [BMTheme labelFont:7.5], [[BMTheme textDim] colorWithAlphaComponent:0.7], NSTextAlignmentRight);
    CGFloat yield = session.yieldPercent;
    NSColor *yc = yield >= 90.0 ? [BMTheme green] : (yield >= 75.0 ? [BMTheme amber] : [BMTheme red]);
    NSPoint c = NSMakePoint(r.origin.x + 56, r.origin.y + 92);
    CGFloat rad = 34;
    NSBezierPath *bg = BMArcPath(c, rad, 0, 360, NO);
    [[[NSColor whiteColor] colorWithAlphaComponent:0.08] setStroke];
    bg.lineWidth = 9;
    [bg stroke];
    if (yield > 0.01) {
        NSBezierPath *arc = BMArcPath(c, rad, 90, 90 - 360.0 * (yield / 100.0), YES);
        [arc setLineCapStyle:NSLineCapStyleRound];
        [yc setStroke];
        arc.lineWidth = 9;
        [arc stroke];
    }
    BMDrawText([NSString stringWithFormat:@"%.1f%%", yield], BMIRect(r, 20, 76, 72, 22), [BMTheme monoFont:15 weight:NSFontWeightBold], yc, NSTextAlignmentCenter);
    BMDrawTrackingText(@"YIELD", BMIRect(r, 20, 97, 72, 11), [BMTheme labelFont:7.5], [BMTheme textDim], 1.0, NSTextAlignmentCenter);

    NSInteger counts[5] = {0, 0, 0, 0, 0};
    for (BMBond *b in session.bonds) if (b.grade >= 0 && b.grade < 5) counts[b.grade]++;
    NSInteger maxCount = 1;
    for (int i = 0; i < 5; i++) maxCount = MAX(maxCount, counts[i]);
    NSArray<NSString *> *names = @[@"A", @"B", @"C", @"D", @"F"];
    for (NSInteger i = 0; i < 5; i++) {
        CGFloat y = r.origin.y + 42 + i * 20;
        BMBondGrade g = (BMBondGrade)i;
        NSColor *gc = [BMTheme colorForGrade:g];
        BMDrawText(names[(NSUInteger)i], NSMakeRect(r.origin.x + 110, y, 16, 12), [BMTheme monoFont:9.5 weight:NSFontWeightBold], gc, NSTextAlignmentLeft);
        BMDrawText([NSString stringWithFormat:@"%ld", (long)counts[i]], NSMakeRect(r.origin.x + 128, y, 20, 12), [BMTheme monoFont:9 weight:NSFontWeightMedium], counts[i] > 0 ? [BMTheme text] : [BMTheme textDim], NSTextAlignmentLeft);
        NSRect track = NSMakeRect(r.origin.x + 150, y + 3, 46, 5);
        BMFillRoundedRect(track, 2.5, [[NSColor whiteColor] colorWithAlphaComponent:0.07], nil, 0);
        CGFloat w = 46.0 * (CGFloat)counts[i] / (CGFloat)maxCount;
        if (w > 1) BMFillRoundedRect(NSMakeRect(track.origin.x, track.origin.y, w, 5), 2.5, gc, nil, 0);
    }
    [[[BMTheme hairline] colorWithAlphaComponent:0.55] setFill];
    BMFillRect(NSMakeRect(r.origin.x + 12, r.origin.y + 146, r.size.width - 24, 1));
    NSString *stats = [NSString stringWithFormat:@"GOOD %ld/%ld · AVG Q %.1f%% · %.1f gf", (long)session.goodBondCount, (long)session.bonds.count, session.averageQuality, session.averageStrengthGF];
    BMDrawText(stats, BMIRect(r, 12, 154, r.size.width - 24, 12), [BMTheme monoFont:8 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentCenter);
}

- (NSRect)mapPadRectForKind:(NSInteger)kind netIndex:(NSInteger)idx inRect:(NSRect)r {
    NSInteger total = (NSInteger)self.engine.session.sample.nets.count;
    NSInteger perSide = (total + 1) / 2;
    BOOL left = (idx % 2 == 0);
    NSInteger row = idx / 2;
    // Keep the lowest row clear of the sample-ID caption at the bottom of the die.
    CGFloat yTop = r.origin.y + 46, yBot = r.origin.y + r.size.height - 42;
    CGFloat spacing = perSide > 1 ? (yBot - yTop) / (CGFloat)(perSide - 1) : 0;
    CGFloat cy = yTop + row * spacing;
    CGFloat dieX = r.origin.x + (r.size.width - 64.0) / 2.0;
    CGFloat dieW = 64.0;
    if (kind == 0) { // chip pad
        return NSMakeRect(left ? dieX - 14 : dieX + dieW + 2, cy - 5, 12, 10);
    } else if (kind == 1) { // stitch pad
        return NSMakeRect(left ? dieX - 34 : dieX + dieW + 22, cy - 5, 12, 10);
    }
    return NSMakeRect(left ? dieX - 64 : dieX + dieW + 46, cy - 6, 18, 12);
}

- (void)drawMapCard:(NSRect)r session:(BMSession *)session {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"BOND MAP", BMIRect(r, 14, 10, 100, 12), [BMTheme textDim]);
    BMDrawText(@"CLICK A PAD", BMIRect(r, r.size.width - 108, 10, 94, 12), [BMTheme labelFont:7.5], [[BMTheme textDim] colorWithAlphaComponent:0.7], NSTextAlignmentRight);
    [self.mapRects removeAllObjects];
    [self.mapBondIndices removeAllObjects];

    CGFloat dieX = r.origin.x + (r.size.width - 64.0) / 2.0, dieY = r.origin.y + 34, dieW = 64.0, dieH = r.size.height - 48;
    NSRect dieRect = NSMakeRect(dieX, dieY, dieW, dieH);
    NSBezierPath *dp = [NSBezierPath bezierPathWithRoundedRect:dieRect xRadius:4 yRadius:4];
    NSGradient *dg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"28324F"], [BMTheme colorWithHex:@"1B223A"], [BMTheme colorWithHex:@"13192B"]]];
    [dg drawInBezierPath:dp angle:-70];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.16] setStroke];
    dp.lineWidth = 1.0;
    [dp stroke];
    // dicing street / alignment cross
    [[[NSColor whiteColor] colorWithAlphaComponent:0.10] setStroke];
    NSBezierPath *cross = [NSBezierPath bezierPath];
    NSPoint cc = NSMakePoint(NSMidX(dieRect), NSMidY(dieRect) - 6);
    [cross moveToPoint:NSMakePoint(cc.x - 7, cc.y)]; [cross lineToPoint:NSMakePoint(cc.x + 7, cc.y)];
    [cross moveToPoint:NSMakePoint(cc.x, cc.y - 7)]; [cross lineToPoint:NSMakePoint(cc.x, cc.y + 7)];
    cross.lineWidth = 0.8;
    [cross stroke];

    NSInteger netCount = (NSInteger)session.sample.nets.count;
    // wires first
    for (BMNet *net in session.sample.nets) {
        if (net.bonds.count < 2) continue;
        NSBezierPath *wire = [NSBezierPath bezierPath];
        for (NSInteger j = 0; j < (NSInteger)net.bonds.count; j++) {
            BMBond *b = net.bonds[(NSUInteger)j];
            NSInteger kind = 0;
            if (b.ordinal == 0) kind = 0;
            else if (b.ordinal == (NSInteger)net.bonds.count - 1) kind = 2;
            else kind = 1;
            NSRect pr = [self mapPadRectForKind:kind netIndex:net.index inRect:r];
            NSPoint pt = NSMakePoint(NSMidX(pr), NSMidY(pr));
            if (j == 0) [wire moveToPoint:pt]; else [wire lineToPoint:pt];
        }
        wire.lineWidth = net.closed ? 1.5 : 1.0;
        [(net.closed ? [BMTheme colorWithHex:@"DCE3EB"] : [[BMTheme amber] colorWithAlphaComponent:0.55]) setStroke];
        [wire stroke];
    }
    // pads, labels, hits
    for (NSInteger i = 0; i < netCount; i++) {
        BMNet *net = session.sample.nets[(NSUInteger)i];
        NSInteger perSide = (netCount + 1) / 2;
        NSInteger row = i / 2;
        BOOL left = (i % 2 == 0);
        CGFloat yTop = r.origin.y + 46, yBot = r.origin.y + r.size.height - 42;
        CGFloat spacing = perSide > 1 ? (yBot - yTop) / (CGFloat)(perSide - 1) : 0;
        CGFloat cy = yTop + row * spacing;
        // net label inside die
        NSRect lr = left ? NSMakeRect(dieX + 2, cy - 6, 28, 12) : NSMakeRect(dieX + dieW - 30, cy - 6, 28, 12);
        BMDrawText(net.label, lr, [BMTheme monoFont:6.2 weight:NSFontWeightMedium], [[NSColor whiteColor] colorWithAlphaComponent:0.62], left ? NSTextAlignmentRight : NSTextAlignmentLeft);

        // unbonded pads
        for (NSInteger kind = 0; kind < 3; kind++) {
            NSRect pr = [self mapPadRectForKind:kind netIndex:i inRect:r];
            BOOL has = NO;
            for (BMBond *b in net.bonds) {
                NSInteger bk = 0;
                if (b.ordinal == 0) bk = 0;
                else if (b.ordinal == (NSInteger)net.bonds.count - 1) bk = 2;
                else bk = 1;
                if (bk == kind) has = YES;
            }
            if (!has) {
                BMFillRoundedRect(pr, 2, [[BMTheme colorWithHex:@"2B313B"] colorWithAlphaComponent:0.8], [[NSColor whiteColor] colorWithAlphaComponent:0.14], 0.7);
            }
        }
        // bonded pads
        for (NSInteger j = 0; j < (NSInteger)net.bonds.count; j++) {
            BMBond *b = net.bonds[(NSUInteger)j];
            NSInteger kind = 0;
            if (b.ordinal == 0) kind = 0;
            else if (b.ordinal == (NSInteger)net.bonds.count - 1) kind = 2;
            else kind = 1;
            NSRect pr = [self mapPadRectForKind:kind netIndex:i inRect:r];
            NSColor *gc = [BMTheme colorForGrade:b.grade];
            BMFillRoundedRect(pr, 2.5, gc, [[NSColor whiteColor] colorWithAlphaComponent:0.35], 0.7);
            NSInteger globalIdx = (NSInteger)[session.bonds indexOfObjectIdenticalTo:b];
            if (globalIdx != NSNotFound) {
                [self.mapRects addObject:[NSValue valueWithRect:pr]];
                [self.mapBondIndices addObject:@(globalIdx)];
            }
            if (globalIdx == self.selectedBondIndex) {
                NSRect ring = NSInsetRect(pr, -3.5, -3.5);
                [[BMTheme amber] setStroke];
                NSBezierPath *rp = [NSBezierPath bezierPathWithRoundedRect:ring xRadius:3.5 yRadius:3.5];
                rp.lineWidth = 1.6;
                [rp stroke];
            }
        }
    }
    BMDrawText(session.sample.identifier, NSMakeRect(dieX, dieY + dieH - 18, dieW, 12), [BMTheme monoFont:7.5 weight:NSFontWeightSemibold], [[NSColor whiteColor] colorWithAlphaComponent:0.75], NSTextAlignmentCenter);
    BMDrawText(@"CHIP", BMIRect(r, 14, r.size.height - 18, 50, 10), [BMTheme labelFont:6.5], [[BMTheme textDim] colorWithAlphaComponent:0.7], NSTextAlignmentLeft);
    BMDrawText(@"LINE", BMIRect(r, r.size.width - 64, r.size.height - 18, 50, 10), [BMTheme labelFont:6.5], [[BMTheme textDim] colorWithAlphaComponent:0.7], NSTextAlignmentRight);
}

- (void)drawContinuityCard:(NSRect)r session:(BMSession *)session {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"NET CONTINUITY", BMIRect(r, 14, 10, 120, 12), [BMTheme textDim]);
    BOOL all = [self.engine allNetsClosed];
    BMDrawText(all ? @"ALL CLOSED" : [NSString stringWithFormat:@"%ld/%ld CLOSED", (long)session.closedNetCount, (long)session.sample.nets.count],
               BMIRect(r, r.size.width - 110, 10, 96, 12), [BMTheme monoFont:8 weight:NSFontWeightSemibold], all ? [BMTheme green] : [BMTheme amber], NSTextAlignmentRight);
    NSInteger n = (NSInteger)session.sample.nets.count;
    for (NSInteger i = 0; i < n && i < 12; i++) {
        BMNet *net = session.sample.nets[(NSUInteger)i];
        CGFloat y = r.origin.y + 32 + i * 16.5;
        NSColor *dc = net.damaged ? [BMTheme red] : (net.closed ? [BMTheme green] : [[BMTheme textDim] colorWithAlphaComponent:0.6]);
        [dc setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(r.origin.x + 14, y + 4, 5, 5)] fill];
        BMDrawText(net.label, NSMakeRect(r.origin.x + 26, y, 86, 13), [BMTheme monoFont:8.5 weight:NSFontWeightMedium], net.closed ? [BMTheme text] : [BMTheme textDim], NSTextAlignmentLeft);
        BMDrawText(net.closed ? [NSString stringWithFormat:@"%.1f mΩ", net.resistanceMOhm] : (net.damaged ? @"DAMAGED" : @"OPEN"),
                   NSMakeRect(r.origin.x + 112, y, 98, 13), [BMTheme monoFont:8 weight:NSFontWeightMedium],
                   net.damaged ? [BMTheme red] : (net.closed ? [BMTheme textDim] : [BMTheme amber]), NSTextAlignmentRight);
    }
}

- (void)drawDetailCard:(NSRect)r session:(BMSession *)session bond:(BMBond *)bond {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"BOND DETAIL", BMIRect(r, 14, 10, 100, 12), [BMTheme textDim]);
    if (!bond) {
        BMDrawText(@"NO BONDS IN THIS SESSION", BMIRect(r, 0, r.size.height / 2 - 8, r.size.width, 16), [BMTheme displayFont:11 weight:NSFontWeightSemibold], [BMTheme textDim], NSTextAlignmentCenter);
        return;
    }
    BMNet *net = session.sample.nets[bond.netIndex];
    NSString *ordText = bond.ordinal == 0 ? @"1ST BOND" : (bond.ordinal == (NSInteger)net.bonds.count - 1 ? @"2ND BOND" : @"STITCH");
    BMDrawText([NSString stringWithFormat:@"%@ · %@", net.label, ordText], BMIRect(r, r.size.width - 170, 10, 156, 12), [BMTheme monoFont:8.5 weight:NSFontWeightSemibold], [BMTheme amber], NSTextAlignmentRight);

    // Micrograph crop
    NSRect micro = BMIRect(r, 12, 32, r.size.width - 24, 102);
    NSBezierPath *mp = [NSBezierPath bezierPathWithRoundedRect:micro xRadius:7 yRadius:7];
    [NSGraphicsContext saveGraphicsState];
    [mp addClip];
    BMFillGradient(micro, @[[BMTheme colorWithHex:@"20272D"], [BMTheme colorWithHex:@"0D1115"]], -90);
    NSRect padRect = NSMakeRect(NSMidX(micro) - 88, NSMidY(micro) - 22, 176, 52);
    NSColor *padCol = bond.ordinal == 0 ? BMIMetalColor(session.sample.padMetal) : [BMTheme gold];
    NSGradient *pg = [[NSGradient alloc] initWithColors:@[[[NSColor whiteColor] colorWithAlphaComponent:0.34], padCol, [padCol blendedColorWithFraction:0.55 ofColor:[NSColor blackColor]]]];
    [pg drawInBezierPath:[NSBezierPath bezierPathWithRoundedRect:padRect xRadius:5 yRadius:5] relativeCenterPosition:NSMakePoint(-0.3, 0.4)];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.35] setStroke];
    NSBezierPath *pp = [NSBezierPath bezierPathWithRoundedRect:padRect xRadius:5 yRadius:5];
    pp.lineWidth = 1.0;
    [pp stroke];
    // wire entering from top and wedge foot
    NSBezierPath *wire = [NSBezierPath bezierPath];
    [wire moveToPoint:NSMakePoint(NSMidX(micro) - 58, NSMinY(micro) - 2)];
    [wire curveToPoint:NSMakePoint(NSMidX(micro) - 6, NSMidY(micro) - 4) controlPoint1:NSMakePoint(NSMidX(micro) - 52, NSMidY(micro) - 6) controlPoint2:NSMakePoint(NSMidX(micro) - 28, NSMidY(micro) - 12)];
    [wire setLineCapStyle:NSLineCapStyleRound];
    [[[NSColor blackColor] colorWithAlphaComponent:0.45] setStroke];
    NSBezierPath *ws = [wire copy]; NSAffineTransform *tf = [NSAffineTransform transform]; [tf translateXBy:2 yBy:-3]; [ws transformUsingAffineTransform:tf]; ws.lineWidth = 5; [ws stroke];
    [[BMTheme colorWithHex:@"E2E8EF"] setStroke]; wire.lineWidth = 3.2; [wire stroke];
    // wedge foot impression
    NSRect foot = NSMakeRect(NSMidX(micro) - 34, NSMidY(micro) - 8, 62, 18);
    NSGradient *fg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"8A94A0"], [BMTheme colorWithHex:@"444C56"]]];
    [fg drawInBezierPath:[NSBezierPath bezierPathWithRoundedRect:foot xRadius:7 yRadius:7] angle:0];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.55] setStroke];
    NSBezierPath *fl = [NSBezierPath bezierPathWithRoundedRect:foot xRadius:7 yRadius:7]; fl.lineWidth = 0.8; [fl stroke];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.45] setFill];
    BMFillRect(NSMakeRect(NSMinX(foot) + 8, NSMidY(foot) - 1, 44, 1.2));
    // grain noise and vignette
    BMDrawNoise(micro, 0.10);
    BMDrawVignette(micro, 0.38);
    NSColor *gc = [BMTheme colorForGrade:bond.grade];
    BMFillRoundedRect(NSMakeRect(NSMaxX(micro) - 86, NSMinY(micro) + 8, 78, 20), 10, [[BMTheme colorWithHex:@"080B0F"] colorWithAlphaComponent:0.72], [[gc colorWithAlphaComponent:0.75] colorWithAlphaComponent:1.0], 1.0);
    BMDrawText([NSString stringWithFormat:@"GRADE %@", [bond gradeText]], NSMakeRect(NSMaxX(micro) - 86, NSMinY(micro) + 8, 78, 20), [BMTheme monoFont:8.5 weight:NSFontWeightBold], gc, NSTextAlignmentCenter);
    BMDrawText(@"POST-BOND · 40×", NSMakeRect(NSMinX(micro) + 10, NSMaxY(micro) - 19, 120, 12), [BMTheme labelFont:7.5], [[BMTheme text] colorWithAlphaComponent:0.85], NSTextAlignmentLeft);
    [NSGraphicsContext restoreGraphicsState];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.12] setStroke];
    mp.lineWidth = 1.0; [mp stroke];

    // Parameters grid 3x2
    NSArray<NSString *> *labels = @[@"POWER", @"TIME", @"FORCE", @"STAGE", @"STRENGTH", @"CONTACT"];
    NSArray<NSString *> *values = @[
        [NSString stringWithFormat:@"%.2f W", bond.power], [NSString stringWithFormat:@"%.0f ms", bond.timeMS],
        [NSString stringWithFormat:@"%.0f g", bond.forceG], [NSString stringWithFormat:@"%.0f °C", bond.temperatureC],
        [NSString stringWithFormat:@"%.1f gf", bond.strengthGF], [NSString stringWithFormat:@"%.1f mΩ", bond.resistanceMOhm]
    ];
    CGFloat colW = (r.size.width - 24) / 3.0;
    for (NSInteger i = 0; i < 6; i++) {
        NSInteger col = i % 3, row = i / 3;
        CGFloat x = r.origin.x + 12 + col * colW;
        CGFloat y = r.origin.y + 140 + row * 31;
        BMDrawTrackingText(labels[(NSUInteger)i], NSMakeRect(x, y, colW - 4, 10), [BMTheme labelFont:7], [BMTheme textDim], 0.8, NSTextAlignmentLeft);
        BMDrawText(values[(NSUInteger)i], NSMakeRect(x, y + 11, colW - 4, 16), [BMTheme monoFont:11 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
    }
    [[[BMTheme hairline] colorWithAlphaComponent:0.5] setFill];
    BMFillRect(NSMakeRect(r.origin.x + 12, r.origin.y + 207, r.size.width - 24, 1));

    // Quality breakdown
    BMDrawTrackingText(@"QUALITY BREAKDOWN", BMIRect(r, 14, 214, 180, 11), [BMTheme labelFont:7.5], [BMTheme textDim], 0.9, NSTextAlignmentLeft);
    BMDrawText([NSString stringWithFormat:@"Q %.1f%%", bond.quality], BMIRect(r, r.size.width - 104, 213, 90, 12), [BMTheme monoFont:9 weight:NSFontWeightBold], [BMTheme colorForGrade:bond.grade], NSTextAlignmentRight);
    BMRecipe *recipe = session.recipe;
    BMSample *sample = session.sample;
    CGFloat pStar, tStar, fStar, tempStar, sP, sT, sF, sTemp;
    [BMBondPhysics targetsForSample:sample recipe:recipe ordinal:(bond.ordinal == 0 ? 0 : 1)
                              power:&pStar time:&tStar force:&fStar temp:&tempStar sigmaP:&sP sigmaT:&sT sigmaF:&sF sigmaTemp:&sTemp];
    CGFloat qP = exp(-0.5 * pow((bond.power - pStar) / fmax(sP, 1e-6), 2.0));
    CGFloat qT = exp(-0.5 * pow((bond.timeMS - tStar) / fmax(sT, 1e-6), 2.0));
    CGFloat qF = exp(-0.5 * pow((bond.forceG - fStar) / fmax(sF, 1e-6), 2.0));
    CGFloat qTemp = exp(-0.5 * pow((bond.temperatureC - tempStar) / fmax(sTemp, 1e-6), 2.0));
    CGFloat qR = recipe.rampEnabled ? 1.0 : (sample.fragile ? 0.55 : 0.90);
    NSArray<NSString *> *barNames = @[@"POWER", @"TIME", @"FORCE", @"TEMP", @"RAMP"];
    CGFloat qs[5] = {qP, qT, qF, qTemp, qR};
    for (NSInteger i = 0; i < 5; i++) {
        CGFloat y = r.origin.y + 232 + i * 18;
        CGFloat q = qs[i];
        NSColor *bc = q >= 0.85 ? [BMTheme green] : (q >= 0.65 ? [BMTheme cyan] : (q >= 0.45 ? [BMTheme amber] : [BMTheme red]));
        BMDrawText(barNames[(NSUInteger)i], NSMakeRect(r.origin.x + 14, y, 42, 12), [BMTheme labelFont:7.5], [BMTheme textDim], NSTextAlignmentLeft);
        NSRect track = NSMakeRect(r.origin.x + 60, y + 4, 180, 5);
        BMFillRoundedRect(track, 2.5, [[NSColor whiteColor] colorWithAlphaComponent:0.07], nil, 0);
        CGFloat w = 180.0 * q;
        if (w > 1.0) BMFillRoundedRect(NSMakeRect(track.origin.x, track.origin.y, w, 5), 2.5, bc, nil, 0);
        BMDrawText([NSString stringWithFormat:@"%.0f%%", q * 100.0], NSMakeRect(r.origin.x + 246, y, 44, 12), [BMTheme monoFont:8 weight:NSFontWeightMedium], bc, NSTextAlignmentRight);
    }
    BOOL defect = bond.defect.length > 0 && ![bond.defect isEqualToString:@"—"];
    NSString *defLine = defect ? [NSString stringWithFormat:@"DEFECT · %@", bond.defect] : @"No defect detected · wedge foot and heel continuous";
    BMDrawText(defLine, BMIRect(r, 14, 328, r.size.width - 28, 13), [BMTheme textFont:9.5 weight:NSFontWeightMedium], defect ? [BMTheme red] : [BMTheme green], NSTextAlignmentLeft);
    NSString *extra = bond.pulled ? [NSString stringWithFormat:@"Pull tested · %.1f gf · %@", bond.strengthGF, [bond breakModeText]]
                                  : [NSString stringWithFormat:@"Damage index %.2f · %@", bond.damage, bond.stitch ? @"stitch bond" : @"wedge bond"];
    BMDrawText(extra, BMIRect(r, 14, 348, r.size.width - 28, 13), [BMTheme monoFont:8.5 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
}

- (void)drawPullCard:(NSRect)r session:(BMSession *)session bond:(BMBond *)bond {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"PULL TEST", BMIRect(r, 14, 10, 100, 12), [BMTheme textDim]);
    BMDrawText(self.pullAnimating ? @"MEASURING" : @"DESTRUCTIVE · 0–16 gf", BMIRect(r, r.size.width - 150, 10, 136, 12), [BMTheme labelFont:7.5], self.pullAnimating ? [BMTheme amber] : [[BMTheme red] colorWithAlphaComponent:0.8], NSTextAlignmentRight);

    NSPoint c = NSMakePoint(r.origin.x + 90, r.origin.y + 122);
    CGFloat rad = 58;
    // arc track
    NSBezierPath *track = BMArcPath(c, rad, 180, 360, NO);
    [track setLineCapStyle:NSLineCapStyleRound];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.10] setStroke];
    track.lineWidth = 8;
    [track stroke];
    CGFloat needleGF = 0;
    if (self.pullAnimating) needleGF = self.pullNeedleGF;
    else if (bond && bond.pulled) needleGF = bond.strengthGF;
    CGFloat frac = [BMMachineLimits clamp:needleGF / 16.0 min:0 max:1];
    if (frac > 0.005) {
        NSBezierPath *val = BMArcPath(c, rad, 180, 180 + 180 * frac, NO);
        [val setLineCapStyle:NSLineCapStyleRound];
        NSColor *vc = needleGF >= 5.0 ? [BMTheme green] : (needleGF >= 3.0 ? [BMTheme amber] : [BMTheme red]);
        [vc setStroke];
        val.lineWidth = 8;
        [val stroke];
    }
    // ticks
    for (NSInteger v = 0; v <= 16; v += 2) {
        CGFloat a = (180.0 + 180.0 * (CGFloat)v / 16.0) * M_PI / 180.0;
        CGFloat r0 = rad + 6, r1 = rad + (v % 4 == 0 ? 12 : 9);
        NSPoint p0 = NSMakePoint(c.x + cos(a) * r0, c.y + sin(a) * r0);
        NSPoint p1 = NSMakePoint(c.x + cos(a) * r1, c.y + sin(a) * r1);
        NSBezierPath *tick = [NSBezierPath bezierPath];
        [tick moveToPoint:p0]; [tick lineToPoint:p1];
        [[[NSColor whiteColor] colorWithAlphaComponent:v % 4 == 0 ? 0.55 : 0.25] setStroke];
        tick.lineWidth = v % 4 == 0 ? 1.2 : 0.8;
        [tick stroke];
        if (v == 0 || v == 8 || v == 16) {
            CGFloat rl = rad + 22;
            NSPoint lp = NSMakePoint(c.x + cos(a) * rl, c.y + sin(a) * rl);
            BMDrawText([NSString stringWithFormat:@"%ld", (long)v], NSMakeRect(lp.x - 12, lp.y - 6, 24, 11), [BMTheme monoFont:7 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentCenter);
        }
    }
    // needle
    CGFloat ang = (180.0 + 180.0 * frac) * M_PI / 180.0;
    NSPoint tip = NSMakePoint(c.x + cos(ang) * (rad - 13), c.y + sin(ang) * (rad - 13));
    NSBezierPath *needle = [NSBezierPath bezierPath];
    [needle moveToPoint:NSMakePoint(c.x - cos(ang) * 8, c.y - sin(ang) * 8)]; [needle lineToPoint:tip];
    [needle setLineCapStyle:NSLineCapStyleRound];
    [[BMTheme amber] setStroke];
    needle.lineWidth = 2.0;
    [needle stroke];
    [[BMTheme colorWithHex:@"2A3038"] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - 6, c.y - 6, 12, 12)] fill];
    [[BMTheme amber] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - 2.5, c.y - 2.5, 5, 5)] fill];

    // digital readout
    NSColor *vc = needleGF >= 5.0 ? [BMTheme green] : (needleGF >= 3.0 ? [BMTheme amber] : [BMTheme textDim]);
    if (bond || self.pullAnimating) {
        BMDrawText([NSString stringWithFormat:@"%.1f gf", needleGF], BMIRect(r, 16, 145, 148, 24), [BMTheme monoFont:17 weight:NSFontWeightBold], vc, NSTextAlignmentCenter);
    } else {
        BMDrawText(@"— gf", BMIRect(r, 16, 145, 148, 24), [BMTheme monoFont:17 weight:NSFontWeightBold], [BMTheme textDim], NSTextAlignmentCenter);
    }
    BMDrawTrackingText(self.pullAnimating ? @"FORCE RAMP" : @"PEAK FORCE", BMIRect(r, 16, 171, 148, 10), [BMTheme labelFont:7.5], [BMTheme textDim], 1.0, NSTextAlignmentCenter);

    CGFloat x = r.origin.x + 176, w = r.size.width - 190;
    if (self.pullAnimating) {
        BMDrawTrackingText(@"PULLING", NSMakeRect(x, r.origin.y + 38, w, 16), [BMTheme displayFont:13 weight:NSFontWeightBold], [BMTheme amber], 1.0, NSTextAlignmentLeft);
        BMDrawWrappedText(@"Force ramp in progress. The wire will fail at the weakest point in the bond–loop system.", NSMakeRect(x, r.origin.y + 62, w, 70), [BMTheme textFont:10 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 3);
    } else if (bond && bond.pulled) {
        NSColor *pc = bond.strengthGF >= 5.0 ? [BMTheme green] : (bond.strengthGF >= 3.0 ? [BMTheme amber] : [BMTheme red]);
        BMDrawText([NSString stringWithFormat:@"%.1f gf", bond.strengthGF], NSMakeRect(x, r.origin.y + 36, w, 26), [BMTheme monoFont:19 weight:NSFontWeightBold], pc, NSTextAlignmentLeft);
        BMDrawText([[bond breakModeText] uppercaseString], NSMakeRect(x, r.origin.y + 66, w, 14), [BMTheme monoFont:10 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
        NSString *verdict = bond.strengthGF >= 5.0 ? @"PASS ≥ 5.0 gf" : (bond.strengthGF >= 3.0 ? @"MARGINAL" : @"FAIL < 3.0 gf");
        BMDrawText(verdict, NSMakeRect(x, r.origin.y + 86, w, 14), [BMTheme monoFont:9 weight:NSFontWeightBold], pc, NSTextAlignmentLeft);
        BMDrawWrappedText(bond.breakMode == BMBreakModeLift || bond.breakMode == BMBreakModeCrater ? @"Pad damage detected — net flagged for rework." : @"Bond marked destroyed on the map and table.", NSMakeRect(x, r.origin.y + 110, w, 54), [BMTheme textFont:9.5 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 2.5);
    } else {
        BMDrawText(@"INTACT", NSMakeRect(x, r.origin.y + 38, w, 20), [BMTheme displayFont:13 weight:NSFontWeightBold], [BMTheme textDim], NSTextAlignmentLeft);
        BMDrawWrappedText(@"Select an intact bond, then run the pull test. The wire is pulled to failure and the bond cannot be reused.", NSMakeRect(x, r.origin.y + 64, w, 80), [BMTheme textFont:10 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 3);
    }
}

- (void)drawGalleryCard:(NSRect)r {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"DEFECT GALLERY", BMIRect(r, 14, 10, 130, 12), [BMTheme textDim]);
    BMDrawText(@"CLICK A TILE", BMIRect(r, r.size.width - 112, 10, 98, 12), [BMTheme labelFont:7.5], [[BMTheme textDim] colorWithAlphaComponent:0.7], NSTextAlignmentRight);
    NSArray<NSString *> *names = @[@"Non-stick", @"Weak bond", @"Cratering", @"Pad lift", @"Loop sag", @"Heel crack", @"Not severed", @"Short tail"];
    for (NSInteger i = 0; i < 8; i++) {
        NSRect t = [self galleryTileRect:i inRect:r];
        BMFillRoundedRect(t, 6, [[NSColor whiteColor] colorWithAlphaComponent:0.035], [[NSColor whiteColor] colorWithAlphaComponent:0.07], 0.8);
        NSRect thumb = NSMakeRect(t.origin.x + 5, t.origin.y + 5, t.size.width - 10, 27);
        BMFillRoundedRect(thumb, 3, [BMTheme colorWithHex:@"0C1015"], nil, 0);
        CGFloat mx = NSMidX(thumb), my = NSMidY(thumb);
        NSColor *padC = [BMTheme colorWithHex:@"8C96A2"];
        NSColor *wireC = [BMTheme colorWithHex:@"E2E8EF"];
        NSColor *badC = [BMTheme red];
        [padC setFill];
        if (i == 3) {
            NSBezierPath *peel = [NSBezierPath bezierPath];
            [peel moveToPoint:NSMakePoint(mx - 14, my + 2)]; [peel lineToPoint:NSMakePoint(mx + 8, my + 2)]; [peel lineToPoint:NSMakePoint(mx + 15, my - 5)]; [peel lineToPoint:NSMakePoint(mx - 6, my - 5)]; [peel closePath];
            [padC setFill]; [peel fill];
            [badC setStroke]; NSBezierPath *g = [NSBezierPath bezierPath]; [g moveToPoint:NSMakePoint(mx + 8, my + 2)]; [g lineToPoint:NSMakePoint(mx + 15, my - 5)]; g.lineWidth = 1.3; [g stroke];
        } else {
            BMFillRect(NSMakeRect(mx - 16, my - 3, 30, 9));
        }
        [wireC setStroke];
        NSBezierPath *w = [NSBezierPath bezierPath];
        if (i == 0) {
            [w moveToPoint:NSMakePoint(mx - 18, my - 10)]; [w lineToPoint:NSMakePoint(mx - 3, my - 10)]; [w moveToPoint:NSMakePoint(mx + 4, my - 8)]; [w lineToPoint:NSMakePoint(mx + 17, my - 8)];
        } else if (i == 1) {
            [w moveToPoint:NSMakePoint(mx - 18, my - 10)]; [w lineToPoint:NSMakePoint(mx - 10, my - 4)]; [w lineToPoint:NSMakePoint(mx - 2, my - 6)];
        } else if (i == 2) {
            [w moveToPoint:NSMakePoint(mx - 18, my - 10)]; [w lineToPoint:NSMakePoint(mx - 6, my - 2)];
            [badC setStroke]; NSBezierPath *cr = [NSBezierPath bezierPath]; [cr moveToPoint:NSMakePoint(mx - 2, my - 4)]; [cr lineToPoint:NSMakePoint(mx + 2, my + 4)]; [cr lineToPoint:NSMakePoint(mx + 8, my - 2)]; [cr moveToPoint:NSMakePoint(mx + 1, my + 4)]; [cr lineToPoint:NSMakePoint(mx - 1, my + 8)]; cr.lineWidth = 1.0; [cr stroke];
        } else if (i == 3) {
            [w moveToPoint:NSMakePoint(mx - 18, my - 10)]; [w lineToPoint:NSMakePoint(mx - 12, my - 4)];
        } else if (i == 4) {
            [w moveToPoint:NSMakePoint(mx - 18, my - 9)]; [w curveToPoint:NSMakePoint(mx + 18, my - 9) controlPoint1:NSMakePoint(mx - 6, my + 10) controlPoint2:NSMakePoint(mx + 6, my + 10)];
        } else if (i == 5) {
            [w moveToPoint:NSMakePoint(mx - 18, my - 10)]; [w lineToPoint:NSMakePoint(mx - 7, my - 5)];
            [badC setStroke]; NSBezierPath *cr = [NSBezierPath bezierPath]; [cr moveToPoint:NSMakePoint(mx - 6, my - 7)]; [cr lineToPoint:NSMakePoint(mx - 2, my - 1)]; [cr lineToPoint:NSMakePoint(mx + 1, my - 6)]; cr.lineWidth = 1.1; [cr stroke];
        } else if (i == 6) {
            [w moveToPoint:NSMakePoint(mx - 18, my - 10)]; [w lineToPoint:NSMakePoint(mx - 4, my - 4)]; [w moveToPoint:NSMakePoint(mx + 8, my - 4)]; [w lineToPoint:NSMakePoint(mx + 18, my - 7)];
        } else {
            [w moveToPoint:NSMakePoint(mx - 18, my - 10)]; [w lineToPoint:NSMakePoint(mx - 5, my - 4)]; [w moveToPoint:NSMakePoint(mx - 1, my - 4)]; [w lineToPoint:NSMakePoint(mx - 1, my - 1)];
        }
        w.lineWidth = 1.3; [w stroke];
        BMDrawText(names[(NSUInteger)i], NSMakeRect(t.origin.x, NSMaxY(t) - 17, t.size.width, 12), [BMTheme textFont:7.5 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentCenter);
    }
}

- (void)drawResistanceCard:(NSRect)r session:(BMSession *)session {
    BMDrawGlassCard(r, 10);
    BMDrawSectionLabel(@"4-WIRE RESISTANCE", BMIRect(r, 14, 10, 130, 12), [BMTheme textDim]);
    BMDrawText(@"300 K", BMIRect(r, r.size.width - 60, 10, 46, 12), [BMTheme monoFont:8 weight:NSFontWeightSemibold], [BMTheme cyan], NSTextAlignmentRight);
    BMDrawText([NSString stringWithFormat:@"%.1f mΩ", session.totalResistanceMOhm], BMIRect(r, 12, 29, 140, 26), [BMTheme monoFont:20 weight:NSFontWeightBold], [BMTheme cyan], NSTextAlignmentLeft);
    BMDrawText([NSString stringWithFormat:@"%ld NETS · %ld BONDS · KELVIN", (long)session.closedNetCount, (long)session.bonds.count], BMIRect(r, 12, 57, r.size.width - 24, 12), [BMTheme monoFont:8 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
    CGFloat prog = self.engine.resistanceMeasureProgress;
    if (prog > 0.0) {
        NSRect track = BMIRect(r, 12, 77, r.size.width - 24, 4);
        BMFillRoundedRect(track, 2, [[NSColor whiteColor] colorWithAlphaComponent:0.08], nil, 0);
        BMFillRoundedRect(NSMakeRect(track.origin.x, track.origin.y, track.size.width * MIN(1.0, prog), 4), 2, [BMTheme cyan], nil, 0);
        BMDrawText([NSString stringWithFormat:@"MEASURING · %.0f%%", prog * 100.0], BMIRect(r, 12, 85, r.size.width - 24, 11), [BMTheme monoFont:7.5 weight:NSFontWeightSemibold], [BMTheme cyan], NSTextAlignmentLeft);
    } else {
        BMDrawText(@"CONTINUITY OK · 4-WIRE KELVIN", BMIRect(r, 12, 76, r.size.width - 24, 12), [BMTheme monoFont:7.5 weight:NSFontWeightSemibold], [[BMTheme green] colorWithAlphaComponent:0.9], NSTextAlignmentLeft);
    }
    // per-net bars
    NSInteger n = (NSInteger)session.sample.nets.count;
    CGFloat x0 = r.origin.x + 12, availW = r.size.width - 24, gap = 4.0;
    CGFloat bw = (availW - gap * (n - 1)) / (CGFloat)MAX(1, n);
    for (NSInteger i = 0; i < n; i++) {
        BMNet *net = session.sample.nets[(NSUInteger)i];
        NSRect bar = NSMakeRect(x0 + i * (bw + gap), r.origin.y + 100, bw, 28);
        BMFillRoundedRect(bar, 2, [[NSColor whiteColor] colorWithAlphaComponent:0.055], nil, 0);
        if (net.closed) {
            CGFloat h = [BMMachineLimits clamp:net.resistanceMOhm / 110.0 * 28.0 min:4.0 max:28.0];
            BMFillRoundedRect(NSMakeRect(bar.origin.x, NSMaxY(bar) - h, bw, h), 2, net.damaged ? [BMTheme red] : [BMTheme cyan], nil, 0);
        }
    }
}

- (void)drawTableCard:(NSRect)r session:(BMSession *)session {
    BMDrawGlassCard(r, 10);
    NSArray<NSNumber *> *filtered = [self filteredIndices];
    NSInteger maxScroll = MAX(0, (NSInteger)filtered.count - 19);
    if (self.tableScroll > maxScroll) self.tableScroll = maxScroll;
    if (self.tableScroll < 0) self.tableScroll = 0;
    BMDrawSectionLabel(@"BOND TABLE", BMIRect(r, 14, 10, 100, 12), [BMTheme textDim]);
    BMDrawText([NSString stringWithFormat:@"%ld BONDS", (long)session.bonds.count], BMIRect(r, r.size.width - 96, 10, 82, 12), [BMTheme monoFont:8 weight:NSFontWeightSemibold], [BMTheme textDim], NSTextAlignmentRight);

    NSArray<NSValue *> *chips = [self filterChipRectsInTableRect:r];
    NSArray<NSString *> *chipNames = @[@"All", @"A", @"B", @"Issues"];
    for (NSInteger i = 0; i < 4; i++) {
        NSRect cr = chips[(NSUInteger)i].rectValue;
        BOOL sel = (i == self.filterIndex);
        BMFillRoundedRect(cr, 10, sel ? [[BMTheme amber] colorWithAlphaComponent:0.20] : [[NSColor whiteColor] colorWithAlphaComponent:0.04],
                          sel ? [[BMTheme amber] colorWithAlphaComponent:0.8] : [[NSColor whiteColor] colorWithAlphaComponent:0.10], 1.0);
        BMDrawText(chipNames[(NSUInteger)i], cr, [BMTheme textFont:9 weight:NSFontWeightMedium], sel ? [BMTheme amber] : [BMTheme textDim], NSTextAlignmentCenter);
    }

    // header
    CGFloat hy = r.origin.y + 58;
    NSColor *hc = [[BMTheme textDim] colorWithAlphaComponent:0.8];
    NSFont *hf = [BMTheme labelFont:7];
    BMDrawTrackingText(@"#", NSMakeRect(r.origin.x + 8, hy, 16, 11), hf, hc, 0.6, NSTextAlignmentLeft);
    BMDrawTrackingText(@"NET", NSMakeRect(r.origin.x + 26, hy, 44, 11), hf, hc, 0.6, NSTextAlignmentLeft);
    BMDrawTrackingText(@"ORD", NSMakeRect(r.origin.x + 74, hy, 22, 11), hf, hc, 0.4, NSTextAlignmentLeft);
    BMDrawTrackingText(@"GRADE", NSMakeRect(r.origin.x + 98, hy, 34, 11), hf, hc, 0.4, NSTextAlignmentLeft);
    BMDrawTrackingText(@"Q%", NSMakeRect(r.origin.x + 134, hy, 28, 11), hf, hc, 0.4, NSTextAlignmentLeft);
    BMDrawTrackingText(@"STR", NSMakeRect(r.origin.x + 166, hy, 36, 11), hf, hc, 0.4, NSTextAlignmentLeft);
    BMDrawTrackingText(@"R mΩ", NSMakeRect(r.origin.x + 204, hy, 36, 11), hf, hc, 0.4, NSTextAlignmentLeft);
    [[[BMTheme hairline] colorWithAlphaComponent:0.6] setFill];
    BMFillRect(NSMakeRect(r.origin.x + 10, hy + 14, r.size.width - 20, 1));

    CGFloat rowY0 = r.origin.y + 74;
    NSInteger visible = 19;
    if (filtered.count == 0) {
        BMDrawText(@"No bonds match this filter.", BMIRect(r, 12, 120, r.size.width - 24, 16), [BMTheme textFont:10 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentCenter);
        return;
    }
    for (NSInteger row = 0; row < visible; row++) {
        NSInteger fi = self.tableScroll + row;
        if (fi >= (NSInteger)filtered.count) break;
        NSInteger bondIdx = filtered[(NSUInteger)fi].integerValue;
        BMBond *b = session.bonds[(NSUInteger)bondIdx];
        BMNet *net = session.sample.nets[b.netIndex];
        CGFloat y = rowY0 + row * 26.0;
        BOOL sel = (bondIdx == self.selectedBondIndex);
        if (sel) {
            BMFillRoundedRect(NSMakeRect(r.origin.x + 6, y, r.size.width - 12, 24), 5, [[BMTheme amber] colorWithAlphaComponent:0.14], [[BMTheme amber] colorWithAlphaComponent:0.35], 0.8);
        } else if (row == self.hoverRow) {
            BMFillRoundedRect(NSMakeRect(r.origin.x + 6, y, r.size.width - 12, 24), 5, [[NSColor whiteColor] colorWithAlphaComponent:0.04], nil, 0);
        }
        if (row > 0 && !sel) {
            [[[BMTheme hairline] colorWithAlphaComponent:0.3] setFill];
            BMFillRect(NSMakeRect(r.origin.x + 10, y - 1, r.size.width - 20, 1));
        }
        CGFloat ty = y + 4;
        BMDrawText([NSString stringWithFormat:@"%ld", (long)(bondIdx + 1)], NSMakeRect(r.origin.x + 8, ty, 16, 14), [BMTheme monoFont:8 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft);
        BMDrawText(net.label, NSMakeRect(r.origin.x + 26, ty, 46, 14), [BMTheme monoFont:8.5 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
        NSString *ord = b.ordinal == 0 ? @"1st" : (b.ordinal == (NSInteger)net.bonds.count - 1 ? @"2nd" : @"st");
        BMDrawText(ord, NSMakeRect(r.origin.x + 74, ty, 22, 14), [BMTheme monoFont:8 weight:NSFontWeightMedium], b.stitch ? [BMTheme cyan] : [BMTheme textDim], NSTextAlignmentLeft);
        NSColor *gc = [BMTheme colorForGrade:b.grade];
        BMFillRoundedRect(NSMakeRect(r.origin.x + 98, ty + 1, 20, 14), 4, [gc colorWithAlphaComponent:0.16], [gc colorWithAlphaComponent:0.55], 0.9);
        BMDrawText([b gradeText], NSMakeRect(r.origin.x + 98, ty + 0.5, 20, 14), [BMTheme monoFont:8.5 weight:NSFontWeightBold], gc, NSTextAlignmentCenter);
        BMDrawText([NSString stringWithFormat:@"%.0f", b.quality], NSMakeRect(r.origin.x + 134, ty, 28, 14), [BMTheme monoFont:8.5 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentLeft);
        BMDrawText([NSString stringWithFormat:@"%.1f", b.strengthGF], NSMakeRect(r.origin.x + 166, ty, 34, 14), [BMTheme monoFont:8.5 weight:NSFontWeightMedium], b.pulled ? [BMTheme amber] : [BMTheme text], NSTextAlignmentLeft);
        BMDrawText([NSString stringWithFormat:@"%.1f", b.resistanceMOhm], NSMakeRect(r.origin.x + 204, ty, 34, 14), [BMTheme monoFont:8.5 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
    }
    if (filtered.count > visible) {
        NSRect track = NSMakeRect(r.origin.x + r.size.width - 7, rowY0, 2, visible * 26.0 - 2);
        BMFillRoundedRect(track, 1, [[NSColor whiteColor] colorWithAlphaComponent:0.06], nil, 0);
        CGFloat th = track.size.height * (CGFloat)visible / (CGFloat)filtered.count;
        CGFloat ty = track.origin.y + (track.size.height - th) * (CGFloat)self.tableScroll / (CGFloat)maxScroll;
        BMFillRoundedRect(NSMakeRect(track.origin.x, ty, 2, th), 1, [[NSColor whiteColor] colorWithAlphaComponent:0.28], nil, 0);
    }
}

- (void)drawWorkspace {
    BMSession *session = self.engine.session;
    if (!session) return;
    [self drawHeader];
    [self drawYieldCard:NSMakeRect(12, 64, 224, 178) session:session];
    [self drawMapCard:NSMakeRect(12, 250, 224, 304) session:session];
    [self drawContinuityCard:NSMakeRect(12, 562, 224, 242) session:session];
    BMBond *bond = [self selectedBond];
    [self drawDetailCard:NSMakeRect(246, 64, 304, 384) session:session bond:bond];
    [self drawPullCard:NSMakeRect(246, 456, 304, 192) session:session bond:bond];
    [self drawGalleryCard:NSMakeRect(246, 656, 304, 148)];
    [self drawResistanceCard:NSMakeRect(560, 64, 248, 142) session:session];
    [self drawTableCard:NSMakeRect(560, 214, 248, 590) session:session];
}

@end
