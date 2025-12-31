#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

/// Virtual accessibility element used to expose custom-drawn UI regions to
/// assistive technologies and to XCUITest. Frames are expressed in screen
/// coordinates (bottom-left origin), matching NSAccessibilityElement.
@interface BMAccessibilityElement : NSAccessibilityElement
@property (nonatomic, copy, nullable) NSString *bmRole;
@property (nonatomic, copy, nullable) NSString *bmLabel;
@property (nonatomic, copy, nullable) NSString *bmIdentifier;
@property (nonatomic, strong, nullable) id bmValue;
@property (nonatomic, assign) BOOL bmEnabled;
@property (nonatomic, assign) NSRect bmFrame;
@property (nonatomic, copy, nullable) BOOL (^bmPressHandler)(void);
@property (nonatomic, copy, nullable) BOOL (^bmIncrementHandler)(void);
@property (nonatomic, copy, nullable) BOOL (^bmDecrementHandler)(void);
@property (nonatomic, copy, nullable) NSString *bmHelp;
@end

/// Converts a rect in `view`'s local coordinates into screen coordinates.
NSRect BMScreenRectFromViewRect(NSView * _Nullable view, NSRect localRect);

/// Creates a virtual element. `identifier` and `label` may be nil when not needed.
BMAccessibilityElement *BMMakeAXElement(NSString *role, NSString * _Nullable label, NSString * _Nullable identifier, NSRect screenFrame);

/// Creates a pressable virtual button. The handler runs on the main thread.
BMAccessibilityElement *BMMakeAXButton(NSString * _Nullable label, NSString * _Nullable identifier, NSRect screenFrame, BOOL (^ _Nullable handler)(void));

/// Creates a non-interactive static-text element whose value is `text`.
BMAccessibilityElement *BMMakeAXStaticText(NSString * _Nullable text, NSString * _Nullable identifier, NSRect screenFrame);

/// Creates a static-text element with a distinct label and value.
BMAccessibilityElement *BMMakeAXStaticTextLabeled(NSString *label, NSString * _Nullable value, NSString * _Nullable identifier, NSRect screenFrame);

/// Returns all real subviews of `view` that participate in accessibility
/// (either accessibility elements or views exposing children).
NSArray *BMAccessibilityRealChildren(NSView *view);

/// Stores the latest virtual children returned by a container view so AppKit
/// keeps them alive and accessibility hit-testing can resolve them. Existing
/// virtual elements are reused and updated in place so their AX identity stays
/// stable across calls. Returns the array the view should return from
/// -accessibilityChildren.
NSArray *BMAccessibilityCacheChildren(NSView *view, NSArray *children);

/// Returns the virtual child whose screen frame contains `screenPoint`, or nil.
/// Also refreshes the cache by calling `accessibilityChildren` when needed.
id _Nullable BMAccessibilityVirtualHitTest(NSView *view, NSPoint screenPoint);

/// Sets the accessibility identifier on a real view / control.
void BMSetAXIdentifier(NSView *view, NSString *identifier);

NS_ASSUME_NONNULL_END
