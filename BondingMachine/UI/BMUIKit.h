#import <Cocoa/Cocoa.h>
#import "BMTheme.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMFlippedView : NSView
@end

@interface BMInteractiveView : BMFlippedView
@property (nonatomic, copy, nullable) void (^onClick)(NSPoint point, NSEvent *event);
@property (nonatomic, copy, nullable) void (^onScroll)(NSEvent *event);
@property (nonatomic, copy, nullable) void (^onHover)(NSPoint point);
@end

@interface BMCardClipView : NSView
@end

void BMDrawWrappedText(NSString * _Nullable text, NSRect rect, NSFont * _Nullable font, NSColor * _Nullable color, NSTextAlignment align, CGFloat lineSpacing);
void BMDrawGlassCard(NSRect rect, CGFloat radius);
void BMDrawSectionLabel(NSString *text, NSRect rect, NSColor * _Nullable color);
void BMDrawGlassPanel(NSRect rect, CGFloat radius);
NSString *BMFormatClock(NSDate * _Nullable date);

/// Brings an auxiliary window (Help, About, Preferences) to the front. When
/// called from inside a mouse-down handler (e.g. a click on the top bar), the
/// presentation is deferred until the matching mouse-up has been processed so
/// the click cannot re-activate the main window and push the auxiliary window
/// behind it.
void BMPresentUtilityWindow(NSWindow * _Nullable window);

NS_ASSUME_NONNULL_END
