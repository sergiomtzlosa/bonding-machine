#import "BMUITestSupport.h"
#import <pwd.h>
#import <sys/stat.h>
#import <unistd.h>

@interface BMUITestCase ()
@property (nonatomic, assign) BOOL microCalibrated;
@property (nonatomic, assign) CGFloat microScaleX;
@property (nonatomic, assign) CGFloat microScaleY;
@property (nonatomic, assign) NSPoint microCenterScreen;
@end

@implementation BMUITestCase

- (XCUIApplication *)launchCleanApp {
    XCUIApplication *app = [[XCUIApplication alloc] init];
    app.launchArguments = @[@"-ApplePersistenceIgnoreState", @"YES", @"--reset-window-frame", @"--reset-store"];
    [app launch];
    self.app = app;
    XCTAssertTrue([app.buttons[@"sidebar.demo"] waitForExistenceWithTimeout:12.0], @"Main window did not appear");
    XCTAssertTrue([self waitForState:@"READY" timeout:10.0], @"Demo session did not reach READY (state=%@)", [self valueOf:@"status.state"]);
    return app;
}

- (void)tearDown {
    [self terminateApp];
    [super tearDown];
}

- (void)terminateApp {
    if (self.app) {
        [self.app terminate];
        self.app = nil;
    }
}

- (void)pause:(NSTimeInterval)seconds {
    [NSThread sleepForTimeInterval:seconds];
}

- (BOOL)waitUntil:(BOOL (^)(void))predicate timeout:(NSTimeInterval)timeout {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:timeout];
    do {
        if (predicate()) return YES;
        usleep(80000);
    } while ([deadline timeIntervalSinceNow] > 0.0);
    return predicate();
}

#pragma mark - Lookup

- (XCUIElement *)anyEl:(NSString *)identifier {
    return [self.app descendantsMatchingType:XCUIElementTypeAny][identifier];
}

- (XCUIElement *)buttonEl:(NSString *)identifier { return self.app.buttons[identifier]; }
- (XCUIElement *)staticTextEl:(NSString *)identifier { return self.app.staticTexts[identifier]; }
- (XCUIElement *)checkBoxEl:(NSString *)identifier { return self.app.checkBoxes[identifier]; }
- (XCUIElement *)sliderEl:(NSString *)identifier { return self.app.sliders[identifier]; }
- (XCUIElement *)textViewEl:(NSString *)identifier { return self.app.textViews[identifier]; }
- (XCUIElement *)windowEl:(NSString *)title { return self.app.windows[title]; }

#pragma mark - Values

- (NSString *)stringForValue:(id)value {
    if (!value) return @"";
    if ([value isKindOfClass:[NSString class]]) return value;
    if ([value isKindOfClass:[NSNumber class]]) return [(NSNumber *)value stringValue];
    return [value description] ?: @"";
}

- (NSString *)valueOf:(NSString *)identifier {
    XCUIElement *el = [self anyEl:identifier];
    if (!el.exists) return @"";
    return [self stringForValue:el.value];
}

- (NSString *)labelOf:(NSString *)identifier {
    XCUIElement *el = [self anyEl:identifier];
    if (!el.exists) return @"";
    return [self stringForValue:el.label];
}

- (NSString *)textOf:(NSString *)identifier {
    XCUIElement *el = [self anyEl:identifier];
    if (!el.exists) return @"";
    NSString *v = [self stringForValue:el.value];
    if (v.length > 0) return v;
    return [self stringForValue:el.label];
}

- (double)numericValueOf:(NSString *)identifier {
    XCUIElement *el = [self anyEl:identifier];
    if (!el.exists) return NAN;
    id v = el.value;
    if ([v isKindOfClass:[NSNumber class]]) return [(NSNumber *)v doubleValue];
    return [[self stringForValue:v] doubleValue];
}

- (NSRect)frameOf:(NSString *)identifier {
    XCUIElement *el = [self anyEl:identifier];
    if (!el.exists) return NSZeroRect;
    return el.frame;
}

#pragma mark - Polling

- (BOOL)waitForValue:(NSString *)expected ident:(NSString *)identifier timeout:(NSTimeInterval)timeout {
    return [self waitUntil:^BOOL{
        return [[self valueOf:identifier] isEqualToString:expected];
    } timeout:timeout];
}

- (BOOL)waitForValueContaining:(NSString *)substring ident:(NSString *)identifier timeout:(NSTimeInterval)timeout {
    return [self waitUntil:^BOOL{
        return [[self valueOf:identifier] containsString:substring];
    } timeout:timeout];
}

- (BOOL)waitForLabel:(NSString *)expected ident:(NSString *)identifier timeout:(NSTimeInterval)timeout {
    return [self waitUntil:^BOOL{
        return [[self labelOf:identifier] isEqualToString:expected];
    } timeout:timeout];
}

- (BOOL)waitForLabelContaining:(NSString *)substring ident:(NSString *)identifier timeout:(NSTimeInterval)timeout {
    return [self waitUntil:^BOOL{
        return [[self labelOf:identifier] containsString:substring];
    } timeout:timeout];
}

- (BOOL)waitForNumericValue:(double)expected ident:(NSString *)identifier tolerance:(double)tolerance timeout:(NSTimeInterval)timeout {
    return [self waitUntil:^BOOL{
        double v = [self numericValueOf:identifier];
        return !isnan(v) && fabs(v - expected) <= tolerance;
    } timeout:timeout];
}

- (BOOL)waitForEnabled:(BOOL)enabled ident:(NSString *)identifier timeout:(NSTimeInterval)timeout {
    return [self waitUntil:^BOOL{
        XCUIElement *el = [self anyEl:identifier];
        return el.exists && (el.enabled == enabled);
    } timeout:timeout];
}

- (BOOL)waitForExists:(NSString *)identifier timeout:(NSTimeInterval)timeout {
    return [self waitUntil:^BOOL{
        return [[self anyEl:identifier] exists];
    } timeout:timeout];
}

- (BOOL)waitForGone:(NSString *)identifier timeout:(NSTimeInterval)timeout {
    return [self waitUntil:^BOOL{
        return ![[self anyEl:identifier] exists];
    } timeout:timeout];
}

- (BOOL)waitForState:(NSString *)state timeout:(NSTimeInterval)timeout {
    return [self waitForValue:state ident:@"status.state" timeout:timeout];
}

- (BOOL)waitForToastContaining:(NSString *)substring timeout:(NSTimeInterval)timeout {
    return [self waitUntil:^BOOL{
        return [[self textOf:@"toast"] containsString:substring];
    } timeout:timeout];
}

- (void)assertValue:(NSString *)expected ident:(NSString *)identifier {
    NSString *actual = [self valueOf:identifier];
    XCTAssertEqualObjects(actual, expected, @"%@ value mismatch", identifier);
}

- (void)assertValueContains:(NSString *)substring ident:(NSString *)identifier {
    NSString *actual = [self valueOf:identifier];
    XCTAssertTrue([actual containsString:substring], @"%@ value '%@' should contain '%@'", identifier, actual, substring);
}

- (void)assertLabel:(NSString *)expected ident:(NSString *)identifier {
    NSString *actual = [self labelOf:identifier];
    XCTAssertEqualObjects(actual, expected, @"%@ label mismatch", identifier);
}

- (void)assertLabelContaining:(NSString *)substring ident:(NSString *)identifier {
    NSString *actual = [self labelOf:identifier];
    XCTAssertTrue([actual containsString:substring], @"%@ label '%@' should contain '%@'", identifier, actual, substring);
}

- (void)assertExists:(NSString *)identifier {
    XCUIElement *el = [self anyEl:identifier];
    XCTAssertTrue([el waitForExistenceWithTimeout:3.0], @"%@ should exist", identifier);
}

- (void)assertGone:(NSString *)identifier {
    XCTAssertFalse([self waitForExists:identifier timeout:0.5], @"%@ should not exist", identifier);
}

- (void)assertEnabled:(BOOL)enabled ident:(NSString *)identifier {
    XCUIElement *el = [self anyEl:identifier];
    XCTAssertTrue([el waitForExistenceWithTimeout:3.0], @"%@ should exist", identifier);
    XCTAssertEqual(el.enabled, enabled, @"%@ enabled mismatch", identifier);
}

#pragma mark - Interactions

- (void)click:(NSString *)identifier {
    XCUIElement *el = [self anyEl:identifier];
    XCTAssertTrue([el waitForExistenceWithTimeout:3.0], @"%@ not found for click", identifier);
    [el click];
}

- (void)clickNormalizedOffset:(CGVector)offset inElement:(NSString *)identifier {
    XCUIElement *el = [self anyEl:identifier];
    XCTAssertTrue([el waitForExistenceWithTimeout:3.0], @"%@ not found for offset click", identifier);
    [[el coordinateWithNormalizedOffset:offset] click];
}

- (void)clickWindowX:(CGFloat)x y:(CGFloat)y {
    XCUIElement *win = self.app.windows[@"Bonding Machine"];
    XCTAssertTrue([win waitForExistenceWithTimeout:3.0], @"Main window missing for coordinate click");
    XCUICoordinate *origin = [win coordinateWithNormalizedOffset:CGVectorMake(0, 0)];
    [[origin coordinateWithOffset:CGVectorMake(x, y)] click];
    [self pause:0.15];
}

- (void)toggleNativeCheckBox:(NSString *)identifier {
    [self clickNormalizedOffset:CGVectorMake(0.04, 0.5) inElement:identifier];
    [self pause:0.15];
}

- (void)selectTab:(NSString *)tab {
    XCUIElement *b = [self buttonEl:[NSString stringWithFormat:@"tab.%@", tab]];
    XCTAssertTrue([b waitForExistenceWithTimeout:3.0], @"tab.%@ missing", tab);
    [b click];
    NSString *tabId = [NSString stringWithFormat:@"tab.%@", tab];
    XCTAssertTrue([self waitForValue:@"Selected" ident:tabId timeout:3.0], @"tab.%@ did not select", tab);
    [self pause:0.25];
}

- (void)holdLever {
    XCUIElement *lever = [self buttonEl:@"console.lever"];
    XCTAssertTrue([lever waitForExistenceWithTimeout:3.0], @"Bond lever missing");
    [lever clickForDuration:0.85 thenDragToElement:lever];
    [self pause:0.45];
    XCTAssertTrue([self waitForState:@"READY" timeout:10.0], @"Did not return to READY after bond (state=%@)", [self valueOf:@"status.state"]);
}

- (void)shortHoldLever {
    XCUIElement *lever = [self buttonEl:@"console.lever"];
    XCTAssertTrue([lever waitForExistenceWithTimeout:3.0], @"Bond lever missing");
    [lever clickForDuration:0.08 thenDragToElement:lever];
    [self pause:0.25];
}

- (void)nudgeKnob:(NSString *)identifier key:(NSString *)key times:(NSInteger)times {
    XCUIElement *knob = [self anyEl:identifier];
    XCTAssertTrue([knob waitForExistenceWithTimeout:3.0], @"%@ missing", identifier);
    [knob click];
    for (NSInteger i = 0; i < times; i++) [knob typeKey:key modifierFlags:0];
}

- (void)clickSheetButton:(BOOL)primary {
    NSString *identifier = primary ? @"action-button-1" : @"action-button-2";
    XCUIElement *b = [self.app.buttons[identifier] firstMatch];
    XCTAssertTrue([b waitForExistenceWithTimeout:4.0], @"Sheet button %@ did not appear", identifier);
    [b click];
    [self pause:0.2];
}

- (void)pressKey:(NSString *)key modifiers:(XCUIKeyModifierFlags)modifiers {
    [self.app typeKey:key modifierFlags:modifiers];
}

- (void)clickMenu:(NSArray<NSString *> *)titles {
    XCTAssertGreaterThanOrEqual(titles.count, (NSUInteger)2, @"Menu path needs a menu bar item and an item");
    XCUIElement *bar = self.app.menuBars.menuBarItems[titles.firstObject];
    XCTAssertTrue([bar waitForExistenceWithTimeout:3.0], @"Menu %@ missing", titles.firstObject);
    NSArray<NSString *> *rest = [titles subarrayWithRange:NSMakeRange(1, titles.count - 1)];

    // After a window close the menu bar can be half-asleep; the first bar
    // click may fail to open the menu, so retry once before giving up.
    XCUIElement *first = self.app.menuItems[rest[0]];
    [bar click];
    if (![first waitForExistenceWithTimeout:1.5]) {
        [self.app typeKey:XCUIKeyboardKeyEscape modifierFlags:0];
        [self pause:0.25];
        [bar click];
    }

    XCUIElement *current = nil;
    for (NSUInteger i = 0; i < rest.count; i++) {
        NSString *title = rest[i];
        current = (i == 0) ? first : current.menuItems[title];
        XCTAssertTrue([current waitForExistenceWithTimeout:3.0], @"Menu item %@ missing in %@", title, titles);
        if (i < rest.count - 1) [current click];
    }
    if (current) [current click];
    [self pause:0.25];
}

- (void)menuCheck:(NSString *)title inMenu:(NSString *)menuTitle exists:(BOOL *)outExists enabled:(BOOL *)outEnabled {
    XCUIElement *bar = self.app.menuBars.menuBarItems[menuTitle];
    if (![bar waitForExistenceWithTimeout:4.0]) {
        if (outExists) *outExists = NO;
        if (outEnabled) *outEnabled = NO;
        return;
    }
    [bar click];
    [self pause:0.2];
    XCUIElement *item = [self.app.menuItems[title] firstMatch];
    BOOL exists = [item waitForExistenceWithTimeout:1.5];
    BOOL enabled = exists && item.enabled;
    [self.app typeKey:XCUIKeyboardKeyEscape modifierFlags:0];
    [self pause:0.2];
    if (outExists) *outExists = exists;
    if (outEnabled) *outEnabled = enabled;
}

- (BOOL)menuHasItem:(NSString *)title inMenu:(NSString *)menuTitle {
    BOOL exists = NO;
    [self menuCheck:title inMenu:menuTitle exists:&exists enabled:NULL];
    return exists;
}

- (BOOL)menuItemEnabled:(NSString *)title inMenu:(NSString *)menuTitle {
    BOOL enabled = NO;
    [self menuCheck:title inMenu:menuTitle exists:NULL enabled:&enabled];
    return enabled;
}

- (void)scrollWindowAtX:(CGFloat)x y:(CGFloat)y deltaY:(CGFloat)deltaY {
    XCUIElement *win = self.app.windows[@"Bonding Machine"];
    XCTAssertTrue([win waitForExistenceWithTimeout:3.0], @"Main window missing for scroll");
    XCUICoordinate *origin = [win coordinateWithNormalizedOffset:CGVectorMake(0, 0)];
    XCUICoordinate *coord = [origin coordinateWithOffset:CGVectorMake(x, y)];
    [coord hover];
    [coord scrollByDeltaX:0 deltaY:deltaY];
    [self pause:0.15];
}

#pragma mark - Microscope geometry

- (BOOL)calibrateMicroscope {
    NSRect p0 = [self frameOf:@"microscope.pad.0.chip"];
    NSRect p1 = [self frameOf:@"microscope.pad.1.chip"];
    NSRect p10 = [self frameOf:@"microscope.pad.10.chip"];
    if (NSIsEmptyRect(p0) || NSIsEmptyRect(p1) || NSIsEmptyRect(p10)) return NO;
    // SQ-01 chip pads used for calibration are at (-1.8,-1.47), (+1.8,-1.47) and (-1.8,+1.47) mm.
    self.microScaleX = (NSMidX(p1) - NSMidX(p0)) / 3.6;
    // The microscope maps model +y upward on screen, so p10 (+1.47) sits above p0.
    self.microScaleY = (NSMidY(p10) - NSMidY(p0)) / 2.94;
    if (fabs(self.microScaleX) < 0.5 || fabs(self.microScaleY) < 0.5) return NO;
    self.microCenterScreen = NSMakePoint(NSMidX(p0) + 1.8 * self.microScaleX,
                                         NSMidY(p0) + 1.47 * self.microScaleY);
    self.microCalibrated = YES;
    return YES;
}

- (BOOL)hasMicroCalibration {
    return self.microCalibrated;
}

- (NSPoint)screenPointForCalibratedMMX:(double)x y:(double)y {
    return NSMakePoint(self.microCenterScreen.x + x * self.microScaleX,
                       self.microCenterScreen.y - y * self.microScaleY);
}

- (void)clickCalibratedMicroscopeAtMMX:(double)x y:(double)y {
    XCTAssertTrue(self.microCalibrated, @"Microscope calibration missing; call -calibrateMicroscope on SQ-01 first");
    NSPoint screen = [self screenPointForCalibratedMMX:x y:y];
    NSRect win = self.app.windows[@"Bonding Machine"].frame;
    [self clickWindowX:screen.x - NSMinX(win) y:screen.y - NSMinY(win)];
}

- (void)clickMicroscopeAtMMX:(double)x y:(double)y {
    XCTAssertTrue([self calibrateMicroscope], @"Microscope pads unavailable for calibration");
    [self clickCalibratedMicroscopeAtMMX:x y:y];
}

#pragma mark - Files

- (NSString *)documentsFileNamed:(NSString *)name {
    // The app under test is not sandboxed, so it saves into the real user's
    // Documents folder. The runner is sandboxed and NSHomeDirectory* resolve
    // to its container, so read the real home from the passwd database.
    NSString *home = NSHomeDirectory();
    struct passwd *pw = getpwuid(getuid());
    if (pw != NULL && pw->pw_dir != NULL) home = [NSString stringWithUTF8String:pw->pw_dir];
    return [home stringByAppendingPathComponent:[@"Documents" stringByAppendingPathComponent:name]];
}

- (void)removeDocumentsFileNamed:(NSString *)name {
    NSString *path = [self documentsFileNamed:name];
    [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
}

- (BOOL)fileExistsAtPath:(NSString *)path {
    return [[NSFileManager defaultManager] fileExistsAtPath:path];
}

- (NSInteger)lineCountAtPath:(NSString *)path {
    NSString *text = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:NULL];
    if (!text) return 0;
    NSInteger newlines = 0;
    for (NSUInteger i = 0; i < text.length; i++) if ([text characterAtIndex:i] == '\n') newlines++;
    if (text.length > 0 && ![text hasSuffix:@"\n"]) newlines++;
    return newlines;
}

@end
