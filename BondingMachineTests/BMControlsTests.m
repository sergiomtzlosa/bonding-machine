#import <XCTest/XCTest.h>
#import "BMTestSupport.h"
#import "BMControls.h"
#import "BMToastView.h"
#import "BMTheme.h"

@interface BMControlsTests : XCTestCase
@end

@implementation BMControlsTests

#pragma mark - Helpers

- (NSString *)digestOf:(NSView *)view {
    return BMTestBitmapDigest(BMTestRenderView(view));
}

#pragma mark - BMLEDDisplay

- (void)testLEDDisplayPropertiesAndRendering {
    BMLEDDisplay *led = [[BMLEDDisplay alloc] initWithDigits:4 unit:@"W" accent:[BMTheme cyan]];
    XCTAssertEqualObjects(led.text, @"0");
    XCTAssertEqualObjects(led.unit, @"W");
    XCTAssertEqual(led.digitCount, 4);
    XCTAssertTrue(led.enabled);
    XCTAssertTrue(led.accent == [BMTheme cyan]);
    XCTAssertTrue(led.translatesAutoresizingMaskIntoConstraints);

    NSSize size = led.intrinsicContentSize;
    XCTAssertEqualWithAccuracy(size.height, 34.0, 1e-9);
    CGFloat unitW = [@"W" sizeWithAttributes:@{NSFontAttributeName: [BMTheme labelFont:9]}].width;
    XCTAssertEqualWithAccuracy(size.width, 18.0 + 4 * 13.0 + 8.0 + unitW + 8.0, 1e-6);

    // Changing the unit invalidates the intrinsic size.
    led.unit = @"mW";
    NSSize size2 = led.intrinsicContentSize;
    CGFloat unitW2 = [@"mW" sizeWithAttributes:@{NSFontAttributeName: [BMTheme labelFont:9]}].width;
    XCTAssertEqualWithAccuracy(size2.width, 18.0 + 4 * 13.0 + 8.0 + unitW2 + 8.0, 1e-6);
    XCTAssertGreaterThan(size2.width, size.width);

    // nil values fall back to safe defaults.
    led.unit = nil;
    XCTAssertEqualObjects(led.unit, @"");
    led.accent = nil;
    XCTAssertTrue(led.accent == [BMTheme amber]);
    led.text = nil;
    XCTAssertEqualObjects(led.text, @"");

    // Rendering reflects text, enabled state and accent.
    led.accent = [BMTheme cyan];
    led.frame = NSMakeRect(0, 0, 90, 34);
    led.text = @"12.5";
    XCTAssertEqualObjects(led.text, @"12.5");
    NSBitmapImageRep *repA = BMTestRenderView(led);
    XCTAssertTrue(BMTestBitmapHasVariation(repA));
    NSString *a = BMTestBitmapDigest(repA);

    led.text = @"0.0";
    NSString *b = [self digestOf:led];
    XCTAssertNotEqualObjects(a, b, @"Changing the digits changes the render");

    led.text = @"12.5";
    XCTAssertEqualObjects([self digestOf:led], a, @"Rendering is deterministic");

    led.enabled = NO;
    NSString *disabled = [self digestOf:led];
    XCTAssertNotEqualObjects(a, disabled, @"Disabled display dims the segments");
    led.enabled = YES;

    led.accent = [BMTheme red];
    XCTAssertNotEqualObjects(a, [self digestOf:led], @"Accent colour changes the lit segments");
    led.accent = [BMTheme cyan];

    // Every supported glyph draws without crashing.
    led.text = @"-8.8.8 ";
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(led)));
    led.text = @"ABCDEF";
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(led)));
    led.unit = @"kHz";
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(led)));
}

#pragma mark - BMKnob

- (void)testKnobSnapClampAndNotify {
    BMKnob *knob = [[BMKnob alloc] initWithFrame:NSMakeRect(0, 0, 56, 56)];
    XCTAssertEqualWithAccuracy(knob.minValue, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(knob.maxValue, 1.0, 1e-9);
    XCTAssertEqualWithAccuracy(knob.step, 0.01, 1e-9);
    XCTAssertEqualWithAccuracy(knob.value, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(knob.defaultValue, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(knob.fineStep, 0.001, 1e-9);
    XCTAssertTrue(knob.enabled);
    XCTAssertFalse(knob.tracking);
    XCTAssertTrue(knob.accent == [BMTheme amber]);
    XCTAssertEqualObjects([knob accessibilityRole], NSAccessibilitySliderRole);
    XCTAssertTrue(knob.translatesAutoresizingMaskIntoConstraints);
    XCTAssertTrue(knob.acceptsFirstResponder);
    NSSize intrinsic = knob.intrinsicContentSize;
    XCTAssertEqualWithAccuracy(intrinsic.width, 56.0, 1e-9);
    XCTAssertEqualWithAccuracy(intrinsic.height, 56.0, 1e-9);

    // Configure a power knob: 0–2 W in 0.05 W steps.
    knob.minValue = 0.0;
    knob.maxValue = 2.0;
    knob.step = 0.05;
    knob.defaultValue = 0.6;
    knob.accent = nil;
    XCTAssertTrue(knob.accent == [BMTheme amber], @"nil accent falls back to amber");
    knob.accent = [BMTheme cyan];

    NSMutableArray<NSNumber *> *seen = [NSMutableArray array];
    knob.onChange = ^(CGFloat value) {
        [seen addObject:@(value)];
    };

    // Snapping and clamping.
    [knob setValue:0.53 notify:NO];
    XCTAssertEqualWithAccuracy(knob.value, 0.55, 1e-9);
    [knob setValue:-3.0 notify:NO];
    XCTAssertEqualWithAccuracy(knob.value, 0.0, 1e-9);
    [knob setValue:9.0 notify:NO];
    XCTAssertEqualWithAccuracy(knob.value, 2.0, 1e-9);
    [knob setValue:1.024 notify:NO];
    XCTAssertEqualWithAccuracy(knob.value, 1.0, 1e-9);
    XCTAssertEqual(seen.count, 0u, @"notify:NO never calls onChange");
    XCTAssertEqualObjects([knob accessibilityValue], @(1.0));

    // notify:YES fires only when the snapped value changes.
    [knob setValue:1.01 notify:YES];
    XCTAssertEqual(seen.count, 0u, @"Same snapped value does not notify");
    [knob setValue:1.3 notify:YES];
    XCTAssertEqual(seen.count, 1u);
    XCTAssertEqualWithAccuracy(seen.lastObject.doubleValue, 1.3, 1e-9);
    [knob setValue:1.3 notify:YES];
    XCTAssertEqual(seen.count, 1u);
    [knob setValue:0.2 notify:YES];
    XCTAssertEqual(seen.count, 2u);
    XCTAssertEqualWithAccuracy(seen.lastObject.doubleValue, 0.2, 1e-9);

    // The plain setter never notifies.
    knob.value = 1.0;
    XCTAssertEqualWithAccuracy(knob.value, 1.0, 1e-9);
    XCTAssertEqual(seen.count, 2u);

    // A step of zero only clamps.
    knob.step = 0.0;
    [knob setValue:0.537 notify:NO];
    XCTAssertEqualWithAccuracy(knob.value, 0.537, 1e-9);
    [knob setValue:4.0 notify:NO];
    XCTAssertEqualWithAccuracy(knob.value, 2.0, 1e-9);
}

- (void)testKnobDragSensitivityAndDoubleClickReset {
    BMKnob *knob = [[BMKnob alloc] initWithFrame:NSMakeRect(0, 0, 56, 56)];
    BMTestHostView(knob);
    knob.minValue = 0.0; knob.maxValue = 2.0; knob.step = 0.01; knob.defaultValue = 0.5;
    [knob setValue:1.0 notify:NO];

    NSMutableArray<NSNumber *> *seen = [NSMutableArray array];
    knob.onChange = ^(CGFloat value) { [seen addObject:@(value)]; };

    // Small-range knob: 0.008 per pixel.
    NSPoint down = NSMakePoint(28, 28);
    [knob mouseDown:BMFakeMouseInView(knob, down, NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertTrue(knob.tracking);
    XCTAssertEqual(seen.count, 0u);
    [knob mouseDragged:BMFakeMouseInView(knob, NSMakePoint(28, 48), NSEventTypeLeftMouseDragged, 1, 0)];
    XCTAssertEqualWithAccuracy(knob.value, 1.16, 1e-9);
    XCTAssertEqual(seen.count, 1u);
    XCTAssertEqualWithAccuracy(seen.lastObject.doubleValue, 1.16, 1e-9);

    // Shift slows the drag by 0.18×.
    [knob mouseDragged:BMFakeMouseInView(knob, NSMakePoint(28, 48), NSEventTypeLeftMouseDragged, 1, NSEventModifierFlagShift)];
    XCTAssertEqualWithAccuracy(knob.value, 1.03, 1e-9, @"Shift drag is 0.0288, snapped to the 0.01 step");
    // Dragging back below the start clamps at the minimum.
    [knob mouseDragged:BMFakeMouseInView(knob, NSMakePoint(28, -500), NSEventTypeLeftMouseDragged, 1, 0)];
    XCTAssertEqualWithAccuracy(knob.value, 0.0, 1e-9);
    [knob mouseUp:BMFakeMouseInView(knob, NSMakePoint(28, -500), NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertFalse(knob.tracking);
    // Dragging after mouseUp is ignored.
    CGFloat before = knob.value;
    [knob mouseDragged:BMFakeMouseInView(knob, NSMakePoint(28, 100), NSEventTypeLeftMouseDragged, 1, 0)];
    XCTAssertEqualWithAccuracy(knob.value, before, 1e-9);

    // Double-click resets to the default value.
    [knob mouseDown:BMFakeMouseInView(knob, down, NSEventTypeLeftMouseDown, 2, 0)];
    XCTAssertEqualWithAccuracy(knob.value, 0.5, 1e-9);
    XCTAssertFalse(knob.tracking, @"Double-click does not start a drag");
    XCTAssertEqualWithAccuracy(seen.lastObject.doubleValue, 0.5, 1e-9);

    // Large-range knob (temperature): 0.75 per pixel.
    knob.minValue = 0.0; knob.maxValue = 250.0; knob.step = 1.0;
    [knob setValue:100.0 notify:NO];
    [knob mouseDown:BMFakeMouseInView(knob, down, NSEventTypeLeftMouseDown, 1, 0)];
    [knob mouseDragged:BMFakeMouseInView(knob, NSMakePoint(28, 48), NSEventTypeLeftMouseDragged, 1, 0)];
    XCTAssertEqualWithAccuracy(knob.value, 115.0, 1e-9);
    [knob mouseDragged:BMFakeMouseInView(knob, NSMakePoint(28, 48), NSEventTypeLeftMouseDragged, 1, NSEventModifierFlagShift)];
    XCTAssertEqualWithAccuracy(knob.value, 103.0, 1e-9, @"Shift drag is 2.7, snapped to the 1.0 step");
    [knob mouseDragged:BMFakeMouseInView(knob, NSMakePoint(28, 900), NSEventTypeLeftMouseDragged, 1, 0)];
    XCTAssertEqualWithAccuracy(knob.value, 250.0, 1e-9, @"Clamped at max");
    [knob mouseUp:BMFakeMouseInView(knob, NSMakePoint(28, 900), NSEventTypeLeftMouseUp, 1, 0)];

    // Disabled knobs ignore all input.
    knob.enabled = NO;
    NSUInteger count = seen.count;
    [knob mouseDown:BMFakeMouseInView(knob, down, NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertFalse(knob.tracking);
    [knob mouseDown:BMFakeMouseInView(knob, down, NSEventTypeLeftMouseDown, 2, 0)];
    XCTAssertEqualWithAccuracy(knob.value, 250.0, 1e-9);
    [knob scrollWheel:BMFakeScroll(-1, NO, 0)];
    [knob keyDown:BMFakeKey([NSString stringWithFormat:@"%C", (unichar)NSLeftArrowFunctionKey], 123, 0, NO)];
    XCTAssertEqualWithAccuracy(knob.value, 250.0, 1e-9);
    XCTAssertEqual(seen.count, count);
}

- (void)testKnobScrollKeyboardAndRendering {
    BMKnob *knob = [[BMKnob alloc] initWithFrame:NSMakeRect(0, 0, 56, 56)];
    BMTestHostView(knob);
    knob.minValue = 0.0; knob.maxValue = 2.0; knob.step = 0.05;
    [knob setValue:1.0 notify:NO];
    NSMutableArray<NSNumber *> *seen = [NSMutableArray array];
    knob.onChange = ^(CGFloat value) { [seen addObject:@(value)]; };

    // Scroll: amount = max(step*2, range*1%) = 0.1.
    [knob scrollWheel:BMFakeScroll(1.0, NO, 0)];
    XCTAssertEqualWithAccuracy(knob.value, 1.1, 1e-9);
    [knob scrollWheel:BMFakeScroll(-1.0, NO, 0)];
    XCTAssertEqualWithAccuracy(knob.value, 1.0, 1e-9);
    // Shift scroll uses one step.
    [knob scrollWheel:BMFakeScroll(1.0, NO, NSEventModifierFlagShift)];
    XCTAssertEqualWithAccuracy(knob.value, 1.05, 1e-9);
    [knob scrollWheel:BMFakeScroll(-1.0, NO, NSEventModifierFlagShift)];
    XCTAssertEqualWithAccuracy(knob.value, 1.0, 1e-9);
    // Precise deltas are scaled by 0.18; direction still follows the sign.
    [knob scrollWheel:BMFakeScroll(10.0, YES, 0)];
    XCTAssertEqualWithAccuracy(knob.value, 1.1, 1e-9);
    [knob scrollWheel:BMFakeScroll(-10.0, YES, 0)];
    XCTAssertEqualWithAccuracy(knob.value, 1.0, 1e-9);
    XCTAssertEqual(seen.count, 6u);
    // Scrolling past the maximum clamps and does not fire another change.
    [knob setValue:2.0 notify:NO];
    NSUInteger before = seen.count;
    [knob scrollWheel:BMFakeScroll(1.0, NO, 0)];
    XCTAssertEqualWithAccuracy(knob.value, 2.0, 1e-9);
    XCTAssertEqual(seen.count, before);

    // Keyboard arrows: amount = max(step, range*1%) = 0.05.
    [knob setValue:1.0 notify:NO];
    NSString *right = [NSString stringWithFormat:@"%C", (unichar)NSRightArrowFunctionKey];
    NSString *up = [NSString stringWithFormat:@"%C", (unichar)NSUpArrowFunctionKey];
    NSString *left = [NSString stringWithFormat:@"%C", (unichar)NSLeftArrowFunctionKey];
    NSString *down = [NSString stringWithFormat:@"%C", (unichar)NSDownArrowFunctionKey];
    [knob keyDown:BMFakeKey(right, 124, 0, NO)];
    XCTAssertEqualWithAccuracy(knob.value, 1.05, 1e-9);
    [knob keyDown:BMFakeKey(up, 126, 0, NO)];
    XCTAssertEqualWithAccuracy(knob.value, 1.10, 1e-9);
    [knob keyDown:BMFakeKey(left, 123, 0, NO)];
    XCTAssertEqualWithAccuracy(knob.value, 1.05, 1e-9);
    [knob keyDown:BMFakeKey(down, 125, 0, NO)];
    XCTAssertEqualWithAccuracy(knob.value, 1.0, 1e-9);
    // Shift + arrow uses the step size.
    [knob keyDown:BMFakeKey(right, 124, NSEventModifierFlagShift, NO)];
    XCTAssertEqualWithAccuracy(knob.value, 1.05, 1e-9);
    // A larger range uses 1% of the range when that exceeds the step.
    knob.maxValue = 100.0; knob.step = 0.5;
    [knob setValue:50.0 notify:NO];
    [knob keyDown:BMFakeKey(right, 124, 0, NO)];
    XCTAssertEqualWithAccuracy(knob.value, 51.0, 1e-9);
    [knob scrollWheel:BMFakeScroll(1.0, NO, 0)];
    XCTAssertEqualWithAccuracy(knob.value, 52.0, 1e-9, @"Scroll amount is max(step*2, range*1%%)");
    [knob keyDown:BMFakeKey(@"x", 7, 0, NO)];

    // Rendering: value, accent, enabled and focus all change the pixels.
    knob.maxValue = 2.0; knob.step = 0.05;
    knob.frame = NSMakeRect(0, 0, 56, 56);
    [knob setValue:0.2 notify:NO];
    NSString *low = [self digestOf:knob];
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(knob)));
    [knob setValue:1.8 notify:NO];
    NSString *high = [self digestOf:knob];
    XCTAssertNotEqualObjects(low, high, @"Indicator and arc follow the value");
    knob.enabled = NO;
    XCTAssertNotEqualObjects(high, [self digestOf:knob]);
    knob.enabled = YES;
    knob.accent = [BMTheme green];
    XCTAssertNotEqualObjects(high, [self digestOf:knob]);
    knob.accent = [BMTheme amber];
    XCTAssertEqualObjects(high, [self digestOf:knob]);

    // Focus ring.
    BMTestHostView(knob);
    [knob becomeFirstResponder];
    XCTAssertNotEqualObjects(high, [self digestOf:knob], @"Focused knob draws a ring");
    [knob resignFirstResponder];
    XCTAssertEqualObjects(high, [self digestOf:knob]);
}

#pragma mark - BMToggleSwitch

- (void)testToggleSwitchMouseKeyboardAndNotify {
    BMToggleSwitch *toggle = [[BMToggleSwitch alloc] initWithFrame:NSMakeRect(0, 0, 44, 24)];
    BMTestHostView(toggle);
    XCTAssertFalse(toggle.on);
    XCTAssertTrue(toggle.enabled);
    XCTAssertTrue(toggle.accent == [BMTheme amber]);
    XCTAssertTrue(toggle.translatesAutoresizingMaskIntoConstraints);
    XCTAssertTrue(toggle.acceptsFirstResponder);
    XCTAssertEqualObjects([toggle accessibilityRole], NSAccessibilityCheckBoxRole);
    XCTAssertEqualObjects([toggle accessibilityValue], @(NO));
    NSSize intrinsic = toggle.intrinsicContentSize;
    XCTAssertEqualWithAccuracy(intrinsic.width, 44.0, 1e-9);
    XCTAssertEqualWithAccuracy(intrinsic.height, 24.0, 1e-9);

    NSMutableArray<NSNumber *> *seen = [NSMutableArray array];
    toggle.onChange = ^(BOOL on) { [seen addObject:@(on)]; };

    // Programmatic changes notify only when requested and only on change.
    [toggle setOn:YES notify:NO];
    XCTAssertTrue(toggle.on);
    XCTAssertEqual(seen.count, 0u);
    [toggle setOn:YES notify:YES];
    XCTAssertEqual(seen.count, 0u, @"No change, no callback");
    [toggle setOn:NO notify:YES];
    XCTAssertFalse(toggle.on);
    XCTAssertEqual(seen.count, 1u);
    XCTAssertEqual(seen.lastObject.boolValue, NO);
    toggle.on = YES;
    XCTAssertTrue(toggle.on);
    XCTAssertEqual(seen.count, 1u, @"Plain setter does not notify");
    XCTAssertEqualObjects([toggle accessibilityValue], @(YES));

    // Mouse click toggles.
    [toggle mouseDown:BMFakeMouseInView(toggle, NSMakePoint(22, 12), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertFalse(toggle.on);
    XCTAssertEqual(seen.count, 2u);
    XCTAssertEqual(seen.lastObject.boolValue, NO);
    [toggle mouseDown:BMFakeMouseInView(toggle, NSMakePoint(22, 12), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertTrue(toggle.on);
    XCTAssertEqual(seen.count, 3u);

    // Keyboard: Space, left and right arrows toggle; other keys are ignored.
    [toggle keyDown:BMFakeKey(@" ", 49, 0, NO)];
    XCTAssertFalse(toggle.on);
    XCTAssertEqual(seen.count, 4u);
    NSString *right = [NSString stringWithFormat:@"%C", (unichar)NSRightArrowFunctionKey];
    NSString *left = [NSString stringWithFormat:@"%C", (unichar)NSLeftArrowFunctionKey];
    [toggle keyDown:BMFakeKey(right, 124, 0, NO)];
    XCTAssertTrue(toggle.on);
    [toggle keyDown:BMFakeKey(left, 123, 0, NO)];
    XCTAssertFalse(toggle.on);
    XCTAssertEqual(seen.count, 6u);
    [toggle keyDown:BMFakeKey(@"a", 0, 0, NO)];
    XCTAssertFalse(toggle.on);
    XCTAssertEqual(seen.count, 6u);

    // Disabled switches ignore mouse and keyboard.
    toggle.enabled = NO;
    [toggle mouseDown:BMFakeMouseInView(toggle, NSMakePoint(22, 12), NSEventTypeLeftMouseDown, 1, 0)];
    [toggle keyDown:BMFakeKey(@" ", 49, 0, NO)];
    XCTAssertFalse(toggle.on);
    XCTAssertEqual(seen.count, 6u);
}

- (void)testToggleSwitchRendering {
    BMToggleSwitch *toggle = [[BMToggleSwitch alloc] initWithFrame:NSMakeRect(0, 0, 44, 24)];
    BMTestHostView(toggle);
    [toggle setOn:NO notify:NO];
    NSString *off = [self digestOf:toggle];
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(toggle)));
    [toggle setOn:YES notify:NO];
    NSString *on = [self digestOf:toggle];
    XCTAssertNotEqualObjects(off, on, @"Knob position and track tint change when on");
    toggle.enabled = NO;
    NSString *disabled = [self digestOf:toggle];
    XCTAssertNotEqualObjects(on, disabled);
    toggle.enabled = YES;
    toggle.accent = [BMTheme cyan];
    XCTAssertNotEqualObjects(on, [self digestOf:toggle]);
    toggle.accent = [BMTheme amber];
    XCTAssertEqualObjects(on, [self digestOf:toggle]);
}

#pragma mark - BMPushButton

- (void)testPushButtonPropertiesAndMouse {
    BMPushButton *btn = [[BMPushButton alloc] initWithTitle:@"POWER" style:BMPushButtonStylePrimary];
    BMTestHostView(btn);
    btn.frame = NSMakeRect(0, 0, 120, 30);
    XCTAssertEqualObjects(btn.title, @"POWER");
    XCTAssertEqual(btn.style, BMPushButtonStylePrimary);
    XCTAssertTrue(btn.enabled);
    XCTAssertFalse(btn.holdBehavior);
    XCTAssertFalse(btn.pressed);
    XCTAssertNil(btn.subtitle);
    XCTAssertTrue(btn.translatesAutoresizingMaskIntoConstraints);
    XCTAssertTrue(btn.acceptsFirstResponder);
    XCTAssertEqualObjects([btn accessibilityRole], NSAccessibilityButtonRole);
    XCTAssertEqualObjects([btn accessibilityLabel], @"POWER");
    NSSize intrinsic = btn.intrinsicContentSize;
    XCTAssertEqualWithAccuracy(intrinsic.width, 100.0, 1e-9);
    XCTAssertEqualWithAccuracy(intrinsic.height, 30.0, 1e-9);
    btn.subtitle = @"62.5 kHz";
    XCTAssertEqualObjects(btn.subtitle, @"62.5 kHz");
    intrinsic = btn.intrinsicContentSize;
    XCTAssertEqualWithAccuracy(intrinsic.height, 42.0, 1e-9);
    btn.subtitle = nil;
    XCTAssertEqualWithAccuracy(btn.intrinsicContentSize.height, 30.0, 1e-9);

    __block NSInteger presses = 0;
    __block NSInteger holdsBegan = 0;
    __block NSInteger holdsEnded = 0;
    btn.onPress = ^{ presses += 1; };
    btn.onHoldBegan = ^{ holdsBegan += 1; };
    btn.onHoldEnded = ^{ holdsEnded += 1; };

    // Press inside → release inside fires onPress.
    [btn mouseDown:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertTrue(btn.pressed);
    XCTAssertEqual(presses, 0);
    XCTAssertEqual(holdsBegan, 0, @"Hold callbacks are ignored without holdBehavior");
    [btn mouseUp:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertFalse(btn.pressed);
    XCTAssertEqual(presses, 1);
    XCTAssertEqual(holdsEnded, 0);

    // Press inside → release outside does not fire.
    [btn mouseDown:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseDown, 1, 0)];
    [btn mouseUp:BMFakeMouseInView(btn, NSMakePoint(200, 15), NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertFalse(btn.pressed);
    XCTAssertEqual(presses, 1);

    // Stray mouseUp without a press does nothing.
    [btn mouseUp:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertEqual(presses, 1);

    // Disabled buttons ignore presses.
    btn.enabled = NO;
    [btn mouseDown:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertFalse(btn.pressed);
    [btn mouseUp:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertEqual(presses, 1);
    btn.enabled = YES;

    // Hold behaviour: press and release drive the hold callbacks, never onPress.
    btn.holdBehavior = YES;
    [btn mouseDown:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertTrue(btn.pressed);
    XCTAssertEqual(holdsBegan, 1);
    XCTAssertEqual(presses, 1);
    [btn mouseUp:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertFalse(btn.pressed);
    XCTAssertEqual(holdsEnded, 1);
    XCTAssertEqual(presses, 1);
    // Releasing a hold outside the button still ends the hold.
    [btn mouseDown:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseDown, 1, 0)];
    [btn mouseUp:BMFakeMouseInView(btn, NSMakePoint(-40, -40), NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertEqual(holdsBegan, 2);
    XCTAssertEqual(holdsEnded, 2);
    XCTAssertEqual(presses, 1);
}

- (void)testPushButtonKeyboardAndHoldKeys {
    BMPushButton *btn = [[BMPushButton alloc] initWithTitle:@"CLEAR" style:BMPushButtonStyleDark];
    BMTestHostView(btn);
    btn.frame = NSMakeRect(0, 0, 100, 30);
    __block NSInteger presses = 0, holdsBegan = 0, holdsEnded = 0;
    btn.onPress = ^{ presses += 1; };
    btn.onHoldBegan = ^{ holdsBegan += 1; };
    btn.onHoldEnded = ^{ holdsEnded += 1; };

    // Space fires onPress immediately and resets the pressed flag asynchronously.
    [btn keyDown:BMFakeKey(@" ", 49, 0, NO)];
    XCTAssertEqual(presses, 1);
    XCTAssertTrue(btn.pressed);
    XCTestExpectation *reset = [self expectationWithDescription:@"pressed resets"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        XCTAssertFalse(btn.pressed);
        [reset fulfill];
    });
    [self waitForExpectationsWithTimeout:1.0 handler:nil];

    // Repeat events are ignored.
    [btn keyDown:BMFakeKey(@" ", 49, 0, YES)];
    XCTAssertEqual(presses, 1);
    // Return and keypad Enter also press.
    [btn keyDown:BMFakeKey(@"\r", 36, 0, NO)];
    XCTAssertEqual(presses, 2);
    [btn keyDown:BMFakeKey([NSString stringWithFormat:@"%C", (unichar)3], 76, 0, NO)];
    XCTAssertEqual(presses, 3);
    // Other keys do not press.
    [btn keyDown:BMFakeKey(@"q", 12, 0, NO)];
    XCTAssertEqual(presses, 3);
    // Non-hold keyUp is passed through.
    [btn keyUp:BMFakeKey(@" ", 49, 0, NO)];
    XCTAssertEqual(holdsEnded, 0);

    // Hold behaviour via keyboard.
    btn.holdBehavior = YES;
    [btn keyDown:BMFakeKey(@" ", 49, 0, NO)];
    XCTAssertEqual(holdsBegan, 1);
    XCTAssertEqual(presses, 3);
    XCTAssertTrue(btn.pressed);
    [btn keyDown:BMFakeKey(@" ", 49, 0, YES)];
    XCTAssertEqual(holdsBegan, 1, @"Auto-repeat does not restart the hold");
    [btn keyUp:BMFakeKey(@" ", 49, 0, NO)];
    XCTAssertEqual(holdsEnded, 1);
    XCTAssertFalse(btn.pressed);
    // Non-space keyUp in hold mode is ignored.
    [btn keyUp:BMFakeKey(@"\r", 36, 0, NO)];
    XCTAssertEqual(holdsEnded, 1);
    // Return in hold mode starts a hold too.
    [btn keyDown:BMFakeKey(@"\r", 36, 0, NO)];
    XCTAssertEqual(holdsBegan, 2);
    [btn keyUp:BMFakeKey(@" ", 49, 0, NO)];
    XCTAssertEqual(holdsEnded, 2);

    // Disabled buttons ignore keys.
    btn.enabled = NO;
    [btn keyDown:BMFakeKey(@" ", 49, 0, NO)];
    [btn keyUp:BMFakeKey(@" ", 49, 0, NO)];
    XCTAssertEqual(holdsBegan, 2);
    XCTAssertEqual(holdsEnded, 2);
    XCTAssertEqual(presses, 3);
}

- (void)testPushButtonRenderingStylesAndStates {
    NSArray<NSNumber *> *styles = @[@(BMPushButtonStyleDark), @(BMPushButtonStylePrimary), @(BMPushButtonStyleDanger),
                                    @(BMPushButtonStyleGhost), @(BMPushButtonStyleCyan)];
    NSMutableSet<NSString *> *digests = [NSMutableSet set];
    BMPushButton *btn = nil;
    for (NSNumber *s in styles) {
        btn = [[BMPushButton alloc] initWithTitle:@"BOND" style:(BMPushButtonStyle)s.integerValue];
        BMTestHostView(btn);
        btn.frame = NSMakeRect(0, 0, 120, 30);
        NSBitmapImageRep *rep = BMTestRenderView(btn);
        XCTAssertTrue(BMTestBitmapHasVariation(rep), @"style %@", s);
        [digests addObject:BMTestBitmapDigest(rep)];
    }
    XCTAssertEqual(digests.count, 5u, @"Every button style renders differently");

    btn = [[BMPushButton alloc] initWithTitle:@"APPLY" style:BMPushButtonStylePrimary];
    BMTestHostView(btn);
    btn.frame = NSMakeRect(0, 0, 120, 30);
    NSString *base = [self digestOf:btn];
    btn.subtitle = @"⌘↩";
    NSString *withSubtitle = [self digestOf:btn];
    XCTAssertNotEqualObjects(base, withSubtitle, @"Subtitle changes layout and render");
    btn.subtitle = nil;
    XCTAssertEqualObjects(base, [self digestOf:btn]);

    [btn mouseEntered:BMFakeMouseInView(btn, NSMakePoint(10, 10), NSEventTypeMouseEntered, 0, 0)];
    XCTAssertNotEqualObjects(base, [self digestOf:btn], @"Hover highlight");
    [btn mouseExited:BMFakeMouseInView(btn, NSMakePoint(10, 10), NSEventTypeMouseExited, 0, 0)];
    XCTAssertEqualObjects(base, [self digestOf:btn]);

    [btn mouseDown:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseDown, 1, 0)];
    NSString *pressed = [self digestOf:btn];
    XCTAssertNotEqualObjects(base, pressed, @"Pressed state darkens and shifts the label");
    [btn mouseUp:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseUp, 1, 0)];
    XCTAssertEqualObjects(base, [self digestOf:btn]);

    btn.enabled = NO;
    XCTAssertNotEqualObjects(base, [self digestOf:btn], @"Disabled state is dimmed");
    btn.enabled = YES;

    btn.holdBehavior = YES;
    [btn mouseDown:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertNotEqualObjects(base, [self digestOf:btn], @"Held lever draws a glow");
    [btn mouseUp:BMFakeMouseInView(btn, NSMakePoint(60, 15), NSEventTypeLeftMouseUp, 1, 0)];

    btn.title = @"BONDING";
    XCTAssertEqualObjects(btn.title, @"BONDING");
    XCTAssertNotEqualObjects(base, [self digestOf:btn], @"Title change redraws");
}

#pragma mark - BMRotarySwitch

- (void)testRotarySwitchInteractionAndRendering {
    BMRotarySwitch *rot = [[BMRotarySwitch alloc] initWithPositions:@[@"1-2-2", @"1-1-2", @"1-2-1"]];
    BMTestHostView(rot);
    rot.frame = NSMakeRect(0, 0, 106, 32);
    XCTAssertEqual(rot.positions.count, 3u);
    XCTAssertEqual(rot.selectedIndex, 0);
    XCTAssertTrue(rot.enabled);
    XCTAssertTrue(rot.accent == [BMTheme amber]);
    XCTAssertTrue(rot.translatesAutoresizingMaskIntoConstraints);
    XCTAssertTrue(rot.acceptsFirstResponder);
    NSSize intrinsic = rot.intrinsicContentSize;
    XCTAssertEqualWithAccuracy(intrinsic.width, 106.0, 1e-9);
    XCTAssertEqualWithAccuracy(intrinsic.height, 32.0, 1e-9);

    // Fallback positions when nil is passed.
    BMRotarySwitch *fallback = [[BMRotarySwitch alloc] initWithPositions:(NSArray<NSString *> *)nil];
    XCTAssertEqual(fallback.positions.count, 3u);
    XCTAssertEqualObjects(fallback.positions[0], @"1-2-2");

    NSMutableArray<NSNumber *> *seen = [NSMutableArray array];
    rot.onChange = ^(NSInteger index) { [seen addObject:@(index)]; };

    // setSelectedIndex wraps and never notifies.
    rot.selectedIndex = 1;
    XCTAssertEqual(rot.selectedIndex, 1);
    rot.selectedIndex = 3;
    XCTAssertEqual(rot.selectedIndex, 0);
    rot.selectedIndex = -1;
    XCTAssertEqual(rot.selectedIndex, 2);
    rot.selectedIndex = 4;
    XCTAssertEqual(rot.selectedIndex, 1);
    XCTAssertEqual(seen.count, 0u);

    // Click advances to the next position.
    [rot mouseDown:BMFakeMouseInView(rot, NSMakePoint(20, 16), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(rot.selectedIndex, 2);
    XCTAssertEqual(seen.count, 1u);
    XCTAssertEqual(seen.lastObject.integerValue, 2);
    [rot mouseDown:BMFakeMouseInView(rot, NSMakePoint(20, 16), NSEventTypeLeftMouseDown, 1, 0)];
    XCTAssertEqual(rot.selectedIndex, 0, @"Wraps around");
    XCTAssertEqual(seen.lastObject.integerValue, 0);

    // Option-click goes backwards.
    [rot mouseDown:BMFakeMouseInView(rot, NSMakePoint(20, 16), NSEventTypeLeftMouseDown, 1, NSEventModifierFlagOption)];
    XCTAssertEqual(rot.selectedIndex, 2);
    XCTAssertEqual(seen.lastObject.integerValue, 2);
    XCTAssertEqual(seen.count, 3u);

    // Scroll up advances, scroll down retreats, wrapping both ways.
    [rot scrollWheel:BMFakeScroll(1.0, NO, 0)];
    XCTAssertEqual(rot.selectedIndex, 0);
    [rot scrollWheel:BMFakeScroll(-2.0, NO, 0)];
    XCTAssertEqual(rot.selectedIndex, 2);
    XCTAssertEqual(seen.count, 5u);
    XCTAssertEqual(seen.lastObject.integerValue, 2);

    // Disabled rotaries ignore clicks and scrolls.
    rot.enabled = NO;
    [rot mouseDown:BMFakeMouseInView(rot, NSMakePoint(20, 16), NSEventTypeLeftMouseDown, 1, 0)];
    [rot mouseDown:BMFakeMouseInView(rot, NSMakePoint(20, 16), NSEventTypeLeftMouseDown, 1, NSEventModifierFlagOption)];
    [rot scrollWheel:BMFakeScroll(1.0, NO, 0)];
    XCTAssertEqual(rot.selectedIndex, 2);
    XCTAssertEqual(seen.count, 5u);
    rot.enabled = YES;

    // A single-position rotary never changes.
    BMRotarySwitch *single = [[BMRotarySwitch alloc] initWithPositions:@[@"ONLY"]];
    BMTestHostView(single);
    __block NSInteger singleChanges = 0;
    single.onChange = ^(NSInteger index) { singleChanges += 1; };
    [single mouseDown:BMFakeMouseInView(single, NSMakePoint(20, 16), NSEventTypeLeftMouseDown, 1, 0)];
    [single scrollWheel:BMFakeScroll(1.0, NO, 0)];
    XCTAssertEqual(single.selectedIndex, 0);
    XCTAssertEqual(singleChanges, 0);

    // Rendering follows the selection and enabled state.
    rot.selectedIndex = 0;
    NSString *a = [self digestOf:rot];
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(rot)));
    rot.selectedIndex = 1;
    NSString *b = [self digestOf:rot];
    XCTAssertNotEqualObjects(a, b, @"Pointer angle and label change with selection");
    rot.selectedIndex = 2;
    NSString *c = [self digestOf:rot];
    XCTAssertNotEqualObjects(b, c);
    rot.selectedIndex = 0;
    XCTAssertEqualObjects(a, [self digestOf:rot]);
    rot.enabled = NO;
    XCTAssertNotEqualObjects(a, [self digestOf:rot]);
}

#pragma mark - BMLamp, BMAnalogMeter, BMSegmentedBar

- (void)testLampRenderingAndDefaults {
    BMLamp *lamp = [[BMLamp alloc] initWithColor:[BMTheme green]];
    BMTestHostView(lamp);
    lamp.frame = NSMakeRect(0, 0, 20, 20);
    XCTAssertFalse(lamp.on);
    XCTAssertTrue(lamp.color == [BMTheme green]);
    XCTAssertTrue(lamp.translatesAutoresizingMaskIntoConstraints);
    NSSize intrinsic = lamp.intrinsicContentSize;
    XCTAssertEqualWithAccuracy(intrinsic.width, 14.0, 1e-9);
    XCTAssertEqualWithAccuracy(intrinsic.height, 14.0, 1e-9);

    NSString *off = [self digestOf:lamp];
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(lamp)));
    lamp.on = YES;
    NSString *on = [self digestOf:lamp];
    XCTAssertNotEqualObjects(off, on, @"Lit lamp glows");
    lamp.color = [BMTheme red];
    XCTAssertTrue(lamp.color == [BMTheme red]);
    XCTAssertNotEqualObjects(on, [self digestOf:lamp]);
    lamp.color = nil;
    XCTAssertTrue(lamp.color == [BMTheme green], @"nil colour falls back to green");

    BMLamp *defaultLamp = [[BMLamp alloc] initWithColor:(NSColor *)nil];
    XCTAssertTrue(defaultLamp.color == [BMTheme green]);
}

- (void)testAnalogMeterRenderingAndDefaults {
    BMAnalogMeter *meter = [[BMAnalogMeter alloc] initWithFrame:NSMakeRect(0, 0, 120, 70)];
    BMTestHostView(meter);
    XCTAssertEqualWithAccuracy(meter.minValue, 0.0, 1e-9);
    XCTAssertEqualWithAccuracy(meter.maxValue, 30.0, 1e-9);
    XCTAssertEqualWithAccuracy(meter.value, 0.5, 1e-9);
    XCTAssertEqualObjects(meter.label, @"VACUUM");
    XCTAssertEqualObjects(meter.unit, @"inHg");
    XCTAssertEqual(meter.decimals, 1);
    XCTAssertTrue(meter.accent == [BMTheme red]);
    XCTAssertTrue(meter.translatesAutoresizingMaskIntoConstraints);
    NSSize intrinsic = meter.intrinsicContentSize;
    XCTAssertEqualWithAccuracy(intrinsic.width, 104.0, 1e-9);
    XCTAssertEqualWithAccuracy(intrinsic.height, 60.0, 1e-9);

    NSString *low = [self digestOf:meter];
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(meter)));
    meter.value = 0.95;
    NSString *high = [self digestOf:meter];
    XCTAssertNotEqualObjects(low, high, @"Needle follows the value");
    meter.value = 1.6;
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(meter)), @"Out-of-range values clamp in drawing");
    meter.value = -0.4;
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(meter)));
    meter.value = 0.5;
    XCTAssertEqualObjects(low, [self digestOf:meter]);

    meter.label = @"PRESSURE";
    XCTAssertNotEqualObjects(low, [self digestOf:meter]);
    meter.label = @"VACUUM";
    meter.unit = @"kPa";
    XCTAssertNotEqualObjects(low, [self digestOf:meter]);
    meter.unit = @"inHg";
    meter.decimals = 3;
    XCTAssertNotEqualObjects(low, [self digestOf:meter]);
    meter.decimals = 1;
    meter.minValue = 10.0; meter.maxValue = 50.0;
    XCTAssertNotEqualObjects(low, [self digestOf:meter]);
    meter.minValue = 0.0; meter.maxValue = 30.0;
    meter.accent = [BMTheme cyan];
    XCTAssertNotEqualObjects(low, [self digestOf:meter]);
    meter.accent = [BMTheme red];
    XCTAssertEqualObjects(low, [self digestOf:meter]);
}

- (void)testSegmentedBarRenderingAndClamping {
    BMSegmentedBar *bar = [[BMSegmentedBar alloc] initWithSegments:12 color:[BMTheme cyan]];
    BMTestHostView(bar);
    bar.frame = NSMakeRect(0, 0, 120, 10);
    XCTAssertEqual(bar.segments, 12);
    XCTAssertTrue(bar.color == [BMTheme cyan]);
    XCTAssertEqualWithAccuracy(bar.value, 0.0, 1e-9);
    XCTAssertTrue(bar.translatesAutoresizingMaskIntoConstraints);
    NSSize intrinsic = bar.intrinsicContentSize;
    XCTAssertEqualWithAccuracy(intrinsic.width, 110.0, 1e-9);
    XCTAssertEqualWithAccuracy(intrinsic.height, 8.0, 1e-9);

    bar.value = 0.1;
    NSString *low = [self digestOf:bar];
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(bar)));
    bar.value = 0.9;
    NSString *high = [self digestOf:bar];
    XCTAssertNotEqualObjects(low, high, @"Lit segment count follows the value");
    bar.value = 4.0;
    XCTAssertEqualWithAccuracy(bar.value, 1.0, 1e-9, @"Clamped to 1");
    bar.value = -2.0;
    XCTAssertEqualWithAccuracy(bar.value, 0.0, 1e-9, @"Clamped to 0");
    bar.value = 0.9;
    bar.color = [BMTheme red];
    XCTAssertNotEqualObjects(high, [self digestOf:bar]);
    bar.color = nil;
    XCTAssertTrue(bar.color == [BMTheme green]);

    BMSegmentedBar *zero = [[BMSegmentedBar alloc] initWithSegments:0 color:nil];
    XCTAssertEqual(zero.segments, 1, @"At least one segment");
    zero.frame = NSMakeRect(0, 0, 60, 8);
    BMTestHostView(zero);
    zero.value = 0.0;
    NSString *zeroOff = [self digestOf:zero];
    zero.value = 1.0;
    XCTAssertNotEqualObjects(zeroOff, [self digestOf:zero], @"The single segment lights up");
}

#pragma mark - BMPlotView

- (void)testPlotViewPropertiesAndRendering {
    BMPlotView *plot = [[BMPlotView alloc] initWithFrame:NSMakeRect(0, 0, 380, 230)];
    BMTestHostView(plot);
    XCTAssertEqual(plot.xValues.count, 0u);
    XCTAssertEqual(plot.yValues.count, 0u);
    XCTAssertEqual(plot.y2Values.count, 0u);
    XCTAssertEqualObjects(plot.title, @"");
    XCTAssertEqualObjects(plot.xLabel, @"");
    XCTAssertEqualObjects(plot.yLabel, @"");
    XCTAssertEqualObjects(plot.legend1, @"");
    XCTAssertEqualObjects(plot.legend2, @"");
    XCTAssertFalse(plot.xLog);
    XCTAssertFalse(plot.yLog);
    XCTAssertFalse(plot.showFill);
    XCTAssertTrue(plot.color1 == [BMTheme cyan]);
    XCTAssertTrue(plot.color2 == [BMTheme amber]);
    XCTAssertEqualWithAccuracy(plot.visibleFraction, 1.0, 1e-9);
    XCTAssertEqualObjects(plot.emptyText, @"No data");
    XCTAssertTrue(plot.translatesAutoresizingMaskIntoConstraints);
    NSSize intrinsic = plot.intrinsicContentSize;
    XCTAssertEqualWithAccuracy(intrinsic.width, 360.0, 1e-9);
    XCTAssertEqualWithAccuracy(intrinsic.height, 220.0, 1e-9);

    // visibleFraction clamps to 0…1.
    plot.visibleFraction = 2.0;
    XCTAssertEqualWithAccuracy(plot.visibleFraction, 1.0, 1e-9);
    plot.visibleFraction = -0.5;
    XCTAssertEqualWithAccuracy(plot.visibleFraction, 0.0, 1e-9);
    plot.visibleFraction = 1.0;

    // nil collections become empty arrays.
    plot.xValues = nil;
    plot.yValues = nil;
    plot.y2Values = nil;
    plot.title = nil;
    XCTAssertEqualObjects(plot.title, @"");
    plot.emptyText = nil;
    XCTAssertEqualObjects(plot.emptyText, @"");

    // Empty plot shows the empty-state text.
    plot.title = @"Resonator transmission";
    plot.xLabel = @"Frequency (GHz)";
    plot.yLabel = @"|S21|";
    plot.legend1 = @"Dark";
    plot.emptyText = @"No data";
    NSString *empty = [self digestOf:plot];
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(plot)));

    // Build a 60-point resonance dip.
    NSMutableArray<NSNumber *> *xs = [NSMutableArray array];
    NSMutableArray<NSNumber *> *ys = [NSMutableArray array];
    NSMutableArray<NSNumber *> *ys2 = [NSMutableArray array];
    for (NSInteger i = 0; i < 60; i++) {
        CGFloat f = 6.0 + 1.0 * (CGFloat)i / 59.0;
        CGFloat y = 1.0 - 0.8 / (1.0 + pow((f - 6.5) / 0.05, 2.0));
        CGFloat y2 = 1.0 - 0.7 / (1.0 + pow((f - 6.52) / 0.06, 2.0));
        [xs addObject:@(f)];
        [ys addObject:@(y)];
        [ys2 addObject:@(y2)];
    }
    plot.xValues = xs;
    plot.yValues = ys;
    XCTAssertEqual(plot.xValues.count, 60u);
    NSString *single = [self digestOf:plot];
    XCTAssertNotEqualObjects(empty, single, @"Data replaces the empty-state text");
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(plot)));

    // Legend 2 and a second series change the plot.
    plot.legend2 = @"Illuminated";
    plot.y2Values = ys2;
    NSString *dual = [self digestOf:plot];
    XCTAssertNotEqualObjects(single, dual, @"Second series and legend change the render");

    // Fill under the primary curve.
    plot.showFill = YES;
    NSString *filled = [self digestOf:plot];
    XCTAssertNotEqualObjects(dual, filled);
    plot.showFill = NO;

    // Revealing only part of the trace changes the render.
    plot.visibleFraction = 0.25;
    NSString *partial = [self digestOf:plot];
    XCTAssertNotEqualObjects(dual, partial);
    plot.visibleFraction = 1.0;
    XCTAssertEqualObjects(dual, [self digestOf:plot]);

    // Colours.
    plot.color1 = [BMTheme amber];
    XCTAssertNotEqualObjects(dual, [self digestOf:plot]);
    plot.color1 = [BMTheme cyan];
    plot.color2 = [BMTheme green];
    XCTAssertNotEqualObjects(dual, [self digestOf:plot]);
    plot.color2 = [BMTheme amber];
    XCTAssertEqualObjects(dual, [self digestOf:plot]);

    // Logarithmic axes with positive data.
    NSMutableArray<NSNumber *> *lx = [NSMutableArray array];
    NSMutableArray<NSNumber *> *ly = [NSMutableArray array];
    for (NSInteger i = 0; i < 20; i++) {
        [lx addObject:@(pow(10.0, -1.0 + 3.0 * (CGFloat)i / 19.0))];
        [ly addObject:@(pow(10.0, -2.0 + 4.0 * (CGFloat)i / 19.0))];
    }
    plot.xLog = YES;
    plot.yLog = YES;
    plot.y2Values = @[];
    plot.legend2 = @"";
    plot.xValues = lx;
    plot.yValues = ly;
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(plot)));
    plot.xLog = NO;
    plot.yLog = NO;
    // Non-positive values are skipped on log axes; if fewer than two remain nothing is drawn.
    plot.xValues = @[@(-1.0), @(0.0), @(1.0)];
    plot.yValues = @[@(1.0), @(2.0), @(3.0)];
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(plot)));
    plot.xLog = YES;
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(plot)), @"Only one valid point remains — no crash");

    // Degenerate data: one point, constant values, mismatched lengths, tiny frame.
    plot.xLog = NO;
    plot.xValues = @[@(1.0)];
    plot.yValues = @[@(1.0)];
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(plot)));
    plot.xValues = @[@(1.0), @(2.0), @(3.0)];
    plot.yValues = @[@(5.0), @(5.0), @(5.0)];
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(plot)), @"Flat series expands the y-range");
    plot.yValues = @[@(1.0), @(2.0), @(3.0), @(4.0)];
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(plot)));
    plot.xValues = @[];
    plot.yValues = @[];
    plot.frame = NSMakeRect(0, 0, 60, 40);
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderViewSize(plot, NSMakeSize(60, 40))), @"Tiny plots bail out gracefully");
}

#pragma mark - BMDonutView

- (void)testDonutViewRenderingAndClamping {
    BMDonutView *donut = [[BMDonutView alloc] initWithFrame:NSMakeRect(0, 0, 140, 140)];
    BMTestHostView(donut);
    XCTAssertEqualWithAccuracy(donut.fraction, 0.0, 1e-9);
    XCTAssertEqualObjects(donut.centerText, @"");
    XCTAssertEqualObjects(donut.caption, @"");
    XCTAssertTrue(donut.color == [BMTheme green]);
    XCTAssertTrue(donut.translatesAutoresizingMaskIntoConstraints);
    NSSize intrinsic = donut.intrinsicContentSize;
    XCTAssertEqualWithAccuracy(intrinsic.width, 140.0, 1e-9);
    XCTAssertEqualWithAccuracy(intrinsic.height, 140.0, 1e-9);

    donut.fraction = 2.5;
    XCTAssertEqualWithAccuracy(donut.fraction, 1.0, 1e-9);
    donut.fraction = -1.0;
    XCTAssertEqualWithAccuracy(donut.fraction, 0.0, 1e-9);

    donut.centerText = @"0%";
    donut.caption = @"YIELD";
    NSString *zero = [self digestOf:donut];
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(donut)));
    donut.fraction = 0.72;
    donut.centerText = @"72%";
    NSString *partial = [self digestOf:donut];
    XCTAssertNotEqualObjects(zero, partial, @"Arc and centre text follow the fraction");
    donut.fraction = 1.0;
    donut.centerText = @"100%";
    NSString *full = [self digestOf:donut];
    XCTAssertNotEqualObjects(partial, full);
    donut.color = [BMTheme amber];
    XCTAssertNotEqualObjects(full, [self digestOf:donut]);
    donut.centerText = nil;
    XCTAssertEqualObjects(donut.centerText, @"");
    donut.caption = nil;
    XCTAssertEqualObjects(donut.caption, @"");
    XCTAssertTrue(BMTestBitmapHasVariation(BMTestRenderView(donut)));
}

#pragma mark - BMToastView

- (void)testToastViewShowMessageAndHitTesting {
    BMToastView *toast = [[BMToastView alloc] initWithFrame:NSMakeRect(0, 0, 360, 36)];
    BMTestHostView(toast);
    XCTAssertEqualObjects(toast.message, @"");
    XCTAssertTrue(toast.hidden);
    XCTAssertEqualWithAccuracy([[toast valueForKey:@"alpha"] doubleValue], 0.0, 1e-9);
    XCTAssertTrue([toast isFlipped]);

    // Hidden/empty toast paints nothing of its own.
    NSBitmapImageRep *blank = BMTestRenderView(toast);
    XCTAssertFalse(BMTestBitmapHasVariation(blank));

    // hitTest always returns nil so clicks pass through the overlay.
    XCTAssertNil([toast hitTest:NSMakePoint(10, 10)]);
    XCTAssertNil([toast hitTest:NSMakePoint(180, 18)]);

    // Showing a message updates state immediately.
    [toast showMessage:@"P1 placed · hold Space to bond" duration:30.0];
    XCTAssertEqualObjects(toast.message, @"P1 placed · hold Space to bond");
    XCTAssertFalse(toast.hidden);
    XCTAssertEqualWithAccuracy([[toast valueForKey:@"alpha"] doubleValue], 1.0, 1e-9);
    NSInteger gen1 = [[toast valueForKey:@"generation"] integerValue];
    NSBitmapImageRep *shown = BMTestRenderView(toast);
    XCTAssertTrue(BMTestBitmapHasVariation(shown));
    XCTAssertTrue(BMTestBitmapColorCount(shown) >= 6, @"Pill, border, dot and text are drawn");
    NSString *digestA = BMTestBitmapDigest(shown);
    XCTAssertEqualObjects(digestA, [self digestOf:toast], @"Rendering is deterministic");

    // A new message replaces the old one and bumps the generation.
    [toast showMessage:@"P1 removed" duration:30.0];
    XCTAssertEqualObjects(toast.message, @"P1 removed");
    XCTAssertEqual([[toast valueForKey:@"generation"] integerValue], gen1 + 1);
    XCTAssertNotEqualObjects(digestA, [self digestOf:toast]);

    // nil message becomes an empty string.
    [toast showMessage:(NSString *)nil duration:30.0];
    XCTAssertEqualObjects(toast.message, @"");

    // Zero alpha paints nothing even with a message.
    [toast showMessage:@"Hidden" duration:30.0];
    [toast setValue:@0.0 forKey:@"alpha"];
    XCTAssertFalse(BMTestBitmapHasVariation(BMTestRenderView(toast)));
}

@end
