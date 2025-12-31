#import "BMSidebarView.h"
#import "BMTheme.h"
#import "BMUIKit.h"
#import "BMControls.h"
#import "BMAccessibility.h"
#import <math.h>

static const CGFloat BMSampleRowY = 212.0;
static const CGFloat BMSampleRowH = 28.0;
static const CGFloat BMSampleRowGap = 3.0;
static const CGFloat BMSpoolY = 436.0;
static const CGFloat BMToolY = 538.0;
static const CGFloat BMStatsY = 624.0;
static const CGFloat BMLoadButtonY = 704.0;
static const CGFloat BMSessionButtonY = 748.0;

static NSString *BMShortName(BMSample *s) {
    if ([s.identifier isEqualToString:@"SQ-01"]) return @"Transmon qubit";
    if ([s.identifier isEqualToString:@"MK-02"]) return @"MKID array";
    if ([s.identifier isEqualToString:@"SN-03"]) return @"Nanowire SNSPD";
    if ([s.identifier isEqualToString:@"GA-04"]) return @"GaAs MMIC";
    if ([s.identifier isEqualToString:@"PH-05"]) return @"Si photonic";
    if ([s.identifier isEqualToString:@"TC-06"]) return @"Calibration coupon";
    if ([s.identifier isEqualToString:@"FF-01"]) return @"Freeform practice";
    return s.name;
}

@interface BMSidebarView ()
@property (nonatomic, strong) BMPushButton *loadButton;
@property (nonatomic, strong) BMPushButton *sessionButton;
@property (nonatomic, strong) BMPushButton *demoButton;
@property (nonatomic, strong) NSArray<BMSample *> *samples;
@end

@implementation BMSidebarView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _samples = [BMSampleLibrary allSamples];
        _highlightedSampleIndex = 0;
        _loadButton = [[BMPushButton alloc] initWithTitle:@"Load Sample" style:BMPushButtonStylePrimary];
        [_loadButton setAccessibilityIdentifier:@"sidebar.load"];
        [self addSubview:_loadButton];
        __weak BMSidebarView *weakSelf = self;
        _loadButton.onPress = ^{
            BMSidebarView *s = weakSelf;
            if (!s) return;
            if (s.engine.sampleLoaded) {
                if (s.onUnloadSample) s.onUnloadSample();
            } else {
                BMSample *sample = s.samples[MIN(MAX(s.highlightedSampleIndex, 0), (NSInteger)s.samples.count - 1)];
                if (s.onRequestSample) s.onRequestSample(sample);
            }
        };
        _sessionButton = [[BMPushButton alloc] initWithTitle:@"New Session" style:BMPushButtonStyleGhost];
        [_sessionButton setAccessibilityIdentifier:@"sidebar.newSession"];
        _sessionButton.onPress = ^{
            if (weakSelf.onNewSession) weakSelf.onNewSession();
        };
        [self addSubview:_sessionButton];
        _demoButton = [[BMPushButton alloc] initWithTitle:@"Demo Lot" style:BMPushButtonStyleGhost];
        [_demoButton setAccessibilityIdentifier:@"sidebar.demo"];
        _demoButton.onPress = ^{
            if (weakSelf.onLoadDemo) weakSelf.onLoadDemo();
        };
        [self addSubview:_demoButton];
        [self refresh];
    }
    return self;
}

- (BOOL)isFlipped { return YES; }

- (void)setEngine:(BMSimulationEngine *)engine {
    _engine = engine;
    [self refresh];
}

- (void)refresh {
    BMSimulationEngine *e = self.engine;
    BMSample *loaded = (e && e.sampleLoaded) ? e.session.sample : nil;
    if (loaded) {
        NSInteger idx = [self.samples indexOfObjectPassingTest:^BOOL(BMSample *obj, NSUInteger i, BOOL *stop) {
            return [obj.identifier isEqualToString:loaded.identifier];
        }];
        if (idx != NSNotFound) self.highlightedSampleIndex = idx;
    }
    BOOL canLoad = e && e.powerOn && !e.estop && !e.bonding;
    self.loadButton.enabled = loaded ? (e && !e.bonding) : canLoad;
    self.loadButton.style = loaded ? BMPushButtonStyleDark : BMPushButtonStylePrimary;
    self.loadButton.title = loaded ? @"Unload Sample" : @"Load Sample";
    self.sessionButton.enabled = !(e && e.bonding);
    self.demoButton.enabled = !(e && e.bonding);
    [self setNeedsDisplay:YES];
}

- (void)layout {
    [super layout];
    CGFloat w = NSWidth(self.bounds);
    self.loadButton.frame = NSMakeRect(12, BMLoadButtonY, w - 24, 38);
    self.sessionButton.frame = NSMakeRect(12, BMSessionButtonY, (w - 32) / 2.0, 30);
    self.demoButton.frame = NSMakeRect(12 + (w - 32) / 2.0 + 8, BMSessionButtonY, (w - 32) / 2.0, 30);
}

- (void)mouseDown:(NSEvent *)event {
    NSPoint p = [self convertPoint:event.locationInWindow fromView:nil];
    for (NSInteger i = 0; i < (NSInteger)self.samples.count; i++) {
        NSRect r = NSMakeRect(12, BMSampleRowY + i * (BMSampleRowH + BMSampleRowGap), NSWidth(self.bounds) - 24, BMSampleRowH);
        if (NSPointInRect(p, r)) {
            self.highlightedSampleIndex = i;
            [self setNeedsDisplay:YES];
            if (self.onRequestSample) self.onRequestSample(self.samples[i]);
            return;
        }
    }
}

#pragma mark - Accessibility

- (BOOL)isAccessibilityElement { return NO; }

- (NSArray *)accessibilityChildren {
    NSMutableArray *children = [NSMutableArray array];
    BMSimulationEngine *e = self.engine;
    BMSession *session = (e && e.session) ? e.session : nil;
    BMSample *sample = session ? session.sample : nil;
    BOOL loaded = e && e.sampleLoaded && sample != nil;
    CGFloat W = NSWidth(self.bounds);

    BMAccessibilityElement *lot = BMMakeAXStaticText(loaded ? [NSString stringWithFormat:@"LOT %@", sample.lot] : @"NO DIE LOADED", @"sidebar.lot", BMScreenRectFromViewRect(self, NSMakeRect(W - 150, 12, 136, 14)));
    [children addObject:lot];

    if (sample) {
        NSInteger closed = loaded ? sample.closedNetCount : 0;
        NSInteger total = (NSInteger)sample.nets.count;
        NSString *countText = [NSString stringWithFormat:@"%ld/%ld %@", (long)closed, (long)total, sample.freeform ? @"contacts" : @"nets"];
        [children addObject:BMMakeAXStaticText(countText, @"sidebar.nets", BMScreenRectFromViewRect(self, NSMakeRect(92, 55, 48, 42)))];
        [children addObject:BMMakeAXStaticText(sample.identifier, @"sidebar.sampleId", BMScreenRectFromViewRect(self, NSMakeRect(148, 44, 82, 20)))];
        [children addObject:BMMakeAXStaticText([sample kindText], @"sidebar.kind", BMScreenRectFromViewRect(self, NSMakeRect(148, 68, 82, 15)))];
        [children addObject:BMMakeAXStaticText(sample.name, @"sidebar.sampleName", BMScreenRectFromViewRect(self, NSMakeRect(24, 106, W - 48, 34)))];
        [children addObject:BMMakeAXStaticText([NSString stringWithFormat:@"LOT %@", sample.lot], @"sidebar.sampleLot", BMScreenRectFromViewRect(self, NSMakeRect(24, 156, 130, 12)))];
    } else {
        [children addObject:BMMakeAXStaticText(@"NO SAMPLE", @"sidebar.sampleName", BMScreenRectFromViewRect(self, NSMakeRect(96, 58, 120, 16)))];
    }

    for (NSInteger i = 0; i < (NSInteger)self.samples.count; i++) {
        BMSample *s = self.samples[(NSUInteger)i];
        NSRect row = NSMakeRect(12, BMSampleRowY + i * (BMSampleRowH + BMSampleRowGap), W - 24, BMSampleRowH);
        BOOL selected = (i == self.highlightedSampleIndex);
        BOOL isLoaded = loaded && [sample.identifier isEqualToString:s.identifier];
        NSString *label = [NSString stringWithFormat:@"%@ · %@", s.identifier, BMShortName(s)];
        BMAccessibilityElement *el = BMMakeAXButton(label, [NSString stringWithFormat:@"sidebar.sample.%@", s.identifier], BMScreenRectFromViewRect(self, row), ^BOOL{
            self.highlightedSampleIndex = i;
            [self setNeedsDisplay:YES];
            if (self.onRequestSample) self.onRequestSample(self.samples[(NSUInteger)i]);
            return YES;
        });
        el.bmValue = isLoaded ? @"Loaded" : (selected ? @"Selected" : @"Not selected");
        [children addObject:el];
    }

    BMRecipe *recipe = session ? session.recipe : [BMRecipeLibrary defaultRecipe];
    NSString *matName = [recipe.wireMaterial isEqualToString:@"Au"] ? @"Gold" : ([recipe.wireMaterial isEqualToString:@"Al"] ? @"Aluminium" : recipe.wireMaterial);
    NSString *spoolText = [NSString stringWithFormat:@"%@ %.1f µm", matName, recipe.wireDiameterUM];
    [children addObject:BMMakeAXStaticText(spoolText, @"sidebar.spool", BMScreenRectFromViewRect(self, NSMakeRect(84, BMSpoolY + 22, 146, 18)))];
    [children addObject:BMMakeAXStaticText([NSString stringWithFormat:@"%.0f%% remaining", e ? e.spoolRemainingPct : 82.0], @"sidebar.remaining", BMScreenRectFromViewRect(self, NSMakeRect(84, BMSpoolY + 71, 100, 12)))];
    [children addObject:BMMakeAXStaticText((e && e.powerOn && !e.estop) ? @"FEED READY" : @"FEED OFF", @"sidebar.feed", BMScreenRectFromViewRect(self, NSMakeRect(W - 92, BMSpoolY + 71, 68, 12)))];
    [children addObject:BMMakeAXStaticText([NSString stringWithFormat:@"Life %.0f%%", (e ? e.toolLifePct : 1.0) * 100.0], @"sidebar.toolLife", BMScreenRectFromViewRect(self, NSMakeRect(66, BMToolY + 24, 100, 16)))];
    [children addObject:BMMakeAXStaticText([NSString stringWithFormat:@"%ld / 50,000 bonds", (long)(e ? e.toolBondCount : 0)], @"sidebar.toolBonds", BMScreenRectFromViewRect(self, NSMakeRect(66, BMToolY + 58, 140, 12)))];

    NSInteger bondCount = session ? (NSInteger)session.bonds.count : 0;
    CGFloat yield = session ? session.yieldPercent : 0.0;
    NSInteger faultCount = 0;
    for (BMLogEntry *le in session.log) if (le.kind == BMLogKindFault) faultCount++;
    [children addObject:BMMakeAXStaticText([NSString stringWithFormat:@"%ld", (long)bondCount], @"sidebar.bonds", BMScreenRectFromViewRect(self, NSMakeRect(12, BMStatsY, 72, 62)))];
    [children addObject:BMMakeAXStaticText(bondCount > 0 ? [NSString stringWithFormat:@"%.1f%%", yield] : @"—", @"sidebar.yield", BMScreenRectFromViewRect(self, NSMakeRect(87, BMStatsY, 72, 62)))];
    [children addObject:BMMakeAXStaticText([NSString stringWithFormat:@"%ld", (long)faultCount], @"sidebar.faults", BMScreenRectFromViewRect(self, NSMakeRect(162, BMStatsY, 72, 62)))];

    [children addObjectsFromArray:BMAccessibilityRealChildren(self)];
    return BMAccessibilityCacheChildren(self, children);
}

- (id)accessibilityHitTest:(NSPoint)point {
    id hit = BMAccessibilityVirtualHitTest(self, point);
    if (hit) return hit;
    return [super accessibilityHitTest:point];
}

#pragma mark - Drawing helpers

- (void)drawMiniDie:(BMSample *)sample inRect:(NSRect)r {
    NSBezierPath *clip = [NSBezierPath bezierPathWithRoundedRect:r xRadius:5 yRadius:5];
    NSGradient *g = [[NSGradient alloc] initWithColors:@[[BMTheme siliconA], [BMTheme colorWithHex:@"3A3B63"], [BMTheme siliconB], [BMTheme colorWithHex:@"2B3B57"]]];
    [g drawInBezierPath:clip angle:35];
    [NSGraphicsContext saveGraphicsState];
    [clip addClip];
    NSColor *violet = [[BMTheme violet] colorWithAlphaComponent:0.8];
    NSColor *cyan = [[BMTheme cyan] colorWithAlphaComponent:0.8];
    NSColor *gold = [[BMTheme gold] colorWithAlphaComponent:0.9];
    CGFloat x = NSMinX(r), y = NSMinY(r), w = NSWidth(r), h = NSHeight(r);
    if ([sample.structure isEqualToString:@"resonator"]) {
        for (NSInteger i = 0; i < 3; i++) {
            NSBezierPath *p = [NSBezierPath bezierPath];
            CGFloat yy = y + h * (0.32 + i * 0.16);
            [p moveToPoint:NSMakePoint(x + w * 0.16, yy)];
            for (NSInteger j = 0; j < 6; j++) {
                [p lineToPoint:NSMakePoint(x + w * (0.16 + (j + 0.5) * 0.11), yy + (j % 2 == 0 ? 3.5 : -3.5))];
                [p lineToPoint:NSMakePoint(x + w * (0.16 + (j + 1) * 0.11), yy)];
            }
            [(i % 2 == 0 ? violet : cyan) setStroke];
            p.lineWidth = 1.1;
            [p stroke];
        }
        for (NSInteger i = 0; i < 2; i++) {
            [gold setFill];
            BMFillRect(NSMakeRect(x + w * (0.34 + i * 0.28), y + h * 0.48, 6, 2.4));
            BMFillRect(NSMakeRect(x + w * (0.34 + i * 0.28) + 1.8, y + h * 0.48 - 1.8, 2.4, 6));
        }
    } else if ([sample.structure isEqualToString:@"meander"]) {
        for (NSInteger i = 0; i < 4; i++) {
            NSBezierPath *p = [NSBezierPath bezierPath];
            CGFloat yy = y + h * (0.28 + i * 0.15);
            [p moveToPoint:NSMakePoint(x + w * 0.2, yy)];
            for (NSInteger j = 0; j < 8; j++) {
                [p lineToPoint:NSMakePoint(x + w * (0.2 + (j + 0.5) * 0.075), yy + (j % 2 == 0 ? 3.0 : -3.0))];
                [p lineToPoint:NSMakePoint(x + w * (0.2 + (j + 1) * 0.075), yy)];
            }
            [(i % 2 == 0 ? cyan : violet) setStroke];
            p.lineWidth = 1.0;
            [p stroke];
        }
    } else if ([sample.structure isEqualToString:@"nanowire"]) {
        for (NSInteger i = 0; i < 3; i++) {
            NSBezierPath *p = [NSBezierPath bezierPath];
            CGFloat yy = y + h * (0.34 + i * 0.16);
            [p moveToPoint:NSMakePoint(x + w * 0.24, yy)];
            for (NSInteger j = 0; j < 7; j++) {
                [p lineToPoint:NSMakePoint(x + w * (0.24 + (j + 0.5) * 0.075), yy + (j % 2 == 0 ? 4.2 : -4.2))];
                [p lineToPoint:NSMakePoint(x + w * (0.24 + (j + 1) * 0.075), yy)];
            }
            [cyan setStroke];
            p.lineWidth = 1.1;
            [p stroke];
        }
    } else if ([sample.structure isEqualToString:@"amplifier"]) {
        for (NSInteger i = 0; i < 2; i++) {
            NSRect blk = NSMakeRect(x + w * (0.22 + i * 0.34), y + h * 0.34, w * 0.24, h * 0.32);
            BMFillRoundedRect(blk, 2, [[BMTheme colorWithHex:@"2B2E36"] colorWithAlphaComponent:0.95], gold, 1.0);
            [gold setFill];
            for (NSInteger j = 0; j < 3; j++) BMFillRect(NSMakeRect(NSMinX(blk) + 2.5 + j * 4.0, NSMinY(blk) + 3, 2, NSHeight(blk) - 6));
        }
        [gold setStroke];
        NSBezierPath *tl = [NSBezierPath bezierPath];
        [tl moveToPoint:NSMakePoint(x + 3, y + h * 0.5)]; [tl lineToPoint:NSMakePoint(x + w * 0.22, y + h * 0.5)];
        [tl moveToPoint:NSMakePoint(x + w * 0.78, y + h * 0.5)]; [tl lineToPoint:NSMakePoint(x + w - 3, y + h * 0.5)];
        tl.lineWidth = 1.4;
        [tl stroke];
    } else if ([sample.structure isEqualToString:@"waveguide"]) {
        for (NSInteger i = 0; i < 2; i++) {
            NSBezierPath *wg = [NSBezierPath bezierPath];
            CGFloat yy = y + h * (i == 0 ? 0.36 : 0.62);
            [wg moveToPoint:NSMakePoint(x + w * 0.16, yy)];
            [wg curveToPoint:NSMakePoint(x + w * 0.84, yy) controlPoint1:NSMakePoint(x + w * 0.4, yy + (i == 0 ? 12 : -12)) controlPoint2:NSMakePoint(x + w * 0.62, yy + (i == 0 ? -10 : 10))];
            [cyan setStroke];
            wg.lineWidth = 1.8;
            [wg stroke];
        }
        [gold setFill];
        for (NSInteger i = 0; i < 2; i++) {
            for (NSInteger j = 0; j < 4; j++) BMFillRect(NSMakeRect(x + w * 0.16 + j * 2.2, y + h * (i == 0 ? 0.36 : 0.62) - 3, 1, 6));
        }
    } else if (sample.freeform) {
        // Blank practice die: dashed placement zone with one dot per contact
        NSRect zone = NSInsetRect(r, w * 0.16, h * 0.16);
        NSBezierPath *zp = [NSBezierPath bezierPathWithRoundedRect:zone xRadius:2 yRadius:2];
        CGFloat dash[2] = {2.6, 2.0};
        [zp setLineDash:dash count:2 phase:0];
        [[[NSColor whiteColor] colorWithAlphaComponent:0.55] setStroke];
        zp.lineWidth = 0.9;
        [zp stroke];
        NSArray<BMNet *> *nets = sample.nets;
        if (nets.count == 0) {
            NSBezierPath *fc = [NSBezierPath bezierPath];
            [fc moveToPoint:NSMakePoint(NSMidX(r) - 4.5, NSMidY(r))];
            [fc lineToPoint:NSMakePoint(NSMidX(r) + 4.5, NSMidY(r))];
            [fc moveToPoint:NSMakePoint(NSMidX(r), NSMidY(r) - 4.5)];
            [fc lineToPoint:NSMakePoint(NSMidX(r), NSMidY(r) + 4.5)];
            [[[BMTheme colorWithHex:sample.accentHex] colorWithAlphaComponent:0.9] setStroke];
            fc.lineWidth = 1.0;
            [fc stroke];
        } else {
            CGFloat halfW = MAX(0.1, sample.dieWidthMM / 2.0 - [BMMachineLimits freeformDieInsetMM]);
            CGFloat halfH = MAX(0.1, sample.dieHeightMM / 2.0 - [BMMachineLimits freeformDieInsetMM]);
            for (BMNet *net in nets) {
                CGPoint pt = net.chipPad.stagePoint;
                CGFloat nx = NSMidX(zone) + (pt.x / halfW) * NSWidth(zone) * 0.46;
                CGFloat ny = NSMidY(zone) + (pt.y / halfH) * NSHeight(zone) * 0.46;
                NSRect dot = NSMakeRect(nx - 2.1, ny - 2.1, 4.2, 4.2);
                NSColor *c = net.closed ? [BMTheme green] : [BMTheme colorWithHex:sample.accentHex];
                BMFillRoundedRect(dot, 1.2, c, [[NSColor whiteColor] colorWithAlphaComponent:0.55], 0.5);
            }
        }
    } else {
        for (NSInteger row = 0; row < 3; row++) {
            for (NSInteger col = 0; col < 4; col++) {
                NSRect pr = NSMakeRect(x + w * (0.2 + col * 0.17), y + h * (0.28 + row * 0.17), w * 0.11, h * 0.09);
                BMFillRoundedRect(pr, 1.5, [[BMTheme aluminium] colorWithAlphaComponent:0.65], nil, 0);
            }
        }
    }
    // edge pads
    if (!sample.freeform) {
        [gold setFill];
        for (NSInteger i = 0; i < 3; i++) {
            BMFillRect(NSMakeRect(x + 2, y + h * (0.28 + i * 0.2), 3, 4));
            BMFillRect(NSMakeRect(x + w - 5, y + h * (0.28 + i * 0.2), 3, 4));
        }
    }
    [NSGraphicsContext restoreGraphicsState];
    [[[NSColor whiteColor] colorWithAlphaComponent:0.35] setStroke];
    clip.lineWidth = 1.0;
    [clip stroke];
}

- (void)drawSpoolInRect:(NSRect)r {
    NSPoint c = NSMakePoint(NSMidX(r), NSMidY(r));
    CGFloat R = MIN(NSWidth(r), NSHeight(r)) / 2.0;
    // back flange
    NSRect back = NSMakeRect(c.x - R, c.y - R, R * 2, R * 2);
    NSGradient *fg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"4B545F"], [BMTheme colorWithHex:@"22272E"], [BMTheme colorWithHex:@"12151A"]]];
    [fg drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:back] relativeCenterPosition:NSMakePoint(-0.3, 0.35)];
    // wire winding
    CGFloat WR = R * 0.72;
    NSRect wind = NSMakeRect(c.x - WR, c.y - WR, WR * 2, WR * 2);
    NSGradient *wg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"F2F5F8"], [BMTheme colorWithHex:@"AEB7C2"], [BMTheme colorWithHex:@"5B6470"]]];
    [wg drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:wind] relativeCenterPosition:NSMakePoint(-0.3, 0.35)];
    for (NSInteger i = 1; i <= 4; i++) {
        CGFloat rr = WR * (0.45 + i * 0.11);
        NSBezierPath *ring = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(c.x - rr, c.y - rr, rr * 2, rr * 2)];
        [[[NSColor blackColor] colorWithAlphaComponent:0.20] setStroke];
        ring.lineWidth = 0.8;
        [ring stroke];
    }
    // front flange ring
    NSBezierPath *fl = [NSBezierPath bezierPathWithOvalInRect:NSInsetRect(back, 2, 2)];
    [[BMTheme colorWithHex:@"343B44"] setStroke];
    fl.lineWidth = 3.2;
    [fl stroke];
    // hub
    NSRect hub = NSMakeRect(c.x - R * 0.28, c.y - R * 0.28, R * 0.56, R * 0.56);
    NSGradient *hg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"6E7782"], [BMTheme colorWithHex:@"1A1E24"]]];
    [hg drawInBezierPath:[NSBezierPath bezierPathWithOvalInRect:hub] relativeCenterPosition:NSMakePoint(-0.3, 0.35)];
    [[BMTheme colorWithHex:@"07090C"] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(hub, R * 0.16, R * 0.16)] fill];
}

- (void)drawToolIconInRect:(NSRect)r {
    CGFloat x = NSMidX(r), top = NSMinY(r), h = NSHeight(r);
    // shaft
    NSBezierPath *shaft = [NSBezierPath bezierPath];
    [shaft moveToPoint:NSMakePoint(x - 4.5, top)];
    [shaft lineToPoint:NSMakePoint(x + 4.5, top)];
    [shaft lineToPoint:NSMakePoint(x + 3.0, top + h * 0.52)];
    [shaft lineToPoint:NSMakePoint(x - 3.0, top + h * 0.52)];
    [shaft closePath];
    NSGradient *sg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"59626E"], [BMTheme colorWithHex:@"232830"], [BMTheme colorWithHex:@"101318"]]];
    [sg drawInBezierPath:shaft angle:0];
    // ceramic collar
    BMFillRoundedRect(NSMakeRect(x - 7, top + h * 0.48, 14, 6), 1.5, [BMTheme ceramic], [[NSColor blackColor] colorWithAlphaComponent:0.4], 0.8);
    // wedge tip
    NSBezierPath *tip = [NSBezierPath bezierPath];
    [tip moveToPoint:NSMakePoint(x - 3.4, top + h * 0.66)];
    [tip lineToPoint:NSMakePoint(x + 3.4, top + h * 0.66)];
    [tip lineToPoint:NSMakePoint(x + 1.6, top + h * 0.92)];
    [tip lineToPoint:NSMakePoint(x - 1.6, top + h * 0.92)];
    [tip closePath];
    NSGradient *tg = [[NSGradient alloc] initWithColors:@[[BMTheme colorWithHex:@"E4E9EF"], [BMTheme colorWithHex:@"69727E"]]];
    [tg drawInBezierPath:tip angle:0];
    // wire
    NSBezierPath *w = [NSBezierPath bezierPath];
    [w moveToPoint:NSMakePoint(x + 1, top)];
    [w lineToPoint:NSMakePoint(x + 1, top + h * 0.92)];
    [[BMTheme colorWithHex:@"EEF2F6"] setStroke];
    w.lineWidth = 1.0;
    [w stroke];
}

- (void)drawPillText:(NSString *)text atX:(CGFloat)x y:(CGFloat)y color:(NSColor *)color font:(NSFont *)font {
    NSDictionary *attrs = @{NSFontAttributeName: font, NSForegroundColorAttributeName: color, NSKernAttributeName: @(0.7)};
    NSSize s = [text sizeWithAttributes:attrs];
    NSRect r = NSMakeRect(x, y, s.width + 12, 16);
    BMFillRoundedRect(r, 8, [color colorWithAlphaComponent:0.13], [color colorWithAlphaComponent:0.5], 1.0);
    [text drawAtPoint:NSMakePoint(x + 6, y + (16 - s.height) / 2.0) withAttributes:attrs];
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect b = self.bounds;
    BMFillGradient(b, @[[BMTheme colorWithHex:@"14181D"], [BMTheme colorWithHex:@"0F1216"]], -90);
    [[BMTheme hairline] setFill];
    BMFillRect(NSMakeRect(NSWidth(b) - 1, 0, 1, NSHeight(b)));

    BMSimulationEngine *e = self.engine;
    BMSample *sample = (e && e.session) ? e.session.sample : nil;
    BOOL loaded = e && e.sampleLoaded && sample != nil;
    CGFloat W = NSWidth(b);

    // SAMPLE header
    BMDrawSectionLabel(@"SAMPLE", NSMakeRect(14, 12, 90, 14), [BMTheme textDim]);
    BMDrawText(loaded ? [NSString stringWithFormat:@"LOT %@", sample.lot] : @"NO DIE LOADED", NSMakeRect(W - 150, 12, 136, 14), [BMTheme monoFont:8.5 weight:NSFontWeightMedium], [[BMTheme textDim] colorWithAlphaComponent:0.8], NSTextAlignmentRight);

    // Sample card
    NSRect card = NSMakeRect(12, 32, W - 24, 148);
    BMDrawGlassCard(card, 10);
    if (sample) {
        [self drawMiniDie:sample inRect:NSMakeRect(24, 46, 60, 60)];
        // progress ring
        NSPoint rc = NSMakePoint(116, 76);
        CGFloat rr = 21.0;
        NSInteger closed = loaded ? sample.closedNetCount : 0;
        NSInteger total = (NSInteger)sample.nets.count;
        CGFloat frac = total > 0 ? (CGFloat)closed / (CGFloat)total : 0;
        NSBezierPath *track = BMArcPath(rc, rr, 90, -270, YES);
        [[[BMTheme hairline] colorWithAlphaComponent:0.9] setStroke];
        track.lineWidth = 5.5;
        track.lineCapStyle = NSLineCapStyleRound;
        [track stroke];
        if (frac > 0.001) {
            NSBezierPath *arc = BMArcPath(rc, rr, 90, 90 - 360.0 * frac, YES);
            [[BMTheme colorWithHex:sample.accentHex] setStroke];
            arc.lineWidth = 5.5;
            arc.lineCapStyle = NSLineCapStyleRound;
            [arc stroke];
        }
        BMDrawText([NSString stringWithFormat:@"%ld/%ld", (long)closed, (long)total], NSMakeRect(rc.x - 24, rc.y - 9, 48, 16), [BMTheme monoFont:12 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentCenter);
        if (sample.freeform) {
            BMDrawTrackingText(@"CONTACTS", NSMakeRect(rc.x - 32, rc.y + 7, 64, 10), [BMTheme labelFont:7], [BMTheme textDim], 0.8, NSTextAlignmentCenter);
        } else {
            BMDrawTrackingText(@"NETS", NSMakeRect(rc.x - 24, rc.y + 7, 48, 10), [BMTheme labelFont:7], [BMTheme textDim], 0.9, NSTextAlignmentCenter);
        }

        // ID + kind pill
        BMDrawText(sample.identifier, NSMakeRect(148, 44, 82, 20), [BMTheme monoFont:15 weight:NSFontWeightBold], [BMTheme text], NSTextAlignmentLeft);
        NSColor *kindCol = [BMTheme colorWithHex:sample.accentHex];
        NSString *kind = [sample kindText];
        NSDictionary *ka = @{NSFontAttributeName: [BMTheme labelFont:7.5], NSForegroundColorAttributeName: kindCol, NSKernAttributeName: @(0.5)};
        CGFloat kw = [kind sizeWithAttributes:ka].width + 12;
        BMFillRoundedRect(NSMakeRect(148, 68, MIN(kw, 80), 15), 7.5, [kindCol colorWithAlphaComponent:0.14], [kindCol colorWithAlphaComponent:0.5], 1.0);
        BMDrawTrackingText(kind, NSMakeRect(154, 68, 72, 15), [BMTheme labelFont:7.5], kindCol, 0.5, NSTextAlignmentLeft);

        BMDrawWrappedText(sample.name, NSMakeRect(24, 106, W - 48, 34), [BMTheme textFont:11.5 weight:NSFontWeightMedium], [BMTheme text], NSTextAlignmentLeft, 1.0);
        BMDrawText([NSString stringWithFormat:@"LOT %@", sample.lot], NSMakeRect(24, 156, 130, 12), [BMTheme monoFont:8.5 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
        if (e.session.demo) {
            [self drawPillText:@"DEMO LOT" atX:W - 12 - 70 y:154 color:[BMTheme amber] font:[BMTheme labelFont:7.5]];
        } else if (!loaded) {
            [self drawPillText:@"NOT LOADED" atX:W - 12 - 76 y:154 color:[BMTheme textDim] font:[BMTheme labelFont:7.5]];
        }
    } else {
        NSRect dash = NSMakeRect(24, 46, 60, 60);
        BMFillRoundedRect(dash, 6, [[BMTheme panel] colorWithAlphaComponent:0.7], [[BMTheme hairline] colorWithAlphaComponent:0.9], 1.0);
        BMDrawText(@"＋", dash, [BMTheme displayFont:22 weight:NSFontWeightLight], [BMTheme textDim], NSTextAlignmentCenter);
        BMDrawText(@"NO SAMPLE", NSMakeRect(96, 58, 120, 16), [BMTheme labelFont:11], [BMTheme text], NSTextAlignmentLeft);
        BMDrawWrappedText(@"Select a die below. Power on and pull vacuum to load.", NSMakeRect(96, 78, 118, 40), [BMTheme textFont:10 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 1.0);
        BMDrawWrappedText(@"The stage heats to the recipe temperature once a die is clamped.", NSMakeRect(24, 122, W - 48, 36), [BMTheme textFont:10 weight:NSFontWeightRegular], [BMTheme textDim], NSTextAlignmentLeft, 1.0);
    }

    // LOAD SAMPLE header
    BMDrawSectionLabel(@"LOAD SAMPLE", NSMakeRect(14, 194, 120, 14), [BMTheme textDim]);
    BMDrawText([NSString stringWithFormat:@"%ld DIES", (long)self.samples.count], NSMakeRect(W - 70, 194, 56, 14), [BMTheme labelFont:8.5], [[BMTheme textDim] colorWithAlphaComponent:0.8], NSTextAlignmentRight);

    for (NSInteger i = 0; i < (NSInteger)self.samples.count; i++) {
        BMSample *s = self.samples[i];
        NSRect row = NSMakeRect(12, BMSampleRowY + i * (BMSampleRowH + BMSampleRowGap), W - 24, BMSampleRowH);
        BOOL selected = (i == self.highlightedSampleIndex);
        BOOL isLoaded = loaded && [sample.identifier isEqualToString:s.identifier];
        if (selected) {
            BMDrawCard(row, 7, YES);
        } else {
            BMFillRoundedRect(row, 7, [[BMTheme panel] colorWithAlphaComponent:0.55], [[BMTheme hairline] colorWithAlphaComponent:0.55], 1.0);
        }
        NSColor *accent = [BMTheme colorWithHex:s.accentHex];
        [accent setFill];
        [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(NSMinX(row) + 10, NSMidY(row) - 3, 6, 6)] fill];
        BMDrawText(s.identifier, NSMakeRect(NSMinX(row) + 22, NSMinY(row), 44, BMSampleRowH), [BMTheme monoFont:10.5 weight:NSFontWeightSemibold], selected ? [BMTheme text] : [BMTheme colorWithHex:@"C9D0D9"], NSTextAlignmentLeft);
        BMDrawText(BMShortName(s), NSMakeRect(NSMinX(row) + 68, NSMinY(row), 100, BMSampleRowH), [BMTheme textFont:10.5 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
        NSString *right;
        if (isLoaded) {
            right = [NSString stringWithFormat:@"%ld/%ld", (long)s.closedNetCount, (long)s.nets.count];
        } else if (s.freeform) {
            right = @"blank";
        } else {
            right = [NSString stringWithFormat:@"%ld nets", (long)s.nets.count];
        }
        BMDrawText(right, NSMakeRect(NSMaxX(row) - 54, NSMinY(row), 46, BMSampleRowH), [BMTheme monoFont:8.5 weight:NSFontWeightMedium], isLoaded ? [BMTheme green] : [[BMTheme textDim] colorWithAlphaComponent:0.75], NSTextAlignmentRight);
    }

    // WIRE SPOOL card
    NSRect spool = NSMakeRect(12, BMSpoolY, W - 24, 94);
    BMDrawGlassCard(spool, 10);
    BMDrawSectionLabel(@"WIRE SPOOL", NSMakeRect(24, BMSpoolY + 8, 120, 12), [BMTheme textDim]);
    [self drawSpoolInRect:NSMakeRect(22, BMSpoolY + 24, 52, 52)];
    BMRecipe *recipe = (e && e.session) ? e.session.recipe : [BMRecipeLibrary defaultRecipe];
    NSString *matName = [recipe.wireMaterial isEqualToString:@"Au"] ? @"Gold" : ([recipe.wireMaterial isEqualToString:@"Al"] ? @"Aluminium" : recipe.wireMaterial);
    BMDrawText([NSString stringWithFormat:@"%@ %.1f µm", matName, recipe.wireDiameterUM], NSMakeRect(84, BMSpoolY + 22, 146, 18), [BMTheme textFont:12 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
    BMDrawText([NSString stringWithFormat:@"%@ · %.1f mil", recipe.identifier, recipe.wireDiameterUM / 25.4], NSMakeRect(84, BMSpoolY + 40, 146, 13), [BMTheme monoFont:9 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
    // segmented bar
    CGFloat pct = e ? e.spoolRemainingPct / 100.0 : 0.82;
    NSInteger segs = 14;
    CGFloat barX = 84, barY = BMSpoolY + 60, barW = 142, barH = 7;
    CGFloat gap = 2.0, sw = (barW - gap * (segs - 1)) / segs;
    NSInteger lit = (NSInteger)llround(pct * segs);
    for (NSInteger i = 0; i < segs; i++) {
        NSRect sr = NSMakeRect(barX + i * (sw + gap), barY, sw, barH);
        NSColor *c = i < lit ? (pct < 0.12 ? [BMTheme red] : [BMTheme aluminium]) : [[BMTheme hairline] colorWithAlphaComponent:0.85];
        BMFillRoundedRect(sr, 1.2, c, nil, 0);
    }
    BMDrawText([NSString stringWithFormat:@"%.0f%% remaining", e ? e.spoolRemainingPct : 82.0], NSMakeRect(84, BMSpoolY + 71, 100, 12), [BMTheme monoFont:9 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);
    BMDrawText((e && e.powerOn && !e.estop) ? @"FEED READY" : @"FEED OFF", NSMakeRect(W - 92, BMSpoolY + 71, 68, 12), [BMTheme labelFont:8], (e && e.powerOn && !e.estop) ? [BMTheme green] : [BMTheme textDim], NSTextAlignmentRight);

    // TOOL card
    NSRect tool = NSMakeRect(12, BMToolY, W - 24, 78);
    BMDrawGlassCard(tool, 10);
    BMDrawSectionLabel(@"WEDGE TOOL", NSMakeRect(24, BMToolY + 8, 120, 12), [BMTheme textDim]);
    BMDrawText(@"62.5 kHz · 12.7 mm Z", NSMakeRect(W - 148, BMToolY + 8, 124, 12), [BMTheme monoFont:8 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentRight);
    [self drawToolIconInRect:NSMakeRect(24, BMToolY + 24, 26, 42)];
    CGFloat life = e ? e.toolLifePct : 1.0;
    NSColor *lifeCol = life > 0.35 ? [BMTheme green] : (life > 0.12 ? [BMTheme amber] : [BMTheme red]);
    BMDrawText([NSString stringWithFormat:@"Life %.0f%%", life * 100.0], NSMakeRect(66, BMToolY + 24, 100, 16), [BMTheme textFont:12 weight:NSFontWeightSemibold], [BMTheme text], NSTextAlignmentLeft);
    // bar
    NSRect track = NSMakeRect(66, BMToolY + 46, W - 92, 6);
    BMFillRoundedRect(track, 3, [BMTheme hairline], nil, 0);
    if (life > 0.005) BMFillRoundedRect(NSMakeRect(NSMinX(track), NSMinY(track), NSWidth(track) * life, 6), 3, lifeCol, nil, 0);
    BMDrawText([NSString stringWithFormat:@"%ld / 50,000 bonds", (long)(e ? e.toolBondCount : 0)], NSMakeRect(66, BMToolY + 58, 140, 12), [BMTheme monoFont:9 weight:NSFontWeightMedium], [BMTheme textDim], NSTextAlignmentLeft);

    // SESSION stats
    BMSession *session = (e && e.session) ? e.session : nil;
    NSInteger bondCount = session ? (NSInteger)session.bonds.count : 0;
    CGFloat yield = session ? session.yieldPercent : 0.0;
    NSInteger faultCount = 0;
    for (BMLogEntry *le in session.log) if (le.kind == BMLogKindFault) faultCount++;
    NSArray<NSString *> *vals = @[[NSString stringWithFormat:@"%ld", (long)bondCount],
                                  bondCount > 0 ? [NSString stringWithFormat:@"%.1f%%", yield] : @"—",
                                  [NSString stringWithFormat:@"%ld", (long)faultCount]];
    NSArray<NSString *> *labs = @[@"BONDS", @"YIELD", @"FAULTS"];
    for (NSInteger i = 0; i < 3; i++) {
        NSRect cell = NSMakeRect(12 + i * 75, BMStatsY, 72, 62);
        BMDrawGlassCard(cell, 8);
        NSColor *vc = [BMTheme text];
        if (i == 1 && bondCount > 0) vc = yield >= 90.0 ? [BMTheme green] : (yield >= 75.0 ? [BMTheme amber] : [BMTheme red]);
        if (i == 2) vc = faultCount > 0 ? [BMTheme red] : [BMTheme text];
        BMDrawText(vals[i], NSMakeRect(NSMinX(cell), BMStatsY + 9, 72, 24), [BMTheme monoFont:16 weight:NSFontWeightSemibold], vc, NSTextAlignmentCenter);
        BMDrawTrackingText(labs[i], NSMakeRect(NSMinX(cell), BMStatsY + 38, 72, 12), [BMTheme labelFont:8], [BMTheme textDim], 1.1, NSTextAlignmentCenter);
    }
}

@end
