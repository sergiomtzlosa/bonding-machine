#import <XCTest/XCTest.h>

NS_ASSUME_NONNULL_BEGIN

/// Shared launch, lookup and polling helpers for the UI test suite.
@interface BMUITestCase : XCTestCase
@property (nonatomic, strong, nullable) XCUIApplication *app;

/// Launches the real built app with a clean store and a centred window.
- (XCUIApplication *)launchCleanApp;
/// Terminates the app (called from -tearDown).
- (void)terminateApp;

/// Pauses the test thread for a short, deliberate interval.
- (void)pause:(NSTimeInterval)seconds;
/// Polls a predicate until it is true or the timeout elapses.
- (BOOL)waitUntil:(BOOL (^)(void))predicate timeout:(NSTimeInterval)timeout;

/// Element lookup across every element type, plus typed convenience wrappers.
- (XCUIElement *)anyEl:(NSString *)identifier;
- (XCUIElement *)buttonEl:(NSString *)identifier;
- (XCUIElement *)staticTextEl:(NSString *)identifier;
- (XCUIElement *)checkBoxEl:(NSString *)identifier;
- (XCUIElement *)sliderEl:(NSString *)identifier;
- (XCUIElement *)textViewEl:(NSString *)identifier;
- (XCUIElement *)windowEl:(NSString *)title;

/// Value helpers. A nil value is reported as an empty string.
- (NSString *)stringForValue:(nullable id)value;
- (NSString *)valueOf:(NSString *)identifier;
- (NSString *)labelOf:(NSString *)identifier;
- (NSString *)textOf:(NSString *)identifier;
- (double)numericValueOf:(NSString *)identifier;

/// Frame in screen coordinates (AX frames use a top-left origin).
- (NSRect)frameOf:(NSString *)identifier;

/// Polling assertions.
- (BOOL)waitForValue:(NSString *)expected ident:(NSString *)identifier timeout:(NSTimeInterval)timeout;
- (BOOL)waitForValueContaining:(NSString *)substring ident:(NSString *)identifier timeout:(NSTimeInterval)timeout;
- (BOOL)waitForLabel:(NSString *)expected ident:(NSString *)identifier timeout:(NSTimeInterval)timeout;
- (BOOL)waitForLabelContaining:(NSString *)substring ident:(NSString *)identifier timeout:(NSTimeInterval)timeout;
- (BOOL)waitForNumericValue:(double)expected ident:(NSString *)identifier tolerance:(double)tolerance timeout:(NSTimeInterval)timeout;
- (BOOL)waitForEnabled:(BOOL)enabled ident:(NSString *)identifier timeout:(NSTimeInterval)timeout;
- (BOOL)waitForExists:(NSString *)identifier timeout:(NSTimeInterval)timeout;
- (BOOL)waitForGone:(NSString *)identifier timeout:(NSTimeInterval)timeout;
- (BOOL)waitForState:(NSString *)state timeout:(NSTimeInterval)timeout;
- (BOOL)waitForToastContaining:(NSString *)substring timeout:(NSTimeInterval)timeout;
- (void)assertValue:(NSString *)expected ident:(NSString *)identifier;
- (void)assertValueContains:(NSString *)substring ident:(NSString *)identifier;
- (void)assertLabel:(NSString *)expected ident:(NSString *)identifier;
- (void)assertLabelContaining:(NSString *)substring ident:(NSString *)identifier;
- (void)assertExists:(NSString *)identifier;
- (void)assertGone:(NSString *)identifier;
- (void)assertEnabled:(BOOL)enabled ident:(NSString *)identifier;

/// Common interactions.
- (void)click:(NSString *)identifier;
- (void)clickNormalizedOffset:(CGVector)offset inElement:(NSString *)identifier;
- (void)clickWindowX:(CGFloat)x y:(CGFloat)y;
- (void)toggleNativeCheckBox:(NSString *)identifier;
- (void)selectTab:(NSString *)tab;
- (void)holdLever;
- (void)shortHoldLever;
- (void)nudgeKnob:(NSString *)identifier key:(NSString *)key times:(NSInteger)times;
- (void)clickSheetButton:(BOOL)primary;
- (void)pressKey:(NSString *)key modifiers:(XCUIKeyModifierFlags)modifiers;
- (void)clickMenu:(NSArray<NSString *> *)titles;

/// Menu inspection. Opens the menu bar item, checks for the item (and whether
/// it is enabled), then dismisses the menu with Escape.
- (BOOL)menuHasItem:(NSString *)title inMenu:(NSString *)menuTitle;
- (BOOL)menuItemEnabled:(NSString *)title inMenu:(NSString *)menuTitle;

/// Sends a mouse-wheel event at a window-relative point (top-left origin).
- (void)scrollWindowAtX:(CGFloat)x y:(CGFloat)y deltaY:(CGFloat)deltaY;

/// Microscope geometry. Call -calibrateMicroscope immediately before clicking
/// so the mapping reflects the current pan and zoom.
- (BOOL)calibrateMicroscope;
- (void)clickMicroscopeAtMMX:(double)x y:(double)y;
/// Uses the mapping captured by the last -calibrateMicroscope call. Useful
/// after swapping in a sample whose pads cannot be used for calibration.
- (BOOL)hasMicroCalibration;
- (void)clickCalibratedMicroscopeAtMMX:(double)x y:(double)y;
- (NSPoint)screenPointForCalibratedMMX:(double)x y:(double)y;

/// Bond log CSV helpers. The app is not sandboxed and saves to ~/Documents by
/// default in the UI-test environment.
- (NSString *)documentsFileNamed:(NSString *)name;
- (void)removeDocumentsFileNamed:(NSString *)name;
- (BOOL)fileExistsAtPath:(NSString *)path;
- (NSInteger)lineCountAtPath:(NSString *)path;

@end

NS_ASSUME_NONNULL_END
