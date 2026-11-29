#import <XCTest/XCTest.h>
#import "BMTestSupport.h"
#import "BMTheme.h"
#import "BMUIKit.h"
#import "BMControls.h"
#import "BMToastView.h"
#import "BMStatusStripView.h"
#import "BMTopBarView.h"
#import "BMSidebarView.h"
#import "BMRunLogView.h"
#import "BMConsoleView.h"
#import "BMHelpWindowController.h"
#import "BMShortcutsWindowController.h"
#import "BMSimulationGuideWindowController.h"
#import "BMAboutPanelController.h"

#pragma mark - Private declarations

@interface BMTopBarView (BMViewsTestPrivate)
@property (nonatomic, assign) NSInteger hoverTab;
@property (nonatomic, assign) NSInteger hoverButton;
- (NSRect)tabRect:(NSInteger)i;
- (NSRect)focusRect;
- (NSRect)helpRect;
- (NSRect)operatorRect;
@end

@interface BMSidebarView (BMViewsTestPrivate)
@property (nonatomic, strong) BMPushButton *loadButton;
@property (nonatomic, strong) BMPushButton *sessionButton;
@property (nonatomic, strong) BMPushButton *demoButton;
@property (nonatomic, strong) NSArray<BMSample *> *samples;
@end

@interface BMRunLogView (BMViewsTestPrivate)
@property (nonatomic, strong) NSArray<BMLogEntry *> *entries;
@property (nonatomic, assign) NSInteger hoverRow;
- (NSInteger)rowAtPoint:(NSPoint)p;
@end

@interface BMMicroscopeView (BMViewsTestPrivate)
@property (nonatomic, assign) CGFloat panX;
@property (nonatomic, assign) CGFloat panY;
- (CGFloat)scale;
- (NSPoint)stageCenter;
- (NSPoint)viewPointForMM:(CGPoint)mm;
- (CGPoint)mmForViewPoint:(NSPoint)p;
- (NSRect)rectForPad:(BMPad *)pad;
- (BMPad *)padAtViewPoint:(NSPoint)p;
@end

@interface BMHelpWindowController (BMViewsTestPrivate)
@property (nonatomic, strong) NSScrollView *topicScroll;
@property (nonatomic, strong) NSScrollView *textScroll;
@property (nonatomic, strong) NSTextField *subtitleLabel;
- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView;
- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row;
- (NSTableRowView *)tableView:(NSTableView *)tableView rowViewForRow:(NSInteger)row;
@end

@interface BMAboutPanelController (BMViewsTestPrivate)
@property (nonatomic, strong) NSImageView *iconView;
@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSTextField *versionLabel;
@property (nonatomic, strong) NSTextField *bodyLabel;
@property (nonatomic, strong) NSTextField *fineLabel;
- (void)closeAbout:(id)sender;
@end

@interface BMPreferencesWindowController (BMViewsTestPrivate)
@property (nonatomic, strong) NSButton *guidedHintsCheck;
@property (nonatomic, strong) NSButton *reducedMotionCheck;
@property (nonatomic, strong) NSButton *soundCheck;
@property (nonatomic, strong) NSButton *unitsCheck;
@property (nonatomic, strong) NSTextField *noteLabel;
- (void)refreshFromStore;
- (void)resetPreferences:(id)sender;
- (void)closePreferences:(id)sender;
@end

#pragma mark - Drawing test view

@interface BMDrawTestView : NSView
@property (nonatomic, copy) void (^drawBlock)(NSRect bounds);
@property (nonatomic, strong, nullable) NSColor *background;
@end

@implementation BMDrawTestView
- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) _background = [BMTheme ink];
    return self;
}
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirtyRect {
    if (self.background) {
        [self.background setFill];
        BMFillRect(self.bounds);
    }
    if (self.drawBlock) self.drawBlock(self.bounds);
}
@end

#pragma mark - Helpers

static BOOL BMVColorsEqual(NSColor *a, NSColor *b) {
    NSColor *ca = [a colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    NSColor *cb = [b colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    if (!ca || !cb) return NO;
    return fabs(ca.redComponent - cb.redComponent) < 1e-4 &&
           fabs(ca.greenComponent - cb.greenComponent) < 1e-4 &&
           fabs(ca.blueComponent - cb.blueComponent) < 1e-4 &&
           fabs(ca.alphaComponent - cb.alphaComponent) < 1e-4;
}

static NSString *BMVHexOf(NSColor *color) {
    NSColor *c = [color colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    if (!c) return @"";
    return [NSString stringWithFormat:@"%02X%02X%02X",
            (unsigned)lrint(c.redComponent * 255.0),
            (unsigned)lrint(c.greenComponent * 255.0),
            (unsigned)lrint(c.blueComponent * 255.0)];
}

static BOOL BMVFontIsBold(NSFont *font) {
    return ([font.fontDescriptor symbolicTraits] & NSFontDescriptorTraitBold) != 0;
}

static void BMVClickPushButton(BMPushButton *button) {
    NSPoint center = NSMakePoint(NSMidX(button.bounds), NSMidY(button.bounds));
    [button mouseDown:BMFakeMouseInView(button, center, NSEventTypeLeftMouseDown, 1, 0)];
    [button mouseUp:BMFakeMouseInView(button, center, NSEventTypeLeftMouseUp, 1, 0)];
}

static NSButton *BMVFindButton(NSView *root, NSString *title) {
    if ([root isKindOfClass:[NSButton class]] && [((NSButton *)root).title isEqualToString:title]) return (NSButton *)root;
    for (NSView *sub in root.subviews) {
        NSButton *found = BMVFindButton(sub, title);
        if (found) return found;
    }
    return nil;
}

static void BMVToggleCheck(NSButton *check) {
    check.state = (check.state == NSControlStateValueOn) ? NSControlStateValueOff : NSControlStateValueOn;
    [NSApp sendAction:check.action to:check.target from:check];
}

static BMSimulationEngine *BMVEngineUnloadedPowered(void) {
    BMSession *session = [BMSampleLibrary newSessionWithSample:[BMSampleLibrary demoSample] recipe:[BMRecipeLibrary defaultRecipe]];
    BMSimulationEngine *e = [[BMSimulationEngine alloc] initWithSession:session];
    [e powerKey];
    BMTestAdvance(e, 1.3);
    return e;
}

#pragma mark - Tests

@interface BMViewsTests : XCTestCase
@end

@implementation BMViewsTests

- (NSString *)digestOf:(NSView *)view {
    [view setNeedsDisplay:YES];
    return BMTestBitmapDigest(BMTestRenderView(view));
}

- (NSBitmapImageRep *)renderDrawBlock:(void (^)(NSRect bounds))block size:(NSSize)size {
    BMDrawTestView *v = [[BMDrawTestView alloc] initWithFrame:NSMakeRect(0, 0, size.width, size.height)];
    v.drawBlock = block;
    return BMTestRenderView(v);
}

- (NSBitmapImageRep *)renderDrawBlock:(void (^)(NSRect bounds))block size:(NSSize)size background:(nullable NSColor *)background {
    BMDrawTestView *v = [[BMDrawTestView alloc] initWithFrame:NSMakeRect(0, 0, size.width, size.height)];
    v.drawBlock = block;
    v.background = background;
    return BMTestRenderView(v);
}

#pragma mark - BMTheme

- (void)testThemePaletteHexAndDistinctness {
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
#define BM_CHECK_THEME_COLOR(getter, hex) do { \
        NSColor *c = [BMTheme getter]; \
        XCTAssertNotNil(c); \
        XCTAssertTrue(BMVColorsEqual(c, [BMTheme colorWithHex:hex]), @"%@ should be #%@", @#getter, hex); \
        XCTAssertEqualObjects(BMVHexOf(c), hex, @"%@ hex", @#getter); \
        [seen addObject:BMVHexOf(c)]; \
    } while (0)
    BM_CHECK_THEME_COLOR(ink, @"0B0D10");
    BM_CHECK_THEME_COLOR(graphite, @"12151A");
    BM_CHECK_THEME_COLOR(panel, @"181C22");
    BM_CHECK_THEME_COLOR(panelHi, @"1F242C");
    BM_CHECK_THEME_COLOR(hairline, @"2A303A");
    BM_CHECK_THEME_COLOR(aluminium, @"B9C0C9");
    BM_CHECK_THEME_COLOR(aluminiumDark, @"6E7681");
    BM_CHECK_THEME_COLOR(text, @"E8ECF2");
    BM_CHECK_THEME_COLOR(textDim, @"8A93A0");
    BM_CHECK_THEME_COLOR(amber, @"FFB454");
    BM_CHECK_THEME_COLOR(amberDeep, @"E07B1A");
    BM_CHECK_THEME_COLOR(cyan, @"63D8FF");
    BM_CHECK_THEME_COLOR(green, @"5BE39B");
    BM_CHECK_THEME_COLOR(red, @"FF5F57");
    BM_CHECK_THEME_COLOR(orange, @"FF8A4C");
    BM_CHECK_THEME_COLOR(violet, @"A78BFA");
    BM_CHECK_THEME_COLOR(gold, @"E8C36A");
    BM_CHECK_THEME_COLOR(pcb, @"0E2A22");
    BM_CHECK_THEME_COLOR(ceramic, @"D8D2C4");
    BM_CHECK_THEME_COLOR(siliconA, @"263149");
    BM_CHECK_THEME_COLOR(siliconB, @"6B4C8A");
#undef BM_CHECK_THEME_COLOR
    XCTAssertEqual(seen.count, 21, @"Every palette entry is a distinct colour");

    // Hex parsing accepts a leading #, lowercase and mixed case.
    XCTAssertTrue(BMVColorsEqual([BMTheme colorWithHex:@"#ffb454"], [BMTheme amber]));
    XCTAssertTrue(BMVColorsEqual([BMTheme colorWithHex:@"ffb454"], [BMTheme amber]));
    XCTAssertTrue(BMVColorsEqual([BMTheme colorWithHex:@"#0b0d10"], [BMTheme ink]));
    NSColor *parsed = [[BMTheme colorWithHex:@"#63D8FF"] colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    XCTAssertEqualWithAccuracy(parsed.alphaComponent, 1.0, 1e-9);
}

- (void)testThemeFonts {
    NSFont *display = [BMTheme displayFont:17 weight:NSFontWeightBold];
    XCTAssertEqualWithAccuracy(display.pointSize, 17.0, 1e-9);
    XCTAssertTrue(BMVFontIsBold(display));
    XCTAssertFalse(display.isFixedPitch);

    NSFont *regular = [BMTheme textFont:12.5 weight:NSFontWeightRegular];
    XCTAssertEqualWithAccuracy(regular.pointSize, 12.5, 1e-9);
    XCTAssertFalse(BMVFontIsBold(regular));

    NSFont *semibold = [BMTheme textFont:13 weight:NSFontWeightSemibold];
    XCTAssertEqualWithAccuracy(semibold.pointSize, 13.0, 1e-9);
    XCTAssertTrue(BMVFontIsBold(semibold));

    NSFont *mono = [BMTheme monoFont:11 weight:NSFontWeightMedium];
    XCTAssertEqualWithAccuracy(mono.pointSize, 11.0, 1e-9);
    XCTAssertTrue(mono.isFixedPitch);
    XCTAssertEqualObjects(mono.fontName, [NSFont monospacedSystemFontOfSize:11 weight:NSFontWeightMedium].fontName);

    NSFont *label = [BMTheme labelFont:9.5];
    XCTAssertEqualWithAccuracy(label.pointSize, 9.5, 1e-9);
    XCTAssertTrue(BMVFontIsBold(label));
}

- (void)testThemeGradeAndStateColors {
    XCTAssertEqualObjects([BMTheme hexForGrade:BMBondGradeA], @"#5BE39B");
    XCTAssertEqualObjects([BMTheme hexForGrade:BMBondGradeB], @"#63D8FF");
    XCTAssertEqualObjects([BMTheme hexForGrade:BMBondGradeC], @"#FFB454");
    XCTAssertEqualObjects([BMTheme hexForGrade:BMBondGradeD], @"#FF8A4C");
    XCTAssertEqualObjects([BMTheme hexForGrade:BMBondGradeF], @"#FF5F57");
    XCTAssertEqualObjects([BMTheme hexForGrade:(BMBondGrade)99], @"#FF5F57", @"Unknown grades fall back to red");

    XCTAssertTrue([BMTheme colorForGrade:BMBondGradeA] == [BMTheme green]);
    XCTAssertTrue([BMTheme colorForGrade:BMBondGradeB] == [BMTheme cyan]);
    XCTAssertTrue([BMTheme colorForGrade:BMBondGradeC] == [BMTheme amber]);
    XCTAssertTrue([BMTheme colorForGrade:BMBondGradeD] == [BMTheme orange]);
    XCTAssertTrue([BMTheme colorForGrade:BMBondGradeF] == [BMTheme red]);
    XCTAssertTrue([BMTheme colorForGrade:(BMBondGrade)99] == [BMTheme red]);
    for (NSInteger g = BMBondGradeA; g <= BMBondGradeF; g++) {
        NSColor *c = [BMTheme colorForGrade:(BMBondGrade)g];
        XCTAssertEqualObjects(BMVHexOf(c), [[BMTheme hexForGrade:(BMBondGrade)g] substringFromIndex:1], @"Grade %ld colour matches its hex", (long)g);
    }

    NSArray<NSNumber *> *greenStates = @[@(BMMachineStateReady), @(BMMachineStateMeasuring), @(BMMachineStateComplete)];
    NSArray<NSNumber *> *amberStates = @[@(BMMachineStateBoot), @(BMMachineStateHeating), @(BMMachineStateFirstBond),
                                         @(BMMachineStateSecondBond), @(BMMachineStateStitchBond), @(BMMachineStateLooping),
                                         @(BMMachineStateCooling)];
    NSArray<NSNumber *> *redStates = @[@(BMMachineStateFault), @(BMMachineStateEmergencyStop)];
    NSArray<NSNumber *> *dimStates = @[@(BMMachineStateOff), @(BMMachineStateIdle), @(BMMachineStateStandby)];
    for (NSNumber *n in greenStates) XCTAssertTrue([BMTheme colorForState:(BMMachineState)n.integerValue] == [BMTheme green], @"state %@", n);
    for (NSNumber *n in amberStates) XCTAssertTrue([BMTheme colorForState:(BMMachineState)n.integerValue] == [BMTheme amber], @"state %@", n);
    for (NSNumber *n in redStates) XCTAssertTrue([BMTheme colorForState:(BMMachineState)n.integerValue] == [BMTheme red], @"state %@", n);
    for (NSNumber *n in dimStates) XCTAssertTrue([BMTheme colorForState:(BMMachineState)n.integerValue] == [BMTheme textDim], @"state %@", n);
}

- (void)testThemeDrawingHelpersProduceVariedDeterministicOutput {
    NSSize size = NSMakeSize(240, 240);
    void (^draw)(NSRect) = ^(NSRect b) {
        BMFillGradient(NSMakeRect(0, 0, 240, 56), @[[BMTheme red], [BMTheme amber], [BMTheme cyan]], -90);
        BMFillRoundedRect(NSMakeRect(10, 66, 80, 36), 8, [BMTheme panelHi], [BMTheme amber], 1.5);
        BMFillRoundedRect(NSMakeRect(100, 66, 36, 36), 6, nil, [BMTheme cyan], 1.5);
        BMFillRoundedRect(NSMakeRect(146, 66, 36, 36), 6, [BMTheme green], nil, 0);
        BMDrawHairline(NSMakeRect(10, 110, 220, 2), [BMTheme hairline]);
        BMDrawScrew(NSMakePoint(30, 134), 12, 30);
        BMDrawPanel(NSMakeRect(56, 114, 56, 40), 6);
        BMDrawCard(NSMakeRect(120, 114, 50, 40), 6, YES);
        BMDrawCard(NSMakeRect(178, 114, 50, 40), 6, NO);
        BMDrawGlow(NSMakePoint(30, 180), 18, [BMTheme amber], 0.6);
        BMDrawPill(@"A", NSMakeRect(58, 164, 40, 18), [BMTheme green], [BMTheme labelFont:8], YES);
        BMDrawPill(@"B", NSMakeRect(104, 164, 40, 18), [BMTheme cyan], [BMTheme labelFont:8], NO);
        BMDrawText(@"Hello", NSMakeRect(150, 160, 80, 16), nil, nil, NSTextAlignmentLeft);
        BMDrawTrackingText(@"TRACK", NSMakeRect(150, 176, 80, 12), nil, nil, 1.0, NSTextAlignmentLeft);
        BMDrawBrushedMetal(NSMakeRect(10, 200, 100, 34), 6);
        BMDrawNoise(NSMakeRect(120, 200, 60, 34), 0.6);
        NSBezierPath *arc = BMArcPath(NSMakePoint(204, 216), 12, 20, 250, NO);
        [[BMTheme amber] setStroke];
        arc.lineWidth = 2.0;
        [arc stroke];
    };
    NSBitmapImageRep *rep = [self renderDrawBlock:draw size:size];
    XCTAssertTrue(BMTestBitmapHasVariation(rep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(rep), 12);
    NSString *d1 = BMTestBitmapDigest(rep);
    NSString *d2 = BMTestBitmapDigest([self renderDrawBlock:draw size:size]);
    XCTAssertEqualObjects(d1, d2, @"Theme drawing helpers are deterministic");

    // A gradient alone produces a smooth range of colours.
    NSBitmapImageRep *gradient = [self renderDrawBlock:^(NSRect b) {
        BMFillGradient(b, @[[BMTheme ink], [BMTheme amber], [BMTheme text]], 0);
    } size:NSMakeSize(160, 40)];
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(gradient), 10);

    // Empty colour arrays and nil text are safe no-ops.
    NSString *blank = BMTestBitmapDigest([self renderDrawBlock:^(NSRect b) { (void)b; } size:NSMakeSize(80, 40)]);
    NSString *noops = BMTestBitmapDigest([self renderDrawBlock:^(NSRect b) {
        BMFillGradient(b, @[], 0);
        BMDrawText(nil, b, nil, nil, NSTextAlignmentLeft);
        BMDrawTrackingText(nil, b, nil, nil, 2.0, NSTextAlignmentCenter);
    } size:NSMakeSize(80, 40)]);
    XCTAssertEqualObjects(blank, noops, @"Nil text and empty gradients draw nothing");
}

- (void)testThemeCardPillAndGlowVariants {
    NSSize size = NSMakeSize(140, 80);
    NSString *selected = BMTestBitmapDigest([self renderDrawBlock:^(NSRect b) {
        BMDrawCard(NSInsetRect(b, 8, 8), 8, YES);
    } size:size]);
    NSString *plain = BMTestBitmapDigest([self renderDrawBlock:^(NSRect b) {
        BMDrawCard(NSInsetRect(b, 8, 8), 8, NO);
    } size:size]);
    XCTAssertNotEqualObjects(selected, plain, @"Selected card draws an amber border");
    XCTAssertTrue(BMTestBitmapHasVariation([self renderDrawBlock:^(NSRect b) {
        BMDrawCard(NSInsetRect(b, 8, 8), 8, YES);
    } size:size]));

    NSString *filled = BMTestBitmapDigest([self renderDrawBlock:^(NSRect b) {
        BMDrawPill(@"PASS", NSMakeRect(20, 30, 100, 20), [BMTheme green], [BMTheme labelFont:9], YES);
    } size:size]);
    NSString *hollow = BMTestBitmapDigest([self renderDrawBlock:^(NSRect b) {
        BMDrawPill(@"PASS", NSMakeRect(20, 30, 100, 20), [BMTheme green], [BMTheme labelFont:9], NO);
    } size:size]);
    XCTAssertNotEqualObjects(filled, hollow, @"Filled and outlined pills render differently");

    // Glow fades to transparent at its edge.
    NSBitmapImageRep *glow = [self renderDrawBlock:^(NSRect b) {
        BMDrawGlow(NSMakePoint(NSMidX(b), NSMidY(b)), 30, [BMTheme amber], 0.8);
    } size:size background:[NSColor blackColor]];
    XCTAssertTrue(BMTestBitmapHasVariation(glow));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(glow), 4);
}

- (void)testThemeVignetteBrushedMetalNoiseAndArc {
    // Vignette darkens the corners relative to the centre.
    NSSize size = NSMakeSize(160, 160);
    NSBitmapImageRep *vignette = [self renderDrawBlock:^(NSRect b) {
        BMDrawVignette(b, 0.95);
    } size:size background:[NSColor whiteColor]];
    XCTAssertTrue(BMTestBitmapHasVariation(vignette));
    NSColor *center = [[vignette colorAtX:80 y:80] colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    NSColor *corner = [[vignette colorAtX:2 y:2] colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    XCTAssertNotNil(center);
    XCTAssertNotNil(corner);
    XCTAssertGreaterThan(center.redComponent, corner.redComponent + 0.3, @"Vignette edges are darker than the centre");

    // Brushed metal is deterministic and textured.
    NSSize metalSize = NSMakeSize(220, 80);
    void (^metal)(NSRect) = ^(NSRect b) {
        BMDrawBrushedMetal(NSMakeRect(10, 10, 200, 60), 8);
    };
    NSBitmapImageRep *metalRep = [self renderDrawBlock:metal size:metalSize];
    XCTAssertTrue(BMTestBitmapHasVariation(metalRep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(metalRep), 8);
    XCTAssertEqualObjects(BMTestBitmapDigest(metalRep), BMTestBitmapDigest([self renderDrawBlock:metal size:metalSize]), @"Brushed metal is deterministic");

    // Noise image is a lazily created singleton.
    NSImage *noise = BMNoiseImage();
    XCTAssertNotNil(noise);
    XCTAssertTrue(noise == BMNoiseImage(), @"Noise texture is cached");
    XCTAssertEqualWithAccuracy(noise.size.width, 160.0, 1e-9);
    XCTAssertEqualWithAccuracy(noise.size.height, 160.0, 1e-9);
    NSBitmapImageRep *noiseRep = (NSBitmapImageRep *)noise.representations.firstObject;
    XCTAssertTrue([noiseRep isKindOfClass:[NSBitmapImageRep class]]);
    XCTAssertEqual(noiseRep.pixelsWide, 160);
    XCTAssertEqual(noiseRep.pixelsHigh, 160);
    XCTAssertTrue(noiseRep.bitmapData != NULL);

    NSBitmapImageRep *noiseRender = [self renderDrawBlock:^(NSRect b) {
        BMDrawNoise(b, 1.0);
    } size:size background:[NSColor blackColor]];
    XCTAssertTrue(BMTestBitmapHasVariation(noiseRender));

    // Arc path bounds.
    NSBezierPath *full = BMArcPath(NSMakePoint(100, 100), 20, 0, 359.99, NO);
    XCTAssertGreaterThan(full.elementCount, 0);
    XCTAssertEqualWithAccuracy(NSMidX(full.bounds), 100.0, 0.5);
    XCTAssertEqualWithAccuracy(NSMidY(full.bounds), 100.0, 0.5);
    XCTAssertEqualWithAccuracy(NSWidth(full.bounds), 40.0, 0.5);
    XCTAssertEqualWithAccuracy(NSHeight(full.bounds), 40.0, 0.5);
    NSBezierPath *quarter = BMArcPath(NSMakePoint(100, 100), 15, 0, 90, NO);
    XCTAssertGreaterThan(quarter.elementCount, 0);
    XCTAssertEqualWithAccuracy(NSWidth(quarter.bounds), 15.0, 0.5);
    XCTAssertEqualWithAccuracy(NSHeight(quarter.bounds), 15.0, 0.5);
    NSBezierPath *clockwise = BMArcPath(NSMakePoint(50, 50), 10, 0, 180, YES);
    XCTAssertGreaterThan(clockwise.elementCount, 0);
    XCTAssertEqualWithAccuracy(NSWidth(clockwise.bounds), 20.0, 0.5);
    XCTAssertEqualWithAccuracy(NSHeight(clockwise.bounds), 10.0, 0.5);
}

- (void)testFormatClock {
    NSDateComponents *comp = [[NSDateComponents alloc] init];
    comp.year = 2026;
    comp.month = 12;
    comp.day = 20;
    comp.hour = 9;
    comp.minute = 5;
    comp.second = 7;
    NSCalendar *cal = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    NSDate *fixed = [cal dateFromComponents:comp];
    XCTAssertEqualObjects(BMFormatClock(fixed), @"09:05:07");

    NSDateComponents *late = [[NSDateComponents alloc] init];
    late.year = 2026;
    late.month = 1;
    late.day = 2;
    late.hour = 23;
    late.minute = 59;
    late.second = 59;
    XCTAssertEqualObjects(BMFormatClock([cal dateFromComponents:late]), @"23:59:59");

    NSString *now = BMFormatClock(nil);
    XCTAssertEqual(now.length, 8);
    XCTAssertEqual([now characterAtIndex:2], ':');
    XCTAssertEqual([now characterAtIndex:5], ':');
    NSCharacterSet *digits = [NSCharacterSet decimalDigitCharacterSet];
    for (NSUInteger i = 0; i < now.length; i++) {
        if (i == 2 || i == 5) continue;
        XCTAssertTrue([digits characterIsMember:[now characterAtIndex:i]], @"Clock digits at %lu", (unsigned long)i);
    }
}

#pragma mark - BMUIKit

- (void)testFlippedViewAndCardClipView {
    BMFlippedView *flipped = [[BMFlippedView alloc] initWithFrame:NSMakeRect(0, 0, 120, 80)];
    XCTAssertTrue(flipped.isFlipped);

    BMCardClipView *clip = [[BMCardClipView alloc] initWithFrame:NSMakeRect(0, 0, 120, 80)];
    XCTAssertTrue(clip.wantsLayer);
    BMTestHostView(clip);
    XCTAssertNotNil(clip.layer);
    XCTAssertEqualWithAccuracy(clip.layer.cornerRadius, 10.0, 1e-9);
    XCTAssertTrue(clip.layer.masksToBounds);
    XCTAssertEqualWithAccuracy(clip.layer.borderWidth, 1.0, 1e-9);
    XCTAssertTrue(clip.layer.borderColor != NULL);
    XCTAssertTrue(clip.layer.backgroundColor != NULL);
}

- (void)testInteractiveViewCallbacks {
    BMInteractiveView *v = [[BMInteractiveView alloc] initWithFrame:NSMakeRect(0, 0, 200, 120)];
    XCTAssertTrue(v.isFlipped);
    BMTestHostView(v);
    [v updateTrackingAreas];
    BOOL hasOwnTracking = NO;
    for (NSTrackingArea *t in v.trackingAreas) if (t.owner == v) hasOwnTracking = YES;
    XCTAssertTrue(hasOwnTracking, @"Interactive view installs a hover tracking area");

    __block NSPoint clickPoint = NSZeroPoint;
    __block NSInteger clicks = 0;
    __block NSPoint hoverPoint = NSZeroPoint;
    __block NSInteger hovers = 0;
    __block NSInteger scrolls = 0;
    v.onClick = ^(NSPoint point, NSEvent *event) { clickPoint = point; clicks++; };
    v.onHover = ^(NSPoint point) { hoverPoint = point; hovers++; };
    v.onScroll = ^(NSEvent *event) { scrolls++; };

    [v mouseDown:BMFakeMouseInView(v, NSMakePoint(42, 24), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(clicks, 1);
    XCTAssertEqualWithAccuracy(clickPoint.x, 42.0, 0.01);
    XCTAssertEqualWithAccuracy(clickPoint.y, 24.0, 0.01);

    [v mouseMoved:BMFakeMouseInView(v, NSMakePoint(70, 80), NSEventTypeMouseMoved, 0, 0)];
    XCTAssertEqual(hovers, 1);
    XCTAssertEqualWithAccuracy(hoverPoint.x, 70.0, 0.01);
    XCTAssertEqualWithAccuracy(hoverPoint.y, 80.0, 0.01);

    [v mouseExited:BMFakeMouseInView(v, NSMakePoint(0, 0), NSEventTypeMouseExited, 0, 0)];
    XCTAssertEqual(hovers, 2);
    XCTAssertEqualWithAccuracy(hoverPoint.x, -1.0, 1e-9);
    XCTAssertEqualWithAccuracy(hoverPoint.y, -1.0, 1e-9);

    [v scrollWheel:BMFakeScroll(3, NO, 0)];
    XCTAssertEqual(scrolls, 1);

    // Re-installing tracking areas does not accumulate stale ones.
    [v updateTrackingAreas];
    NSInteger ownAreas = 0;
    for (NSTrackingArea *t in v.trackingAreas) if (t.owner == v) ownAreas++;
    XCTAssertEqual(ownAreas, 1);

    // Nil callbacks are safe.
    v.onClick = nil;
    v.onHover = nil;
    v.onScroll = nil;
    XCTAssertNoThrow([v mouseDown:BMFakeMouseInView(v, NSMakePoint(5, 5), NSEventTypeLeftMouseDown, 1, 0)]);
    XCTAssertNoThrow([v mouseMoved:BMFakeMouseInView(v, NSMakePoint(5, 5), NSEventTypeMouseMoved, 0, 0)]);
    XCTAssertNoThrow([v mouseExited:BMFakeMouseInView(v, NSMakePoint(0, 0), NSEventTypeMouseExited, 0, 0)]);
    XCTAssertNoThrow([v scrollWheel:BMFakeScroll(1, NO, 0)]);
}

- (void)testWrappedTextAndGlassHelpers {
    NSSize size = NSMakeSize(240, 160);
    NSBitmapImageRep *rep = [self renderDrawBlock:^(NSRect b) {
        (void)b;
        BMDrawGlassCard(NSMakeRect(8, 8, 100, 60), 10);
        BMDrawGlassPanel(NSMakeRect(120, 8, 100, 60), 10);
        BMDrawSectionLabel(@"SECTION", NSMakeRect(12, 78, 120, 14), nil);
        BMDrawSectionLabel(@"AMBER", NSMakeRect(130, 78, 100, 14), [BMTheme amber]);
        BMDrawWrappedText(@"Wrapped body text that spans more than one line inside the box for layout coverage.",
                          NSMakeRect(10, 100, 120, 50), [BMTheme textFont:11 weight:NSFontWeightRegular], [BMTheme text], NSTextAlignmentLeft, 2.0);
        BMDrawWrappedText(@"Fallback fonts and colours", NSMakeRect(140, 100, 90, 40), nil, nil, NSTextAlignmentCenter, 1.0);
        BMDrawWrappedText(@"", NSMakeRect(0, 0, 10, 10), nil, nil, NSTextAlignmentLeft, 0);
    } size:size];
    XCTAssertTrue(BMTestBitmapHasVariation(rep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(rep), 8);
    XCTAssertEqualObjects(BMTestBitmapDigest(rep), BMTestBitmapDigest([self renderDrawBlock:^(NSRect b) {
        (void)b;
        BMDrawGlassCard(NSMakeRect(8, 8, 100, 60), 10);
        BMDrawGlassPanel(NSMakeRect(120, 8, 100, 60), 10);
        BMDrawSectionLabel(@"SECTION", NSMakeRect(12, 78, 120, 14), nil);
        BMDrawSectionLabel(@"AMBER", NSMakeRect(130, 78, 100, 14), [BMTheme amber]);
        BMDrawWrappedText(@"Wrapped body text that spans more than one line inside the box for layout coverage.",
                          NSMakeRect(10, 100, 120, 50), [BMTheme textFont:11 weight:NSFontWeightRegular], [BMTheme text], NSTextAlignmentLeft, 2.0);
        BMDrawWrappedText(@"Fallback fonts and colours", NSMakeRect(140, 100, 90, 40), nil, nil, NSTextAlignmentCenter, 1.0);
        BMDrawWrappedText(@"", NSMakeRect(0, 0, 10, 10), nil, nil, NSTextAlignmentLeft, 0);
    } size:size]), @"Glass helpers render deterministically");
}

#pragma mark - BMTopBarView

- (void)testTopBarDefaultsAndGeometry {
    BMTopBarView *bar = [[BMTopBarView alloc] initWithFrame:NSMakeRect(0, 0, 1440, 56)];
    XCTAssertTrue(bar.isFlipped);
    XCTAssertTrue(bar.acceptsFirstResponder);
    XCTAssertEqual(bar.selectedTab, 1);
    XCTAssertFalse(bar.focusMode);
    XCTAssertFalse(bar.screenshotMode);
    XCTAssertEqualObjects(bar.clockText, @"14:32:08");
    XCTAssertEqualObjects(bar.operatorName, @"LAB-OP");
    XCTAssertNil(bar.onSelectTab);
    XCTAssertNil(bar.onFocus);
    XCTAssertNil(bar.onPreferences);
    XCTAssertNil(bar.onHelp);
    NSArray<NSString *> *expectedTitles = @[@"Machine", @"Bonder", @"Inspection", @"Cryostat", @"Recipes"];
    XCTAssertEqualObjects([BMTopBarView tabTitles], expectedTitles);

    BMTestHostViewSized(bar, NSMakeSize(1440, 56));
    for (NSInteger i = 0; i < 5; i++) {
        NSRect r = [bar tabRect:i];
        XCTAssertEqualWithAccuracy(r.origin.x, 336.0 + i * 102.0, 1e-9);
        XCTAssertEqualWithAccuracy(r.origin.y, 0.0, 1e-9);
        XCTAssertEqualWithAccuracy(r.size.width, 102.0, 1e-9);
        XCTAssertEqualWithAccuracy(r.size.height, 56.0, 1e-9);
    }
    XCTAssertTrue(NSEqualRects([bar focusRect], NSMakeRect(1302, 14, 96, 28)));
    XCTAssertTrue(NSEqualRects([bar helpRect], NSMakeRect(1406, 15, 26, 26)));
    XCTAssertTrue(NSEqualRects([bar operatorRect], NSMakeRect(1202, 16, 92, 24)));
    XCTAssertEqual(bar.hoverTab, -1);
    XCTAssertEqual(bar.hoverButton, 0);
}

- (void)testTopBarClicksAndHover {
    BMTopBarView *bar = [[BMTopBarView alloc] initWithFrame:NSMakeRect(0, 0, 1440, 56)];
    BMTestHostViewSized(bar, NSMakeSize(1440, 56));
    __block NSInteger pickedTab = -1;
    __block NSInteger picks = 0, focusCount = 0, helpCount = 0, prefCount = 0;
    bar.onSelectTab = ^(NSInteger tab) { pickedTab = tab; picks++; };
    bar.onFocus = ^{ focusCount++; };
    bar.onHelp = ^{ helpCount++; };
    bar.onPreferences = ^{ prefCount++; };

    for (NSInteger i = 0; i < 5; i++) {
        NSRect r = [bar tabRect:i];
        [bar mouseDown:BMFakeMouseInView(bar, NSMakePoint(NSMidX(r), NSMidY(r)), NSEventTypeLeftMouseDown, 1, 0)];
        XCTAssertEqual(pickedTab, i, @"Tab %ld click", (long)i);
    }
    XCTAssertEqual(picks, 5);

    NSRect fr = [bar focusRect];
    [bar mouseDown:BMFakeMouseInView(bar, NSMakePoint(NSMidX(fr), NSMidY(fr)), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(focusCount, 1);
    NSRect hr = [bar helpRect];
    [bar mouseDown:BMFakeMouseInView(bar, NSMakePoint(NSMidX(hr), NSMidY(hr)), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(helpCount, 1);
    NSRect or = [bar operatorRect];
    [bar mouseDown:BMFakeMouseInView(bar, NSMakePoint(NSMidX(or), NSMidY(or)), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(prefCount, 1);

    // Optional callbacks: clicking without handlers is safe.
    bar.onSelectTab = nil;
    bar.onFocus = nil;
    bar.onHelp = nil;
    bar.onPreferences = nil;
    XCTAssertNoThrow([bar mouseDown:BMFakeMouseInView(bar, NSMakePoint(NSMidX([bar tabRect:0]), 28), NSEventTypeLeftMouseDown, 1, 0)]);
    XCTAssertNoThrow([bar mouseDown:BMFakeMouseInView(bar, NSMakePoint(NSMidX(fr), NSMidY(fr)), NSEventTypeLeftMouseDown, 1, 0)]);
    XCTAssertNoThrow([bar mouseDown:BMFakeMouseInView(bar, NSMakePoint(NSMidX(hr), NSMidY(hr)), NSEventTypeLeftMouseDown, 1, 0)]);
    XCTAssertNoThrow([bar mouseDown:BMFakeMouseInView(bar, NSMakePoint(NSMidX(or), NSMidY(or)), NSEventTypeLeftMouseDown, 1, 0)]);

    // Hover tracking.
    NSString *base = [self digestOf:bar];
    NSRect t2 = [bar tabRect:2];
    [bar mouseMoved:BMFakeMouseInView(bar, NSMakePoint(NSMidX(t2), 28), NSEventTypeMouseMoved, 0, 0)];
    XCTAssertEqual(bar.hoverTab, 2);
    XCTAssertEqual(bar.hoverButton, 0);
    NSString *hoverTabDigest = [self digestOf:bar];
    XCTAssertNotEqualObjects(hoverTabDigest, base, @"Hovering a tab highlights it");

    [bar mouseMoved:BMFakeMouseInView(bar, NSMakePoint(NSMidX(fr), NSMidY(fr)), NSEventTypeMouseMoved, 0, 0)];
    XCTAssertEqual(bar.hoverTab, -1);
    XCTAssertEqual(bar.hoverButton, 1);
    NSString *hoverFocus = [self digestOf:bar];
    XCTAssertNotEqualObjects(hoverFocus, base);
    XCTAssertNotEqualObjects(hoverFocus, hoverTabDigest);

    [bar mouseMoved:BMFakeMouseInView(bar, NSMakePoint(NSMidX(hr), NSMidY(hr)), NSEventTypeMouseMoved, 0, 0)];
    XCTAssertEqual(bar.hoverButton, 2);
    NSString *hoverHelp = [self digestOf:bar];
    XCTAssertNotEqualObjects(hoverHelp, base);
    XCTAssertNotEqualObjects(hoverHelp, hoverFocus);

    [bar mouseMoved:BMFakeMouseInView(bar, NSMakePoint(NSMidX(or), NSMidY(or)), NSEventTypeMouseMoved, 0, 0)];
    XCTAssertEqual(bar.hoverButton, 3);
    NSString *hoverOperator = [self digestOf:bar];
    XCTAssertNotEqualObjects(hoverOperator, base);
    XCTAssertNotEqualObjects(hoverOperator, hoverFocus);
    XCTAssertNotEqualObjects(hoverOperator, hoverHelp);

    // Moving over empty chrome clears hover.
    [bar mouseMoved:BMFakeMouseInView(bar, NSMakePoint(900, 28), NSEventTypeMouseMoved, 0, 0)];
    XCTAssertEqual(bar.hoverTab, -1);
    XCTAssertEqual(bar.hoverButton, 0);
    XCTAssertEqualObjects([self digestOf:bar], base);

    // Re-enter and leave the view.
    [bar mouseMoved:BMFakeMouseInView(bar, NSMakePoint(NSMidX(t2), 28), NSEventTypeMouseMoved, 0, 0)];
    XCTAssertEqual(bar.hoverTab, 2);
    [bar mouseExited:BMFakeMouseInView(bar, NSZeroPoint, NSEventTypeMouseExited, 0, 0)];
    XCTAssertEqual(bar.hoverTab, -1);
    XCTAssertEqual(bar.hoverButton, 0);
    XCTAssertEqualObjects([self digestOf:bar], base, @"Exiting restores the default chrome");
}

- (void)testTopBarRenderingReflectsState {
    BMTopBarView *bar = [[BMTopBarView alloc] initWithFrame:NSMakeRect(0, 0, 1440, 56)];
    BMTestHostViewSized(bar, NSMakeSize(1440, 56));
    NSBitmapImageRep *rep = BMTestRenderView(bar);
    XCTAssertTrue(BMTestBitmapHasVariation(rep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(rep), 12);
    NSString *base = BMTestBitmapDigest(rep);
    XCTAssertEqualObjects([self digestOf:bar], base, @"Deterministic re-render");

    NSMutableSet<NSString *> *tabDigests = [NSMutableSet set];
    for (NSInteger i = 0; i < 5; i++) {
        bar.selectedTab = i;
        [tabDigests addObject:[self digestOf:bar]];
    }
    XCTAssertEqual(tabDigests.count, 5, @"Every selected tab renders differently");
    XCTAssertTrue([tabDigests containsObject:base]);
    bar.selectedTab = 1;
    XCTAssertEqualObjects([self digestOf:bar], base);

    bar.focusMode = YES;
    NSString *focusDigest = [self digestOf:bar];
    XCTAssertNotEqualObjects(focusDigest, base, @"Focus mode switches the button to Exit Focus");
    bar.focusMode = NO;
    XCTAssertEqualObjects([self digestOf:bar], base);

    bar.clockText = @"09:08:07";
    XCTAssertNotEqualObjects([self digestOf:bar], base, @"Clock text is drawn");
    bar.clockText = @"14:32:08";
    XCTAssertEqualObjects([self digestOf:bar], base);

    bar.operatorName = @"DR-WU";
    XCTAssertNotEqualObjects([self digestOf:bar], base, @"Operator name is drawn");
    bar.operatorName = @"LAB-OP";
    XCTAssertEqualObjects([self digestOf:bar], base);

    bar.screenshotMode = YES;
    XCTAssertNotEqualObjects([self digestOf:bar], base, @"Screenshot mode draws traffic lights");
    bar.screenshotMode = NO;
    XCTAssertEqualObjects([self digestOf:bar], base);
}

#pragma mark - BMStatusStripView

- (void)testStatusStripDefaultsAndStateRendering {
    BMStatusStripView *strip = [[BMStatusStripView alloc] initWithFrame:NSMakeRect(0, 0, 1440, 28)];
    XCTAssertTrue(strip.isFlipped);
    XCTAssertEqualObjects(strip.clockText, @"14:32:08");
    XCTAssertTrue(strip.guidedHints);
    XCTAssertNil(strip.engine);
    BMTestHostViewSized(strip, NSMakeSize(1440, 28));
    NSBitmapImageRep *nilRep = BMTestRenderView(strip);
    XCTAssertTrue(BMTestBitmapHasVariation(nilRep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(nilRep), 8);
    NSString *nilDigest = BMTestBitmapDigest(nilRep);
    XCTAssertEqualObjects([self digestOf:strip], nilDigest);

    BMSimulationEngine *engine = BMTestEngineReady(@"SQ-01");
    XCTAssertGreaterThan(engine.hintMessage.length, 0);
    strip.engine = engine;
    NSString *readyDigest = [self digestOf:strip];
    XCTAssertNotEqualObjects(readyDigest, nilDigest, @"Nil engine and live engine differ");
    XCTAssertEqualObjects([self digestOf:strip], readyDigest);

    NSArray<NSNumber *> *states = @[
        @(BMMachineStateOff), @(BMMachineStateBoot), @(BMMachineStateIdle), @(BMMachineStateStandby),
        @(BMMachineStateHeating), @(BMMachineStateReady), @(BMMachineStateFirstBond), @(BMMachineStateLooping),
        @(BMMachineStateSecondBond), @(BMMachineStateStitchBond), @(BMMachineStateComplete), @(BMMachineStateFault),
        @(BMMachineStateEmergencyStop), @(BMMachineStateCooling), @(BMMachineStateMeasuring)
    ];
    XCTAssertEqual(states.count, 15);
    NSMutableSet<NSString *> *digests = [NSMutableSet set];
    for (NSNumber *n in states) {
        engine.state = (BMMachineState)n.integerValue;
        [digests addObject:[self digestOf:strip]];
    }
    XCTAssertEqual(digests.count, 15, @"Every machine state renders uniquely");
    engine.state = BMMachineStateReady;
    XCTAssertEqualObjects([self digestOf:strip], readyDigest);

    // E-stop overrides the state label and colour.
    engine.estop = YES;
    NSString *estopDigest = [self digestOf:strip];
    XCTAssertNotEqualObjects(estopDigest, readyDigest);
    engine.state = BMMachineStateFault;
    XCTAssertEqualObjects([self digestOf:strip], estopDigest, @"E-stop overrides any state");
    engine.estop = NO;
    engine.state = BMMachineStateReady;
    XCTAssertEqualObjects([self digestOf:strip], readyDigest);

    strip.clockText = @"23:59:59";
    XCTAssertNotEqualObjects([self digestOf:strip], readyDigest, @"Clock text updates");
    strip.clockText = @"14:32:08";
    XCTAssertEqualObjects([self digestOf:strip], readyDigest);

    strip.guidedHints = NO;
    XCTAssertNotEqualObjects([self digestOf:strip], readyDigest, @"Hiding guided hints changes the strip");
    strip.guidedHints = YES;
    XCTAssertEqualObjects([self digestOf:strip], readyDigest);

    CGFloat savedVac = engine.vacuumInHg;
    engine.vacuumInHg = 12.5;
    XCTAssertNotEqualObjects([self digestOf:strip], readyDigest, @"Vacuum reading updates");
    engine.vacuumInHg = savedVac;
    XCTAssertEqualObjects([self digestOf:strip], readyDigest);

    BOOL savedHeater = engine.heaterOn;
    CGFloat savedTemp = engine.stageTempActual;
    engine.stageTempActual = savedTemp + 42.0;
    XCTAssertNotEqualObjects([self digestOf:strip], readyDigest, @"Stage temperature updates");
    engine.stageTempActual = savedTemp;
    engine.heaterOn = !savedHeater;
    XCTAssertNotEqualObjects([self digestOf:strip], readyDigest, @"Heater state changes the temperature colour");
    engine.heaterOn = savedHeater;
    XCTAssertEqualObjects([self digestOf:strip], readyDigest);

    BMNet *net = engine.session.sample.nets.firstObject;
    net.closed = YES;
    XCTAssertNotEqualObjects([self digestOf:strip], readyDigest, @"Closed net count updates");
    net.closed = NO;
    XCTAssertEqualObjects([self digestOf:strip], readyDigest);

    XCTAssertEqualWithAccuracy(engine.session.recipe.wireDiameterUM, 25.0, 1e-9);
    engine.session.recipe.wireDiameterUM = 50.0;
    XCTAssertNotEqualObjects([self digestOf:strip], readyDigest, @"Wire diameter updates");
    engine.session.recipe.wireDiameterUM = 25.0;
    XCTAssertEqualObjects([self digestOf:strip], readyDigest);

    // Hint text changes alone update the strip.
    NSString *savedHint = engine.hintMessage;
    engine.hintMessage = @"Custom guided hint";
    XCTAssertNotEqualObjects([self digestOf:strip], readyDigest, @"Hint message updates");
    engine.hintMessage = savedHint;
    XCTAssertEqualObjects([self digestOf:strip], readyDigest);

    // Restoring nil engine returns to the initial render.
    strip.engine = nil;
    XCTAssertEqualObjects([self digestOf:strip], nilDigest);
}

#pragma mark - BMSidebarView

- (void)testSidebarDefaultsAndButtonStates {
    BMSidebarView *sidebar = [[BMSidebarView alloc] initWithFrame:NSMakeRect(0, 0, 248, 806)];
    XCTAssertTrue(sidebar.isFlipped);
    XCTAssertEqual(sidebar.samples.count, 7);
    XCTAssertEqualObjects(sidebar.samples.lastObject.identifier, @"FF-01");
    XCTAssertTrue(sidebar.samples.lastObject.freeform);
    XCTAssertEqual(sidebar.highlightedSampleIndex, 0);
    BMTestHostViewSized(sidebar, NSMakeSize(248, 806));
    [sidebar layoutSubtreeIfNeeded];

    BMPushButton *load = sidebar.loadButton;
    BMPushButton *session = sidebar.sessionButton;
    BMPushButton *demo = sidebar.demoButton;
    XCTAssertNotNil(load);
    XCTAssertNotNil(session);
    XCTAssertNotNil(demo);

    // Engine nil.
    XCTAssertNil(sidebar.engine);
    XCTAssertEqualObjects(load.title, @"Load Sample");
    XCTAssertFalse(load.enabled);
    XCTAssertEqual(load.style, BMPushButtonStylePrimary);
    XCTAssertTrue(NSEqualRects(load.frame, NSMakeRect(12, 704, 224, 38)));
    XCTAssertEqualObjects(session.title, @"New Session");
    XCTAssertTrue(session.enabled);
    XCTAssertEqual(session.style, BMPushButtonStyleGhost);
    XCTAssertTrue(NSEqualRects(session.frame, NSMakeRect(12, 748, 108, 30)));
    XCTAssertEqualObjects(demo.title, @"Demo Lot");
    XCTAssertTrue(demo.enabled);
    XCTAssertEqual(demo.style, BMPushButtonStyleGhost);
    XCTAssertTrue(NSEqualRects(demo.frame, NSMakeRect(128, 748, 108, 30)));

    // Unpowered session: loading stays disabled.
    BMSimulationEngine *unpowered = [[BMSimulationEngine alloc] initWithSession:
        [BMSampleLibrary newSessionWithSample:[BMSampleLibrary demoSample] recipe:[BMRecipeLibrary defaultRecipe]]];
    sidebar.engine = unpowered;
    XCTAssertFalse(load.enabled);
    XCTAssertEqualObjects(load.title, @"Load Sample");
    XCTAssertTrue(session.enabled);
    XCTAssertTrue(demo.enabled);

    // Powered, not loaded: Load Sample enabled.
    [unpowered powerKey];
    BMTestAdvance(unpowered, 1.3);
    XCTAssertTrue(unpowered.powerOn);
    XCTAssertFalse(unpowered.sampleLoaded);
    [sidebar refresh];
    XCTAssertTrue(load.enabled);
    XCTAssertEqualObjects(load.title, @"Load Sample");
    XCTAssertEqual(load.style, BMPushButtonStylePrimary);

    // E-stop blocks loading while unloaded.
    unpowered.estop = YES;
    [sidebar refresh];
    XCTAssertFalse(load.enabled);
    unpowered.estop = NO;
    [sidebar refresh];
    XCTAssertTrue(load.enabled);

    // Power off blocks loading.
    [unpowered powerKey];
    XCTAssertFalse(unpowered.powerOn);
    [sidebar refresh];
    XCTAssertFalse(load.enabled);

    // Loaded SQ-01.
    BMSimulationEngine *sq = BMTestEngineReady(@"SQ-01");
    sidebar.engine = sq;
    XCTAssertEqualObjects(load.title, @"Unload Sample");
    XCTAssertEqual(load.style, BMPushButtonStyleDark);
    XCTAssertTrue(load.enabled);
    XCTAssertEqual(sidebar.highlightedSampleIndex, 0);
    XCTAssertTrue(session.enabled);
    XCTAssertTrue(demo.enabled);

    // Bonding disables all three buttons.
    XCTAssertTrue([sq beginBond]);
    XCTAssertTrue(sq.bonding);
    [sidebar refresh];
    XCTAssertFalse(load.enabled);
    XCTAssertFalse(session.enabled);
    XCTAssertFalse(demo.enabled);
    [sq abortBond];
    [sidebar refresh];
    XCTAssertTrue(load.enabled);
    XCTAssertTrue(session.enabled);
    XCTAssertTrue(demo.enabled);

    // Loaded FF-01 highlights the seventh row.
    BMSimulationEngine *ff = BMTestEngineReady(@"FF-01");
    sidebar.engine = ff;
    XCTAssertEqual(sidebar.highlightedSampleIndex, 6);
    XCTAssertEqualObjects(load.title, @"Unload Sample");

    // An unloaded engine preserves the requested highlight.
    sidebar.engine = unpowered;
    sidebar.highlightedSampleIndex = 3;
    [sidebar refresh];
    XCTAssertEqual(sidebar.highlightedSampleIndex, 3);
}

- (void)testSidebarCallbacksAndHighlight {
    BMSidebarView *sidebar = [[BMSidebarView alloc] initWithFrame:NSMakeRect(0, 0, 248, 806)];
    BMTestHostViewSized(sidebar, NSMakeSize(248, 806));
    [sidebar layoutSubtreeIfNeeded];
    __block BMSample *requested = nil;
    __block NSInteger requests = 0;
    __block NSInteger unloads = 0, newSessions = 0, demos = 0;
    sidebar.onRequestSample = ^(BMSample *sample) { requested = sample; requests++; };
    sidebar.onUnloadSample = ^{ unloads++; };
    sidebar.onNewSession = ^{ newSessions++; };
    sidebar.onLoadDemo = ^{ demos++; };
    NSString *base = [self digestOf:sidebar];

    // Row clicks highlight and request each die.
    for (NSInteger i = 0; i < 7; i++) {
        NSRect row = NSMakeRect(12, 212 + i * 31, 224, 28);
        [sidebar mouseDown:BMFakeMouseInView(sidebar, NSMakePoint(NSMidX(row), NSMidY(row)), NSEventTypeLeftMouseDown, 1, 0)];
        XCTAssertEqual(requests, i + 1);
        XCTAssertTrue(requested == sidebar.samples[i]);
        XCTAssertEqual(sidebar.highlightedSampleIndex, i);
    }
    NSString *row6 = [self digestOf:sidebar];
    XCTAssertNotEqualObjects(row6, base, @"Highlighting a different die redraws the list");

    // Clicking outside the rows does nothing.
    [sidebar mouseDown:BMFakeMouseInView(sidebar, NSMakePoint(120, 100), NSEventTypeLeftMouseDown, 1, 0)];
    [sidebar mouseDown:BMFakeMouseInView(sidebar, NSMakePoint(120, 500), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(requests, 7);

    // Load button is disabled without an engine.
    BMVClickPushButton(sidebar.loadButton);
    XCTAssertEqual(requests, 7);

    // Powered but unloaded: Load Sample requests the highlighted die (FF-01, row 6).
    sidebar.engine = BMVEngineUnloadedPowered();
    [sidebar refresh];
    XCTAssertTrue(sidebar.loadButton.enabled);
    XCTAssertEqual(sidebar.highlightedSampleIndex, 6);
    BMVClickPushButton(sidebar.loadButton);
    XCTAssertEqual(requests, 8);
    XCTAssertTrue(requested == sidebar.samples[6]);
    XCTAssertEqual(unloads, 0);

    // Loaded: Load button becomes Unload Sample and fires onUnloadSample.
    sidebar.engine = BMTestEngineReady(@"SQ-01");
    XCTAssertEqual(sidebar.highlightedSampleIndex, 0);
    XCTAssertEqualObjects(sidebar.loadButton.title, @"Unload Sample");
    BMVClickPushButton(sidebar.loadButton);
    XCTAssertEqual(unloads, 1);
    XCTAssertEqual(requests, 8);

    // Session and demo buttons.
    BMVClickPushButton(sidebar.sessionButton);
    XCTAssertEqual(newSessions, 1);
    BMVClickPushButton(sidebar.demoButton);
    XCTAssertEqual(demos, 1);

    // Disabled buttons ignore clicks.
    BMSimulationEngine *sq = sidebar.engine;
    XCTAssertTrue([sq beginBond]);
    [sidebar refresh];
    XCTAssertFalse(sidebar.sessionButton.enabled);
    BMVClickPushButton(sidebar.sessionButton);
    BMVClickPushButton(sidebar.demoButton);
    XCTAssertEqual(newSessions, 1);
    XCTAssertEqual(demos, 1);
    [sq abortBond];

    // Nil callbacks are safe.
    sidebar.onRequestSample = nil;
    sidebar.onUnloadSample = nil;
    sidebar.onNewSession = nil;
    sidebar.onLoadDemo = nil;
    XCTAssertNoThrow([sidebar mouseDown:BMFakeMouseInView(sidebar, NSMakePoint(100, 226), NSEventTypeLeftMouseDown, 1, 0)]);
    [sidebar refresh];
    XCTAssertNoThrow(BMVClickPushButton(sidebar.loadButton));
    XCTAssertNoThrow(BMVClickPushButton(sidebar.sessionButton));
    XCTAssertNoThrow(BMVClickPushButton(sidebar.demoButton));
}

- (void)testSidebarRenderingReflectsState {
    BMSidebarView *sidebar = [[BMSidebarView alloc] initWithFrame:NSMakeRect(0, 0, 248, 806)];
    BMTestHostViewSized(sidebar, NSMakeSize(248, 806));
    NSBitmapImageRep *nilRep = BMTestRenderView(sidebar);
    XCTAssertTrue(BMTestBitmapHasVariation(nilRep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(nilRep), 12);
    NSString *nilDigest = BMTestBitmapDigest(nilRep);
    XCTAssertEqualObjects([self digestOf:sidebar], nilDigest);

    BMSimulationEngine *unpowered = [[BMSimulationEngine alloc] initWithSession:
        [BMSampleLibrary newSessionWithSample:[BMSampleLibrary demoSample] recipe:[BMRecipeLibrary defaultRecipe]]];
    sidebar.engine = unpowered;
    NSString *unpoweredDigest = [self digestOf:sidebar];
    XCTAssertNotEqualObjects(unpoweredDigest, nilDigest, @"Unpowered session changes the sidebar");

    BMSimulationEngine *sq = BMTestEngineReady(@"SQ-01");
    sidebar.engine = sq;
    NSString *sqDigest = [self digestOf:sidebar];
    XCTAssertNotEqualObjects(sqDigest, nilDigest);
    XCTAssertNotEqualObjects(sqDigest, unpoweredDigest);
    XCTAssertEqualObjects([self digestOf:sidebar], sqDigest, @"Deterministic re-render");

    sq.session.demo = YES;
    NSString *demoDigest = [self digestOf:sidebar];
    XCTAssertNotEqualObjects(demoDigest, sqDigest, @"Demo lot pill is drawn");
    sq.session.demo = NO;
    XCTAssertEqualObjects([self digestOf:sidebar], sqDigest);

    BMNet *first = sq.session.sample.nets.firstObject;
    first.closed = YES;
    XCTAssertNotEqualObjects([self digestOf:sidebar], sqDigest, @"Closed net count is drawn in the card and row");
    first.closed = NO;
    XCTAssertEqualObjects([self digestOf:sidebar], sqDigest);

    CGFloat spool = sq.spoolRemainingPct;
    sq.spoolRemainingPct = 6.0;
    XCTAssertNotEqualObjects([self digestOf:sidebar], sqDigest, @"Low spool percentage updates the bar");
    sq.spoolRemainingPct = spool;
    CGFloat life = sq.toolLifePct;
    sq.toolLifePct = 0.08;
    XCTAssertNotEqualObjects([self digestOf:sidebar], sqDigest, @"Low tool life updates the tool card");
    sq.toolLifePct = life;
    XCTAssertEqualObjects([self digestOf:sidebar], sqDigest);

    // Freeform chip.
    BMSimulationEngine *ff = BMTestEngineReady(@"FF-01");
    sidebar.engine = ff;
    NSString *ffDigest = [self digestOf:sidebar];
    XCTAssertNotEqualObjects(ffDigest, sqDigest);
    XCTAssertNotEqualObjects(ffDigest, nilDigest);
    XCTAssertEqualObjects([self digestOf:sidebar], ffDigest);

    XCTAssertTrue([ff addFreeformContactAtPointMM:CGPointMake(0.3, -0.4)]);
    [sidebar refresh];
    NSString *contactDigest = [self digestOf:sidebar];
    XCTAssertNotEqualObjects(contactDigest, ffDigest, @"Placed contact dot is drawn on the mini die");
    ff.session.sample.nets.firstObject.closed = YES;
    [sidebar refresh];
    XCTAssertNotEqualObjects([self digestOf:sidebar], contactDigest, @"Closed contact changes its dot colour");

    // Highlight change on an unloaded rail.
    sidebar.engine = nil;
    sidebar.highlightedSampleIndex = 0;
    XCTAssertEqualObjects([self digestOf:sidebar], nilDigest, @"Clearing the engine and highlight restores the initial rail");
    sidebar.highlightedSampleIndex = 4;
    XCTAssertNotEqualObjects([self digestOf:sidebar], nilDigest, @"Selected row highlight moves");
}

#pragma mark - BMRunLogView

- (void)testRunLogEmptyStateAndRows {
    BMRunLogView *log = [[BMRunLogView alloc] initWithFrame:NSMakeRect(0, 0, 796, 176)];
    XCTAssertTrue(log.isFlipped);
    XCTAssertEqual(log.entries.count, 0);
    XCTAssertEqual(log.hoverRow, -1);
    BMTestHostViewSized(log, NSMakeSize(796, 176));
    NSBitmapImageRep *emptyRep = BMTestRenderView(log);
    XCTAssertTrue(BMTestBitmapHasVariation(emptyRep));
    NSString *emptyDigest = BMTestBitmapDigest(emptyRep);
    XCTAssertEqualObjects([self digestOf:log], emptyDigest);
    XCTAssertEqual([log rowAtPoint:NSMakePoint(100, 39)], -1);
    XCTAssertEqual([log rowAtPoint:NSMakePoint(100, 10)], -1);

    // Info-only log fills up to six rows, newest first.
    BMSimulationEngine *engine = BMTestEngineReady(@"SQ-01");
    NSArray<BMLogEntry *> *logEntries = engine.session.log;
    XCTAssertGreaterThanOrEqual(logEntries.count, 2);
    log.engine = engine;
    NSUInteger expectedFill = MIN((NSUInteger)6, logEntries.count);
    XCTAssertEqual(log.entries.count, expectedFill);
    XCTAssertTrue(log.entries[0] == logEntries.lastObject);
    for (NSUInteger i = 1; i < log.entries.count; i++) {
        XCTAssertTrue(log.entries[i] == logEntries[logEntries.count - 1 - i]);
    }
    NSString *populated = [self digestOf:log];
    XCTAssertNotEqualObjects(populated, emptyDigest, @"Populated log differs from the empty state");
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(BMTestRenderView(log)), 12);
    XCTAssertEqualObjects([self digestOf:log], populated, @"Deterministic re-render");

    // Row hit-testing geometry: rows are drawn at y = 42 + 22 * row.
    XCTAssertEqual([log rowAtPoint:NSMakePoint(100, 41)], -1);
    XCTAssertEqual([log rowAtPoint:NSMakePoint(100, 42)], 0);
    XCTAssertEqual([log rowAtPoint:NSMakePoint(100, 43)], 0);
    XCTAssertEqual([log rowAtPoint:NSMakePoint(100, 53)], 0);
    XCTAssertEqual([log rowAtPoint:NSMakePoint(100, 63)], 0);
    XCTAssertEqual([log rowAtPoint:NSMakePoint(100, 64)], 1);
    XCTAssertEqual([log rowAtPoint:NSMakePoint(100, 74)], 1);
    XCTAssertEqual([log rowAtPoint:NSMakePoint(100, 42 + 22 * ((NSInteger)expectedFill - 1))], (NSInteger)expectedFill - 1);
    XCTAssertEqual([log rowAtPoint:NSMakePoint(100, 42 + 22 * (NSInteger)expectedFill)], -1);
    XCTAssertEqual([log rowAtPoint:NSMakePoint(100, -5)], -1);
}

- (void)testRunLogSelectionHoverAndCap {
    BMRunLogView *log = [[BMRunLogView alloc] initWithFrame:NSMakeRect(0, 0, 796, 176)];
    BMTestHostViewSized(log, NSMakeSize(796, 176));
    BMSimulationEngine *engine = BMTestEngineReady(@"SQ-01");
    log.engine = engine;
    XCTAssertEqual(log.entries.count, MIN((NSUInteger)6, engine.session.log.count));

    __block BMLogEntry *selected = nil;
    __block NSInteger selects = 0;
    log.onSelectEntry = ^(BMLogEntry *entry) { selected = entry; selects++; };

    [log mouseDown:BMFakeMouseInView(log, NSMakePoint(200, 52), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(selects, 1);
    XCTAssertTrue(selected == log.entries[0]);

    [log mouseDown:BMFakeMouseInView(log, NSMakePoint(200, 74), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(selects, 2);
    XCTAssertTrue(selected == log.entries[1]);

    // Header, the gap above the rows and out-of-range clicks are ignored.
    [log mouseDown:BMFakeMouseInView(log, NSMakePoint(200, 12), NSEventTypeLeftMouseDown, 1, 0)];
    [log mouseDown:BMFakeMouseInView(log, NSMakePoint(200, 39), NSEventTypeLeftMouseDown, 1, 0)];
    [log mouseDown:BMFakeMouseInView(log, NSMakePoint(200, 175), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(selects, 2);

    // Hover row 0 changes the render; leaving resets it.
    NSString *base = [self digestOf:log];
    [log mouseMoved:BMFakeMouseInView(log, NSMakePoint(200, 52), NSEventTypeMouseMoved, 0, 0)];
    XCTAssertEqual(log.hoverRow, 0);
    NSString *hovered = [self digestOf:log];
    XCTAssertNotEqualObjects(hovered, base, @"Hover highlight is drawn");
    [log mouseMoved:BMFakeMouseInView(log, NSMakePoint(200, 12), NSEventTypeMouseMoved, 0, 0)];
    XCTAssertEqual(log.hoverRow, -1);
    XCTAssertEqualObjects([self digestOf:log], base);
    [log mouseMoved:BMFakeMouseInView(log, NSMakePoint(200, 74), NSEventTypeMouseMoved, 0, 0)];
    XCTAssertEqual(log.hoverRow, 1);
    XCTAssertNotEqualObjects([self digestOf:log], base);
    [log mouseExited:BMFakeMouseInView(log, NSZeroPoint, NSEventTypeMouseExited, 0, 0)];
    XCTAssertEqual(log.hoverRow, -1);
    XCTAssertEqualObjects([self digestOf:log], base);

    // Nil callback safety.
    log.onSelectEntry = nil;
    XCTAssertNoThrow([log mouseDown:BMFakeMouseInView(log, NSMakePoint(200, 52), NSEventTypeLeftMouseDown, 1, 0)]);

    // Synthetic bond and fault rows: newest first, capped at seven.
    NSInteger existing = (NSInteger)engine.session.log.count;
    for (NSInteger i = 0; i < 9; i++) {
        BMLogEntry *e = [[BMLogEntry alloc] init];
        e.timestamp = [NSDate dateWithTimeIntervalSince1970:1700000000 + i * 60];
        e.kind = (i % 3 == 0) ? BMLogKindFault : BMLogKindBond;
        e.message = [NSString stringWithFormat:@"Synthetic row %ld", (long)i];
        e.netLabel = (i % 3 == 0) ? @"" : [NSString stringWithFormat:@"P%ld", (long)(i + 1)];
        e.gradeText = (i % 3 == 0) ? @"" : (i % 2 == 0 ? @"A · 95%" : @"B · 82%");
        e.strengthGF = (i % 3 == 0) ? 0 : 7.2 + i * 0.1;
        e.resistanceMOhm = (i % 3 == 0) ? 0 : 1.4;
        [engine.session.log addObject:e];
    }
    BMLogEntry *newest = engine.session.log.lastObject;
    [log refresh];
    XCTAssertEqual(log.entries.count, 7, @"Bond/fault rows cap at seven");
    XCTAssertTrue(log.entries[0] == newest);
    XCTAssertTrue(log.entries[1] == engine.session.log[existing + 7]);
    for (BMLogEntry *e in log.entries) {
        XCTAssertTrue(e.kind == BMLogKindBond || e.kind == BMLogKindFault);
    }
    NSString *capped = [self digestOf:log];
    XCTAssertNotEqualObjects(capped, base);
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(BMTestRenderView(log)), 12);

    // Row 6 is now clickable.
    __block NSInteger lastSelects = 0;
    __block BMLogEntry *lastSelected = nil;
    log.onSelectEntry = ^(BMLogEntry *entry) { lastSelects++; lastSelected = entry; };
    [log mouseDown:BMFakeMouseInView(log, NSMakePoint(200, 42 + 22 * 6 + 10), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(lastSelects, 1);
    XCTAssertTrue(lastSelected == log.entries[6]);
}

#pragma mark - BMMicroscopeView

- (void)testMicroscopeDefaultsRenderingAndPadClick {
    BMMicroscopeView *m = [[BMMicroscopeView alloc] initWithFrame:NSMakeRect(0, 0, 600, 400)];
    XCTAssertEqualWithAccuracy(m.zoom, 45.0, 1e-9);
    XCTAssertTrue(m.showHUD);
    XCTAssertEqualWithAccuracy(m.focus, 1.0, 1e-9);
    XCTAssertEqual(m.freeformTool, BMFreeformToolSelect);
    XCTAssertNil(m.onFreeformMessage);
    XCTAssertNil(m.onFreeformToolChange);
    BMTestHostViewSized(m, NSMakeSize(600, 400));

    NSBitmapImageRep *nilRep = BMTestRenderView(m);
    XCTAssertTrue(BMTestBitmapHasVariation(nilRep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(nilRep), 12);
    NSString *nilDigest = BMTestBitmapDigest(nilRep);
    XCTAssertEqualObjects([self digestOf:m], nilDigest, @"Deterministic without ticks");
    XCTAssertFalse([m isFreeformActive]);
    XCTAssertFalse([m toolbarVisible]);

    // Stage geometry.
    XCTAssertEqualWithAccuracy([m stageCenter].x, 300.0, 1e-9);
    XCTAssertEqualWithAccuracy([m stageCenter].y, 196.0, 1e-9);
    CGFloat baseScale = MIN((600.0 - 96.0) / 13.2, (400.0 - 104.0) / 9.2);
    XCTAssertEqualWithAccuracy([m scale], baseScale, 1e-6);
    NSPoint mmPoint = [m viewPointForMM:CGPointMake(1.25, -0.5)];
    CGPoint back = [m mmForViewPoint:mmPoint];
    XCTAssertEqualWithAccuracy(back.x, 1.25, 1e-6);
    XCTAssertEqualWithAccuracy(back.y, -0.5, 1e-6);

    // Live sample.
    BMSimulationEngine *sq = BMTestEngineReady(@"SQ-01");
    m.engine = sq;
    NSBitmapImageRep *sqRep = BMTestRenderView(m);
    XCTAssertTrue(BMTestBitmapHasVariation(sqRep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(sqRep), 24);
    NSString *sqDigest = BMTestBitmapDigest(sqRep);
    XCTAssertNotEqualObjects(sqDigest, nilDigest, @"Loaded die changes the microscope view");
    XCTAssertEqualObjects([self digestOf:m], sqDigest, @"Deterministic without ticks");

    // Clicking a pad selects its net.
    BMNet *target = sq.session.sample.nets[2];
    XCTAssertEqual(sq.selectedNetIndex, 0);
    NSRect padRect = [m rectForPad:target.chipPad];
    BMPad *hit = [m padAtViewPoint:NSMakePoint(NSMidX(padRect), NSMidY(padRect))];
    XCTAssertTrue(hit == target.chipPad, @"Pad hit-testing finds the chip pad");
    [m mouseDown:BMFakeMouseInView(m, NSMakePoint(NSMidX(padRect), NSMidY(padRect)), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(sq.selectedNetIndex, 2, @"Clicking a chip pad selects the net");
    XCTAssertNil([m padAtViewPoint:NSMakePoint(20, 380)]);
    NSString *selectedDigest = [self digestOf:m];
    XCTAssertNotEqualObjects(selectedDigest, sqDigest, @"Active net brackets move to the selected net");

    BMNet *lineNet = sq.session.sample.nets[4];
    NSRect lineRect = [m rectForPad:lineNet.linePad];
    BMPad *lineHit = [m padAtViewPoint:NSMakePoint(NSMidX(lineRect), NSMidY(lineRect))];
    XCTAssertTrue(lineHit == lineNet.linePad);
    [m mouseDown:BMFakeMouseInView(m, NSMakePoint(NSMidX(lineRect), NSMidY(lineRect)), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(sq.selectedNetIndex, 4, @"Clicking a line pad selects the net");

    // Back to net 0 for property comparisons.
    [sq selectNetAtIndex:0];
    NSString *resetDigest = [self digestOf:m];
    XCTAssertEqualObjects(resetDigest, sqDigest);

    m.showHUD = NO;
    XCTAssertNotEqualObjects([self digestOf:m], resetDigest, @"Hiding the HUD changes the render");
    m.showHUD = YES;
    XCTAssertEqualObjects([self digestOf:m], resetDigest);

    m.zoom = 70.0;
    NSString *zoomDigest = [self digestOf:m];
    XCTAssertNotEqualObjects(zoomDigest, resetDigest, @"Zoom changes the render");
    [m resetView];
    XCTAssertEqualWithAccuracy(m.zoom, 45.0, 1e-9);
    XCTAssertEqualWithAccuracy(m.panX, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(m.panY, 0.0, 1e-9);
    XCTAssertEqualObjects([self digestOf:m], resetDigest, @"Reset view restores the render");

    // Freeform chip shows the tool strip and renders differently.
    BMSimulationEngine *ff = BMTestEngineReady(@"FF-01");
    m.engine = ff;
    XCTAssertTrue([m isFreeformActive]);
    XCTAssertTrue([m toolbarVisible]);
    NSBitmapImageRep *ffRep = BMTestRenderView(m);
    XCTAssertTrue(BMTestBitmapHasVariation(ffRep));
    NSString *ffDigest = BMTestBitmapDigest(ffRep);
    XCTAssertNotEqualObjects(ffDigest, sqDigest);
    XCTAssertNotEqualObjects(ffDigest, nilDigest);
    XCTAssertEqualObjects([self digestOf:m], ffDigest, @"Deterministic without ticks");

    m.freeformTool = BMFreeformToolPlace;
    NSString *placeDigest = [self digestOf:m];
    XCTAssertNotEqualObjects(placeDigest, ffDigest, @"Active tool segment is highlighted");
    m.freeformTool = BMFreeformToolRemove;
    NSString *removeDigest = [self digestOf:m];
    XCTAssertNotEqualObjects(removeDigest, placeDigest);
    XCTAssertNotEqualObjects(removeDigest, ffDigest);
    m.freeformTool = BMFreeformToolSelect;
    XCTAssertEqualObjects([self digestOf:m], ffDigest);

    m.showHUD = NO;
    XCTAssertFalse([m toolbarVisible]);
    XCTAssertNotEqualObjects([self digestOf:m], ffDigest, @"Hiding the HUD hides the tool strip");
    m.showHUD = YES;
    XCTAssertEqualObjects([self digestOf:m], ffDigest);

    // Tick changes the pulse phase but the render stays deterministic for a fixed time value.
    [m tick:0.25];
    NSString *ticked = [self digestOf:m];
    XCTAssertEqualObjects([self digestOf:m], ticked);

    // Restoring nil engine returns to the initial render.
    m.engine = nil;
    XCTAssertFalse([m isFreeformActive]);
    XCTAssertFalse([m toolbarVisible]);
    XCTAssertEqualObjects([self digestOf:m], nilDigest);
}

#pragma mark - BMHelpWindowController

- (void)testHelpSingletonWindowAndTopics {
    (void)[NSApplication sharedApplication];
    BMHelpWindowController *help = [BMHelpWindowController sharedHelpController];
    XCTAssertNotNil(help);
    XCTAssertTrue(help == [BMHelpWindowController sharedHelpController], @"Help controller is a singleton");

    NSArray<NSString *> *expectedTitles = @[@"Quick Start", @"Bonder & Microscope", @"Freeform Practice", @"Machine Controls",
                                            @"Inspection & Rework", @"Cryostat & Experiment", @"Recipes & Limits", @"Keyboard Shortcuts"];
    XCTAssertEqualObjects([BMHelpWindowController topicTitles], expectedTitles);
    XCTAssertEqualObjects(help.topicTitles, expectedTitles);
    XCTAssertEqual(help.topicTitles.count, 8);
    XCTAssertEqual(help.selectedTopicIndex, 0);

    NSWindow *w = help.window;
    XCTAssertNotNil(w);
    XCTAssertEqualObjects(w.title, @"Bonding Machine Help");
    XCTAssertEqualObjects(w.appearance.name, NSAppearanceNameDarkAqua);
    XCTAssertFalse(w.releasedWhenClosed);
    XCTAssertTrue(NSEqualRects(w.contentView.bounds, NSMakeRect(0, 0, 860, 620)));
    XCTAssertTrue(NSEqualSizes(w.contentMinSize, NSMakeSize(680, 440)), @"contentMinSize is %@", NSStringFromSize(w.contentMinSize));
    XCTAssertTrue(NSEqualSizes(w.minSize, [w frameRectForContentRect:NSMakeRect(0, 0, 680, 440)].size), @"minSize is %@", NSStringFromSize(w.minSize));
    XCTAssertGreaterThanOrEqual(w.minSize.height, 440.0);
    XCTAssertEqualWithAccuracy(w.minSize.width, 680.0, 1e-9);

    XCTAssertNotNil(help.topicTable);
    XCTAssertNotNil(help.textView);
    XCTAssertNotNil(help.topicTitleLabel);
    XCTAssertNotNil(help.topicScroll);
    XCTAssertNotNil(help.textScroll);
    XCTAssertNotNil(help.subtitleLabel);
    XCTAssertTrue(help.subtitleLabel.stringValue.length > 0);
    XCTAssertTrue((id)help.topicTable.dataSource == (id)help);
    XCTAssertTrue((id)help.topicTable.delegate == (id)help);
    XCTAssertEqual([help numberOfRowsInTableView:help.topicTable], 8);
    XCTAssertEqual(help.topicTable.selectedRow, 0);
    XCTAssertFalse(help.textView.editable);
    XCTAssertTrue(help.textView.selectable);
    XCTAssertTrue(help.textView.richText);
    XCTAssertEqualObjects(help.topicTitleLabel.stringValue, @"Quick Start");
    XCTAssertGreaterThan(help.textView.string.length, 200);
    XCTAssertEqualObjects(help.topicTable.tableColumns.firstObject.identifier, @"topic");
    XCTAssertEqual(help.topicTable.tableColumns.count, 1);
    XCTAssertNil(help.topicTable.headerView);
    XCTAssertFalse(help.topicTable.allowsMultipleSelection);
    XCTAssertFalse(help.topicTable.allowsEmptySelection);
}

- (void)testHelpTopicSelectionClampingAndPlainText {
    (void)[NSApplication sharedApplication];
    BMHelpWindowController *help = [BMHelpWindowController sharedHelpController];

    [help selectTopic:2];
    XCTAssertEqual(help.selectedTopicIndex, 2);
    XCTAssertEqual(help.topicTable.selectedRow, 2);
    XCTAssertEqualObjects(help.topicTitleLabel.stringValue, @"Freeform Practice");
    XCTAssertTrue([help.textView.string containsString:@"FF-01"]);
    XCTAssertTrue([help.textView.string containsString:@"0.45 mm"]);
    XCTAssertFalse([help.textView.string containsString:@"**"]);
    XCTAssertFalse([help.textView.string containsString:@"## "]);
    NSString *plain2 = [help plainTextForTopic:2];
    XCTAssertTrue([plain2 containsString:@"FF-01"]);
    XCTAssertTrue([plain2 containsString:@"• "]);
    XCTAssertTrue([plain2 containsString:@"0.45 mm"]);
    XCTAssertFalse([plain2 containsString:@"**"]);
    XCTAssertFalse([plain2 containsString:@"`"]);

    // Out-of-range indices clamp.
    [help selectTopic:99];
    XCTAssertEqual(help.selectedTopicIndex, 7);
    XCTAssertEqual(help.topicTable.selectedRow, 7);
    XCTAssertEqualObjects(help.topicTitleLabel.stringValue, @"Keyboard Shortcuts");
    XCTAssertTrue([help.textView.string containsString:@"⌘?"]);

    [help selectTopic:-5];
    XCTAssertEqual(help.selectedTopicIndex, 0);
    XCTAssertEqual(help.topicTable.selectedRow, 0);
    XCTAssertEqualObjects(help.topicTitleLabel.stringValue, @"Quick Start");

    // Every topic has rich content and clean plain text.
    for (NSInteger i = 0; i < 8; i++) {
        NSString *md = [help markdownForTopic:i];
        NSString *plain = [help plainTextForTopic:i];
        XCTAssertGreaterThan(md.length, 200, @"Topic %ld markdown", (long)i);
        XCTAssertGreaterThan(plain.length, 150, @"Topic %ld plain text", (long)i);
        XCTAssertFalse([plain containsString:@"**"], @"Topic %ld strips bold markers", (long)i);
        XCTAssertFalse([plain containsString:@"`"], @"Topic %ld strips code markers", (long)i);
        for (NSString *line in [plain componentsSeparatedByString:@"\n"]) {
            XCTAssertFalse([line hasPrefix:@"#"], @"Topic %ld plain heading: %@", (long)i, line);
            XCTAssertFalse([line hasPrefix:@"- "], @"Topic %ld plain bullet: %@", (long)i, line);
            XCTAssertFalse([line hasPrefix:@"> "], @"Topic %ld plain note: %@", (long)i, line);
        }
    }
    XCTAssertEqualObjects([help markdownForTopic:-1], @"");
    XCTAssertEqualObjects([help markdownForTopic:8], @"");
    XCTAssertEqualObjects([help plainTextForTopic:99], @"");
    XCTAssertEqualObjects([help plainTextForTopic:-3], @"");

    // Selecting a row programmatically switches the topic through the table delegate.
    [help.window layoutIfNeeded];
    [help.topicTable selectRowIndexes:[NSIndexSet indexSetWithIndex:5] byExtendingSelection:NO];
    XCTAssertEqual(help.selectedTopicIndex, 5, @"Table selection updates the displayed topic");
    XCTAssertEqualObjects(help.topicTitleLabel.stringValue, @"Cryostat & Experiment");
    XCTAssertTrue([help.textView.string containsString:@"1550 nm"]);
    XCTAssertEqual(help.topicTable.selectedRow, 5);

    // Showing the window selects the requested topic.
    [BMHelpWindowController showHelpWindowSelectingTopic:3];
    XCTAssertEqual(help.selectedTopicIndex, 3);
    XCTAssertEqualObjects(help.topicTitleLabel.stringValue, @"Machine Controls");
    XCTAssertTrue(help.window.isVisible);
    [BMHelpWindowController showHelpWindow];
    XCTAssertEqual(help.selectedTopicIndex, 0);
    XCTAssertTrue(help.window.isVisible);
    [help.window close];
    XCTAssertFalse(help.window.isVisible);
}

- (void)testHelpTableCellsAndRowViews {
    (void)[NSApplication sharedApplication];
    BMHelpWindowController *help = [BMHelpWindowController sharedHelpController];
    NSTableView *table = help.topicTable;
    NSTableColumn *column = table.tableColumns.firstObject;

    [help selectTopic:3];
    for (NSInteger row = 0; row < 8; row++) {
        NSTableCellView *cell = (NSTableCellView *)[help tableView:table viewForTableColumn:column row:row];
        XCTAssertTrue([cell isKindOfClass:[NSTableCellView class]]);
        XCTAssertNotNil(cell.textField);
        XCTAssertEqualObjects(cell.textField.stringValue, help.topicTitles[(NSUInteger)row]);
        XCTAssertTrue(BMVColorsEqual(cell.textField.textColor, row == 3 ? [BMTheme amber] : [BMTheme text]), @"Row %ld text colour", (long)row);
        XCTAssertEqualWithAccuracy(cell.textField.font.pointSize, 12.5, 1e-9);
        XCTAssertEqual(BMVFontIsBold(cell.textField.font), row == 3, @"Selected row uses a semibold weight");
    }

    NSTableRowView *rowView = [help tableView:table rowViewForRow:0];
    XCTAssertTrue([rowView isKindOfClass:[NSTableRowView class]]);

    // Row views exist in the live table and follow the selection.
    [help.window setContentSize:NSMakeSize(860, 620)];
    [help.window.contentView layoutSubtreeIfNeeded];
    [table reloadData];
    for (NSInteger row = 0; row < 8; row++) {
        NSTableRowView *rv = [table rowViewAtRow:row makeIfNecessary:YES];
        XCTAssertNotNil(rv, @"Row view %ld exists", (long)row);
    }
    [help selectTopic:6];
    NSTableRowView *selectedRow = [table rowViewAtRow:6 makeIfNecessary:NO];
    NSTableRowView *otherRow = [table rowViewAtRow:0 makeIfNecessary:NO];
    XCTAssertNotNil(selectedRow);
    XCTAssertNotNil(otherRow);
    NSTextField *selectedField = nil, *otherField = nil;
    for (NSView *sub in selectedRow.subviews) if ([sub isKindOfClass:[NSTextField class]]) selectedField = (NSTextField *)sub;
    for (NSView *sub in otherRow.subviews) if ([sub isKindOfClass:[NSTextField class]]) otherField = (NSTextField *)sub;
    if (selectedField) XCTAssertTrue(BMVColorsEqual(selectedField.textColor, [BMTheme amber]), @"Selected row text is amber");
    if (otherField) XCTAssertTrue(BMVColorsEqual(otherField.textColor, [BMTheme text]), @"Unselected row text is the body colour");
    [help selectTopic:0];
}

- (void)testHelpMarkdownRendering {
    (void)[NSApplication sharedApplication];
    BMHelpWindowController *help = [BMHelpWindowController sharedHelpController];

    NSAttributedString *empty = [help attributedStringForMarkdown:@""];
    XCTAssertEqual(empty.length, 0);
    XCTAssertEqual([help attributedStringForMarkdown:nil].length, 0);

    NSString *md = @"# Title\n\n## Section\n\nPlain **bold** and `code` text.\n\n- Bullet **b** `c`\n\n> Note here\n\nunclosed ** and ` markers";
    NSAttributedString *attr = [help attributedStringForMarkdown:md];
    NSString *expected = @"Title\nSection\nPlain bold and code text.\n•\tBullet b c\nNote here\nunclosed ** and ` markers";
    XCTAssertEqualObjects(attr.string, expected);
    XCTAssertFalse([attr.string hasSuffix:@"\n"], @"Trailing newline is stripped");

    // Heading.
    NSRange titleRange = [attr.string rangeOfString:@"Title"];
    NSFont *titleFont = (NSFont *)[attr attribute:NSFontAttributeName atIndex:titleRange.location effectiveRange:NULL];
    XCTAssertEqualWithAccuracy(titleFont.pointSize, 23.0, 1e-9);
    XCTAssertTrue(BMVFontIsBold(titleFont));
    XCTAssertTrue(BMVColorsEqual((NSColor *)[attr attribute:NSForegroundColorAttributeName atIndex:titleRange.location effectiveRange:NULL], [BMTheme text]));

    // Section heading.
    NSRange sectionRange = [attr.string rangeOfString:@"Section"];
    NSFont *sectionFont = (NSFont *)[attr attribute:NSFontAttributeName atIndex:sectionRange.location effectiveRange:NULL];
    XCTAssertEqualWithAccuracy(sectionFont.pointSize, 12.5, 1e-9);
    XCTAssertTrue(BMVFontIsBold(sectionFont));
    XCTAssertTrue(BMVColorsEqual((NSColor *)[attr attribute:NSForegroundColorAttributeName atIndex:sectionRange.location effectiveRange:NULL], [BMTheme amber]));

    // Inline bold.
    NSRange boldRange = [attr.string rangeOfString:@"bold"];
    NSFont *boldFont = (NSFont *)[attr attribute:NSFontAttributeName atIndex:boldRange.location effectiveRange:NULL];
    XCTAssertTrue(BMVFontIsBold(boldFont));
    XCTAssertEqualWithAccuracy(boldFont.pointSize, 12.5, 1e-9);

    // Inline code.
    NSRange codeRange = [attr.string rangeOfString:@"code"];
    NSFont *codeFont = (NSFont *)[attr attribute:NSFontAttributeName atIndex:codeRange.location effectiveRange:NULL];
    XCTAssertTrue(codeFont.isFixedPitch);
    XCTAssertTrue(BMVColorsEqual((NSColor *)[attr attribute:NSForegroundColorAttributeName atIndex:codeRange.location effectiveRange:NULL], [BMTheme amber]));
    XCTAssertNotNil([attr attribute:NSBackgroundColorAttributeName atIndex:codeRange.location effectiveRange:NULL]);

    // Bullet glyph.
    NSRange bulletRange = [attr.string rangeOfString:@"•"];
    XCTAssertNotEqual(bulletRange.location, (NSUInteger)NSNotFound);
    XCTAssertTrue(BMVColorsEqual((NSColor *)[attr attribute:NSForegroundColorAttributeName atIndex:bulletRange.location effectiveRange:NULL], [BMTheme amber]));
    NSRange bulletBold = [attr.string rangeOfString:@"Bullet b c"];
    XCTAssertNotEqual(bulletBold.location, (NSUInteger)NSNotFound);
    NSFont *bulletBoldFont = (NSFont *)[attr attribute:NSFontAttributeName atIndex:bulletBold.location + 7 effectiveRange:NULL];
    XCTAssertTrue(BMVFontIsBold(bulletBoldFont), @"Bold inside a bullet is honoured");

    // Note block.
    NSRange noteRange = [attr.string rangeOfString:@"Note here"];
    XCTAssertTrue(BMVColorsEqual((NSColor *)[attr attribute:NSForegroundColorAttributeName atIndex:noteRange.location effectiveRange:NULL], [BMTheme textDim]));
    XCTAssertNotNil([attr attribute:NSBackgroundColorAttributeName atIndex:noteRange.location effectiveRange:NULL]);
    XCTAssertEqualWithAccuracy([(NSFont *)[attr attribute:NSFontAttributeName atIndex:noteRange.location effectiveRange:NULL] pointSize], 12.0, 1e-9);

    // Unclosed markers are left as literal text.
    NSRange unclosed = [attr.string rangeOfString:@"unclosed ** and ` markers"];
    XCTAssertNotEqual(unclosed.location, (NSUInteger)NSNotFound);

    // Every built-in topic renders to a rich attributed string.
    for (NSInteger i = 0; i < 8; i++) {
        NSAttributedString *rendered = [help attributedStringForMarkdown:[help markdownForTopic:i]];
        XCTAssertGreaterThan(rendered.length, 200, @"Topic %ld renders", (long)i);
        XCTAssertFalse([rendered.string containsString:@"**"], @"Topic %ld has no leftover bold markers", (long)i);
        XCTAssertFalse([rendered.string containsString:@"`"], @"Topic %ld has no leftover code markers", (long)i);
        XCTAssertFalse([[rendered string] hasSuffix:@"\n"]);
    }
}

- (void)testHelpWindowRendering {
    (void)[NSApplication sharedApplication];
    BMHelpWindowController *help = [BMHelpWindowController sharedHelpController];
    [help selectTopic:0];
    NSBitmapImageRep *rep0 = BMTestRenderWindowContent(help.window, NSMakeSize(860, 620));
    XCTAssertTrue(BMTestBitmapHasVariation(rep0));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(rep0), 12);
    NSString *d0 = BMTestBitmapDigest(rep0);

    NSString *d0again = BMTestBitmapDigest(BMTestRenderWindowContent(help.window, NSMakeSize(860, 620)));
    XCTAssertEqualObjects(d0, d0again, @"Help window renders deterministically");

    [help selectTopic:2];
    NSString *d2 = BMTestBitmapDigest(BMTestRenderWindowContent(help.window, NSMakeSize(860, 620)));
    XCTAssertNotEqualObjects(d2, d0, @"Switching topics redraws the help window");

    [help selectTopic:7];
    NSString *d7 = BMTestBitmapDigest(BMTestRenderWindowContent(help.window, NSMakeSize(860, 620)));
    XCTAssertNotEqualObjects(d7, d0);
    XCTAssertNotEqualObjects(d7, d2);
    [help selectTopic:0];
    [help.window close];
}

- (void)testHelpTopicsIncludeIllustrationsAndNumberedSteps {
    (void)[NSApplication sharedApplication];
    BMHelpWindowController *help = [BMHelpWindowController sharedHelpController];

    // Topic index → expected illustration base name.
    NSDictionary<NSNumber *, NSString *> *expectedImages = @{
        @0: @"help-quickstart", @1: @"help-bonder", @2: @"help-freeform", @3: @"help-machine",
        @4: @"help-inspection", @5: @"help-cryostat", @6: @"help-recipes"
    };
    for (NSNumber *key in expectedImages) {
        NSInteger idx = key.integerValue;
        NSString *expectedName = expectedImages[key];
        XCTAssertEqualObjects([help imageNameForTopic:idx], expectedName, @"Topic %ld illustration", (long)idx);
        NSString *caption = [help imageCaptionForTopic:idx];
        XCTAssertGreaterThan(caption.length, 12, @"Topic %ld has a descriptive caption", (long)idx);
        NSImage *image = [help imageForTopic:idx];
        XCTAssertNotNil(image, @"Topic %ld illustration %@ is bundled", (long)idx, expectedName);
        XCTAssertEqualWithAccuracy(image.size.width, 1170.0, 1e-9, @"Topic %ld illustration width", (long)idx);
        XCTAssertEqualWithAccuracy(image.size.height, 480.0, 1e-9, @"Topic %ld illustration height", (long)idx);

        NSArray<NSString *> *steps = [help stepsForTopic:idx];
        XCTAssertGreaterThanOrEqual(steps.count, 5u, @"Topic %ld has numbered step-by-step instructions", (long)idx);
        for (NSString *step in steps) {
            XCTAssertGreaterThan(step.length, 20, @"Topic %ld step text is substantive: %@", (long)idx, step);
            XCTAssertFalse([step containsString:@"**"], @"Step bold markers are stripped: %@", step);
        }
        NSString *plain = [help plainTextForTopic:idx];
        XCTAssertTrue([plain containsString:@"[Figure]"], @"Topic %ld plain text carries the figure caption", (long)idx);
        XCTAssertTrue([plain containsString:@"1. "], @"Topic %ld plain text keeps numbered steps", (long)idx);
        XCTAssertFalse([plain containsString:@"!["], @"Topic %ld plain text hides the image directive", (long)idx);
    }

    // Required topics carry the right subject matter and numbered guides.
    NSInteger bonder = 1, machine = 3, inspection = 4, cryostat = 5, recipes = 6;
    NSArray<NSString *> *bonderSteps = [help stepsForTopic:bonder];
    XCTAssertTrue([bonderSteps.firstObject containsString:@"Power the bonder"]);
    XCTAssertTrue([bonderSteps.lastObject containsString:@"inspect"]);
    NSArray<NSString *> *inspectionSteps = [help stepsForTopic:inspection];
    XCTAssertTrue([inspectionSteps.firstObject containsString:@"Read the yield"]);
    XCTAssertTrue([[inspectionSteps componentsJoinedByString:@" "] containsString:@"PULL TEST"]);
    NSArray<NSString *> *cryostatSteps = [help stepsForTopic:cryostat];
    XCTAssertTrue([cryostatSteps.firstObject containsString:@"superconducting die"]);
    XCTAssertTrue([[cryostatSteps componentsJoinedByString:@" "] containsString:@"RUN EXPERIMENT"]);
    NSArray<NSString *> *recipeSteps = [help stepsForTopic:recipes];
    XCTAssertTrue([recipeSteps.firstObject containsString:@"Select a recipe"]);
    XCTAssertTrue([[recipeSteps componentsJoinedByString:@" "] containsString:@"APPLY RECIPE"]);
    NSArray<NSString *> *machineSteps = [help stepsForTopic:machine];
    XCTAssertGreaterThanOrEqual(machineSteps.count, 5u);
    NSString *machinePlain = [help plainTextForTopic:machine];
    for (NSString *part in @[@"BOND HEAD", @"WEDGE TOOL", @"X–Y STAGE", @"WIRE SPOOL", @"TRANSDUCER", @"STEREO MICROSCOPE"]) {
        XCTAssertTrue([machinePlain containsString:part], @"Machine Controls explains %@", part);
    }
    XCTAssertTrue([machinePlain containsString:@"Focus"]);
    XCTAssertTrue([machinePlain containsString:@"live reading"]);

    // Keyboard Shortcuts stays a reference list: no illustration, no numbered steps.
    XCTAssertNil([help imageNameForTopic:7]);
    XCTAssertNil([help imageForTopic:7]);
    XCTAssertEqualObjects([help imageCaptionForTopic:7], @"");
    XCTAssertEqual([help stepsForTopic:7].count, 0u);

    // Out-of-range accessors are safe.
    XCTAssertNil([help imageNameForTopic:-1]);
    XCTAssertNil([help imageNameForTopic:99]);
    XCTAssertNil([help imageForTopic:99]);
    XCTAssertEqual([help stepsForTopic:-4].count, 0u);
    XCTAssertEqual([help stepsForTopic:99].count, 0u);
    XCTAssertNil([BMHelpWindowController helpImageNamed:@"does-not-exist"]);
    XCTAssertNotNil([BMHelpWindowController helpImageNamed:@"help-bonder"]);

    // Selecting each illustrated topic renders an attachment of the expected size.
    for (NSNumber *key in expectedImages) {
        NSInteger idx = key.integerValue;
        [help selectTopic:idx];
        NSAttributedString *rendered = help.textView.textStorage;
        NSRange attachRange = [rendered.string rangeOfString:@"\uFFFC"];
        XCTAssertNotEqual(attachRange.location, (NSUInteger)NSNotFound, @"Topic %ld renders an inline illustration", (long)idx);
        NSTextAttachment *attachment = [rendered attribute:NSAttachmentAttributeName atIndex:attachRange.location effectiveRange:NULL];
        XCTAssertTrue([attachment isKindOfClass:[NSTextAttachment class]]);
        id<NSTextAttachmentCell> cell = attachment.attachmentCell;
        XCTAssertNotNil(cell);
        NSSize cellSize = [cell cellSize];
        XCTAssertEqualWithAccuracy(cellSize.width, 585.0, 1e-9, @"Topic %ld illustration fills the text column", (long)idx);
        XCTAssertEqualWithAccuracy(cellSize.height, 240.0 + 30.0, 1e-9, @"Topic %ld illustration keeps 1170:480 aspect plus caption", (long)idx);
        // Heading, figure and step list all appear in reading order.
        NSString *text = rendered.string;
        NSRange heading = [text rangeOfString:help.topicTitles[(NSUInteger)idx]];
        XCTAssertNotEqual(heading.location, (NSUInteger)NSNotFound);
        XCTAssertLessThan(heading.location, attachRange.location, @"Illustration follows the title");
        NSRange firstStep = [text rangeOfString:@"1.\t"];
        XCTAssertNotEqual(firstStep.location, (NSUInteger)NSNotFound, @"Topic %ld renders a numbered step", (long)idx);
        XCTAssertLessThan(attachRange.location, firstStep.location, @"Steps follow the illustration");
    }
    [help selectTopic:0];
}

- (void)testHelpNumberedListAndImageEdgeCases {
    (void)[NSApplication sharedApplication];
    BMHelpWindowController *help = [BMHelpWindowController sharedHelpController];

    NSString *md = @"# Steps\n\n1. **First** step with `code`\n2. Second step\n12. Twelfth step\n- Not a step\n\n![A caption](help-machine.png)\n\n![Missing art](not-bundled.png)";
    NSAttributedString *attr = [help attributedStringForMarkdown:md];
    XCTAssertTrue([attr.string containsString:@"1.\tFirst step with code\n2.\tSecond step\n12.\tTwelfth step"]);
    XCTAssertTrue([attr.string containsString:@"•\tNot a step"]);
    XCTAssertTrue([attr.string containsString:@"\uFFFC"], @"Bundled image becomes an attachment");
    XCTAssertTrue([attr.string containsString:@"![Missing art](not-bundled.png)"], @"Unknown illustration stays as literal text");

    NSRange first = [attr.string rangeOfString:@"1.\t"];
    XCTAssertNotEqual(first.location, (NSUInteger)NSNotFound);
    NSFont *numberFont = (NSFont *)[attr attribute:NSFontAttributeName atIndex:first.location effectiveRange:NULL];
    XCTAssertTrue(numberFont.isFixedPitch, @"Step numbers use the monospaced display face");
    XCTAssertTrue(BMVColorsEqual((NSColor *)[attr attribute:NSForegroundColorAttributeName atIndex:first.location effectiveRange:NULL], [BMTheme amber]));
    NSRange stepBold = [attr.string rangeOfString:@"First step"];
    XCTAssertNotEqual(stepBold.location, (NSUInteger)NSNotFound);
    XCTAssertTrue(BMVFontIsBold((NSFont *)[attr attribute:NSFontAttributeName atIndex:stepBold.location effectiveRange:NULL]), @"Bold inside a numbered step is honoured");
    NSRange stepCode = [attr.string rangeOfString:@"code"];
    XCTAssertTrue(((NSFont *)[attr attribute:NSFontAttributeName atIndex:stepCode.location effectiveRange:NULL]).isFixedPitch);
    NSRange bullet = [attr.string rangeOfString:@"•"];
    XCTAssertTrue(BMVColorsEqual((NSColor *)[attr attribute:NSForegroundColorAttributeName atIndex:bullet.location effectiveRange:NULL], [BMTheme amber]), @"Bullets still work alongside numbered steps");

    NSRange attach = [attr.string rangeOfString:@"\uFFFC"];
    NSTextAttachment *attachment = [attr attribute:NSAttachmentAttributeName atIndex:attach.location effectiveRange:NULL];
    id<NSTextAttachmentCell> edgeCell = attachment.attachmentCell;
    NSSize size = [edgeCell cellSize];
    XCTAssertEqualWithAccuracy(size.width, 585.0, 1e-9);
    XCTAssertEqualWithAccuracy(size.height, 240.0 + 30.0, 1e-9);

    // Numbers without a space or with no body are ordinary text.
    NSAttributedString *plain = [help attributedStringForMarkdown:@"3.No space\n4. \n1) Paren"];
    XCTAssertEqualObjects(plain.string, @"3.No space\n4. \n1) Paren");
    XCTAssertFalse([plain.string containsString:@"\t"]);
}

- (void)testHelpRendersShortcutTables {
    (void)[NSApplication sharedApplication];
    BMHelpWindowController *help = [BMHelpWindowController sharedHelpController];

    // The Keyboard Shortcuts topic is authored as pipe tables.
    NSString *md = [help markdownForTopic:7];
    XCTAssertTrue([md containsString:@"| --- | --- |"], @"Shortcut sections use pipe tables");
    XCTAssertFalse([md containsString:@"- `Space`"], @"Old bullet list is gone");

    NSAttributedString *attr = [help attributedStringForMarkdown:
        @"| Key | Action |\n| --- | --- |\n| `⌘P` | Power key |\n| `⌘.` | Emergency stop |\n"];
    XCTAssertTrue([attr.string containsString:@"\t"], @"Columns are tab-aligned");
    XCTAssertFalse([attr.string containsString:@"|"], @"Pipes are stripped");
    XCTAssertFalse([attr.string containsString:@"---"], @"Separator rows are consumed");
    XCTAssertTrue([attr.string containsString:@"─"], @"A hairline rule follows the header");

    // Header row: bold amber. Body key cells keep the code-span styling.
    NSRange header = [attr.string rangeOfString:@"Key"];
    XCTAssertNotEqual(header.location, NSNotFound);
    XCTAssertTrue(BMVFontIsBold((NSFont *)[attr attribute:NSFontAttributeName atIndex:header.location effectiveRange:NULL]));
    XCTAssertTrue(BMVColorsEqual((NSColor *)[attr attribute:NSForegroundColorAttributeName atIndex:header.location effectiveRange:NULL], [BMTheme amber]));
    NSRange key = [attr.string rangeOfString:@"⌘P"];
    XCTAssertNotEqual(key.location, NSNotFound);
    XCTAssertTrue(((NSFont *)[attr attribute:NSFontAttributeName atIndex:key.location effectiveRange:NULL]).isFixedPitch,
                  @"Key cells render as monospaced code");

    // Plain text renders rows as "key — action" and drops pipes and separators.
    NSString *topicPlain = [help plainTextForTopic:7];
    XCTAssertTrue([topicPlain containsString:@"⌘? — Open this help window"]);
    XCTAssertTrue([topicPlain containsString:@"⌘⇧K — Clear fault"]);
    XCTAssertTrue([topicPlain containsString:@"Space — Hold to bond"]);
    XCTAssertFalse([topicPlain containsString:@"|"]);
    XCTAssertFalse([topicPlain containsString:@"---"]);

    // Selecting the topic keeps the shortcuts visible in the text view.
    [help selectTopic:7];
    XCTAssertTrue([help.textView.string containsString:@"⌘⇧K"]);
    XCTAssertFalse([help.textView.string containsString:@"| --- |"]);
    [help selectTopic:0];
}

- (void)testShortcutsWindowControllerTable {
    (void)[NSApplication sharedApplication];
    BMShortcutsWindowController *sc = [BMShortcutsWindowController sharedController];
    XCTAssertTrue(sc == [BMShortcutsWindowController sharedController], @"Shortcuts controller is a singleton");

    NSWindow *w = sc.window;
    XCTAssertNotNil(w);
    XCTAssertEqualObjects(w.title, @"Keyboard Shortcuts");
    XCTAssertFalse(w.releasedWhenClosed);
    XCTAssertEqualObjects(w.appearance.name, NSAppearanceNameDarkAqua);
    XCTAssertNotNil(sc.shortcutsTable);
    XCTAssertEqual(sc.shortcutsTable.tableColumns.count, 2u);
    XCTAssertEqualObjects(sc.shortcutsTable.tableColumns.firstObject.identifier, @"keys");

    // Six sections, every item carries a key and an action.
    XCTAssertEqual(sc.sections.count, 6u);
    NSArray<NSDictionary *> *rows = [sc rowsForDisplay];
    NSInteger sectionCount = 0, itemCount = 0;
    for (NSDictionary *row in rows) {
        if (row[@"section"]) {
            sectionCount++;
            XCTAssertGreaterThan([row[@"section"] length], 0u);
        } else {
            itemCount++;
            XCTAssertGreaterThan([row[@"keys"] length], 0u, @"Row %@ missing keys", row[@"action"]);
            XCTAssertGreaterThan([row[@"action"] length], 0u, @"Row %@ missing action", row[@"keys"]);
        }
    }
    XCTAssertEqual(sectionCount, 6);
    XCTAssertEqual(itemCount, 30);
    XCTAssertEqual([sc numberOfRowsInTableView:sc.shortcutsTable], (NSInteger)rows.count);

    // Section headers are not selectable; item rows are.
    XCTAssertFalse([sc tableView:sc.shortcutsTable shouldSelectRow:0]);
    XCTAssertTrue([sc tableView:sc.shortcutsTable shouldSelectRow:1]);

    // Cells render for both column types and section rows.
    NSTableColumn *keysCol = sc.shortcutsTable.tableColumns[0];
    NSView *keyCell = [sc tableView:sc.shortcutsTable viewForTableColumn:keysCol row:1];
    XCTAssertEqualObjects(((NSTableCellView *)keyCell).textField.stringValue, @"Space");
    XCTAssertTrue([keyCell.accessibilityIdentifier hasPrefix:@"shortcuts.keys."]);

    // The window renders without warnings and the Done button closes it.
    [BMShortcutsWindowController showShortcutsWindow];
    XCTAssertTrue(w.isVisible);
    NSBitmapImageRep *rep = BMTestRenderWindowContent(w, NSMakeSize(720, 560));
    XCTAssertTrue(BMTestBitmapHasVariation(rep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(rep), 8);
    [sc closeShortcuts:nil];
    XCTAssertFalse(w.isVisible);
}

- (void)testSimulationGuideWindowControllerTable {
    (void)[NSApplication sharedApplication];
    BMSimulationGuideWindowController *gc = [BMSimulationGuideWindowController sharedController];
    XCTAssertTrue(gc == [BMSimulationGuideWindowController sharedController], @"Guide controller is a singleton");

    NSWindow *w = gc.window;
    XCTAssertNotNil(w);
    XCTAssertEqualObjects(w.title, @"Simulation Guide");
    XCTAssertFalse(w.releasedWhenClosed);
    XCTAssertEqualObjects(w.appearance.name, NSAppearanceNameDarkAqua);
    XCTAssertNotNil(gc.guideTable);

    // Step / Action / What happens columns.
    XCTAssertEqual(gc.guideTable.tableColumns.count, 3u);
    XCTAssertEqualObjects(gc.guideTable.tableColumns[0].identifier, @"step");
    XCTAssertEqualObjects(gc.guideTable.tableColumns[1].identifier, @"action");
    XCTAssertEqualObjects(gc.guideTable.tableColumns[2].identifier, @"detail");

    // Six workflow rows, each with a step number, an action and a detail.
    XCTAssertEqual(gc.steps.count, 6u);
    NSArray<NSDictionary *> *rows = [gc rowsForDisplay];
    XCTAssertEqual(rows.count, 6u);
    for (NSInteger i = 0; i < (NSInteger)rows.count; i++) {
        NSDictionary *row = rows[(NSUInteger)i];
        XCTAssertEqual([row[@"step"] integerValue], i + 1, @"Row %ld has wrong step number", (long)i);
        XCTAssertGreaterThan([row[@"action"] length], 0u, @"Row %ld missing action", (long)i);
        XCTAssertGreaterThan([row[@"detail"] length], 0u, @"Row %ld missing detail", (long)i);
    }
    XCTAssertEqual([gc numberOfRowsInTableView:gc.guideTable], (NSInteger)rows.count);

    // Row heights cover the wrapped cell content.
    for (NSInteger i = 0; i < (NSInteger)rows.count; i++) {
        XCTAssertGreaterThanOrEqual([gc tableView:gc.guideTable heightOfRow:i], 36.0);
    }

    // Cells render for all three column types with accessibility ids.
    for (NSInteger i = 0; i < (NSInteger)rows.count; i++) {
        NSDictionary *row = rows[(NSUInteger)i];
        NSString *expectedStep = [NSString stringWithFormat:@"%@", row[@"step"]];

        NSTableColumn *stepCol = gc.guideTable.tableColumns[0];
        NSView *stepCell = [gc tableView:gc.guideTable viewForTableColumn:stepCol row:i];
        XCTAssertEqualObjects(((NSTableCellView *)stepCell).textField.stringValue, expectedStep);
        XCTAssertTrue([stepCell.accessibilityIdentifier hasPrefix:@"guide.step."]);

        NSTableColumn *actionCol = gc.guideTable.tableColumns[1];
        NSView *actionCell = [gc tableView:gc.guideTable viewForTableColumn:actionCol row:i];
        XCTAssertEqualObjects(((NSTableCellView *)actionCell).textField.stringValue, row[@"action"]);
        XCTAssertTrue([actionCell.accessibilityIdentifier hasPrefix:@"guide.action."]);

        NSTableColumn *detailCol = gc.guideTable.tableColumns[2];
        NSView *detailCell = [gc tableView:gc.guideTable viewForTableColumn:detailCol row:i];
        XCTAssertEqualObjects(((NSTableCellView *)detailCell).textField.stringValue, row[@"detail"]);
        XCTAssertTrue([detailCell.accessibilityIdentifier hasPrefix:@"guide.detail."]);
    }

    // The window renders without warnings and the Done button closes it.
    [BMSimulationGuideWindowController showGuideWindow];
    XCTAssertTrue(w.isVisible);
    NSBitmapImageRep *rep = BMTestRenderWindowContent(w, NSMakeSize(860, 560));
    XCTAssertTrue(BMTestBitmapHasVariation(rep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(rep), 8);
    [gc closeGuide:nil];
    XCTAssertFalse(w.isVisible);
}

#pragma mark - BMAboutPanelController and BMPreferencesWindowController

- (void)testAboutPanelContentAndClose {
    (void)[NSApplication sharedApplication];
    [BMAboutPanelController showAboutPanel];
    NSWindow *win = nil;
    for (NSWindow *w in NSApp.windows) if ([w.title isEqualToString:@"About Bonding Machine"]) win = w;
    XCTAssertNotNil(win);
    XCTAssertTrue(win.isVisible);
    XCTAssertFalse(win.releasedWhenClosed);
    XCTAssertEqualObjects(win.appearance.name, NSAppearanceNameDarkAqua);
    BMAboutPanelController *vc = (BMAboutPanelController *)win.contentViewController;
    XCTAssertTrue([vc isKindOfClass:[BMAboutPanelController class]]);
    XCTAssertEqualObjects(vc.titleLabel.stringValue, @"Bonding Machine");
    XCTAssertTrue([vc.versionLabel.stringValue containsString:@"Version 1.0"]);
    XCTAssertNotNil(vc.bodyLabel);
    XCTAssertGreaterThan(vc.bodyLabel.stringValue.length, 80);
    XCTAssertTrue([vc.fineLabel.stringValue containsString:@"Simulation only"]);
    XCTAssertNotNil(vc.iconView);
    XCTAssertNotNil(vc.iconView.image, @"About panel shows the application icon");
    XCTAssertTrue(vc.iconView.image == NSApp.applicationIconImage, @"Icon comes from NSApp.applicationIconImage");
    XCTAssertEqual(vc.iconView.imageScaling, NSImageScaleProportionallyUpOrDown);

    NSBitmapImageRep *rep = BMTestRenderWindowContent(win, NSMakeSize(420, 320));
    XCTAssertTrue(BMTestBitmapHasVariation(rep));
    XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(rep), 8);

    NSButton *close = BMVFindButton(win.contentView, @"Close");
    XCTAssertNotNil(close);
    XCTAssertTrue(close.target == vc);
    XCTAssertEqualObjects(NSStringFromSelector(close.action), @"closeAbout:");
    [NSApp sendAction:close.action to:close.target from:close];
    XCTAssertFalse(win.isVisible);
}

- (void)testPreferencesWindowTogglesResetAndClose {
    (void)[NSApplication sharedApplication];
    BMTestStateSnapshot *snap = BMTestSnapshotState();
    @try {
        BMStore *store = [BMStore shared];
        [store resetPreferences];
        XCTAssertTrue(store.guidedHints);
        XCTAssertFalse(store.reducedMotion);
        XCTAssertTrue(store.soundEnabled);
        XCTAssertFalse(store.imperialUnits);

        [BMPreferencesWindowController showPreferences];
        NSWindow *win = nil;
        for (NSWindow *w in NSApp.windows) if ([w.title isEqualToString:@"Preferences"]) win = w;
        XCTAssertNotNil(win);
        XCTAssertTrue(win.isVisible);
        XCTAssertFalse(win.releasedWhenClosed);
        XCTAssertEqualObjects(win.appearance.name, NSAppearanceNameDarkAqua);
        BMPreferencesWindowController *vc = (BMPreferencesWindowController *)win.contentViewController;
        XCTAssertTrue([vc isKindOfClass:[BMPreferencesWindowController class]]);

        NSButton *guided = vc.guidedHintsCheck;
        NSButton *motion = vc.reducedMotionCheck;
        NSButton *sound = vc.soundCheck;
        NSButton *units = vc.unitsCheck;
        XCTAssertNotNil(guided);
        XCTAssertNotNil(motion);
        XCTAssertNotNil(sound);
        XCTAssertNotNil(units);
        XCTAssertNotNil(vc.noteLabel);
        XCTAssertGreaterThan(vc.noteLabel.stringValue.length, 10);
        XCTAssertEqual(guided.state, NSControlStateValueOn);
        XCTAssertEqual(motion.state, NSControlStateValueOff);
        XCTAssertEqual(sound.state, NSControlStateValueOn);
        XCTAssertEqual(units.state, NSControlStateValueOff);
        XCTAssertTrue(guided.target == vc);
        XCTAssertTrue(motion.target == vc);
        XCTAssertTrue(sound.target == vc);
        XCTAssertTrue(units.target == vc);

        // Each checkbox writes through to the store.
        BMVToggleCheck(guided);
        XCTAssertFalse(store.guidedHints);
        BMVToggleCheck(motion);
        XCTAssertTrue(store.reducedMotion);
        BMVToggleCheck(sound);
        XCTAssertFalse(store.soundEnabled);
        BMVToggleCheck(units);
        XCTAssertTrue(store.imperialUnits);

        // refreshFromStore mirrors values changed elsewhere.
        store.guidedHints = YES;
        store.reducedMotion = NO;
        store.soundEnabled = NO;
        store.imperialUnits = YES;
        [vc refreshFromStore];
        XCTAssertEqual(guided.state, NSControlStateValueOn);
        XCTAssertEqual(motion.state, NSControlStateValueOff);
        XCTAssertEqual(sound.state, NSControlStateValueOff);
        XCTAssertEqual(units.state, NSControlStateValueOn);

        // Reopening refreshes the checkboxes from the store.
        store.guidedHints = NO;
        store.soundEnabled = YES;
        [BMPreferencesWindowController showPreferences];
        XCTAssertEqual(guided.state, NSControlStateValueOff);
        XCTAssertEqual(sound.state, NSControlStateValueOn);

        NSBitmapImageRep *rep = BMTestRenderWindowContent(win, NSMakeSize(460, 336));
        XCTAssertTrue(BMTestBitmapHasVariation(rep));
        XCTAssertGreaterThanOrEqual(BMTestBitmapColorCount(rep), 8);

        // Reset restores defaults and updates the checkboxes.
        NSButton *reset = BMVFindButton(win.contentView, @"Reset");
        XCTAssertNotNil(reset);
        XCTAssertTrue(reset.target == vc);
        XCTAssertEqualObjects(NSStringFromSelector(reset.action), @"resetPreferences:");
        [NSApp sendAction:reset.action to:reset.target from:reset];
        XCTAssertTrue(store.guidedHints);
        XCTAssertFalse(store.reducedMotion);
        XCTAssertTrue(store.soundEnabled);
        XCTAssertFalse(store.imperialUnits);
        XCTAssertEqual(guided.state, NSControlStateValueOn);
        XCTAssertEqual(motion.state, NSControlStateValueOff);
        XCTAssertEqual(sound.state, NSControlStateValueOn);
        XCTAssertEqual(units.state, NSControlStateValueOff);

        // Done closes the window.
        NSButton *done = BMVFindButton(win.contentView, @"Done");
        XCTAssertNotNil(done);
        XCTAssertTrue(done.target == vc);
        XCTAssertEqualObjects(NSStringFromSelector(done.action), @"closePreferences:");
        XCTAssertEqualObjects(done.keyEquivalent, @"\r");
        [NSApp sendAction:done.action to:done.target from:done];
        XCTAssertFalse(win.isVisible);
    } @finally {
        BMTestRestoreState(snap);
    }
}

@end
