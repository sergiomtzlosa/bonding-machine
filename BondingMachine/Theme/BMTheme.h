#import <Cocoa/Cocoa.h>
#import "BMModel.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMTheme : NSObject
+ (NSColor *)colorWithHex:(NSString *)hex;
+ (NSColor *)ink;
+ (NSColor *)graphite;
+ (NSColor *)panel;
+ (NSColor *)panelHi;
+ (NSColor *)hairline;
+ (NSColor *)aluminium;
+ (NSColor *)aluminiumDark;
+ (NSColor *)text;
+ (NSColor *)textDim;
+ (NSColor *)amber;
+ (NSColor *)amberDeep;
+ (NSColor *)cyan;
+ (NSColor *)green;
+ (NSColor *)red;
+ (NSColor *)orange;
+ (NSColor *)violet;
+ (NSColor *)gold;
+ (NSColor *)pcb;
+ (NSColor *)ceramic;
+ (NSColor *)siliconA;
+ (NSColor *)siliconB;

+ (NSFont *)displayFont:(CGFloat)size weight:(NSFontWeight)weight;
+ (NSFont *)textFont:(CGFloat)size weight:(NSFontWeight)weight;
+ (NSFont *)monoFont:(CGFloat)size weight:(NSFontWeight)weight;
+ (NSFont *)labelFont:(CGFloat)size;

+ (NSColor *)colorForGrade:(BMBondGrade)grade;
+ (NSColor *)colorForState:(BMMachineState)state;
+ (NSString *)hexForGrade:(BMBondGrade)grade;
@end

void BMFillRect(NSRect rect);
void BMFillRoundedRect(NSRect rect, CGFloat radius, NSColor * _Nullable fill, NSColor * _Nullable stroke, CGFloat lineWidth);
void BMFillGradient(NSRect rect, NSArray<NSColor *> *colors, CGFloat angle);
void BMDrawHairline(NSRect rect, NSColor *color);
void BMDrawText(NSString * _Nullable text, NSRect rect, NSFont * _Nullable font, NSColor * _Nullable color, NSTextAlignment align);
void BMDrawTrackingText(NSString * _Nullable text, NSRect rect, NSFont * _Nullable font, NSColor * _Nullable color, CGFloat tracking, NSTextAlignment align);
void BMDrawScrew(NSPoint center, CGFloat radius, CGFloat angle);
void BMDrawPanel(NSRect rect, CGFloat radius);
void BMDrawCard(NSRect rect, CGFloat radius, BOOL selected);
void BMDrawGlow(NSPoint center, CGFloat radius, NSColor *color, CGFloat alpha);
void BMDrawVignette(NSRect rect, CGFloat strength);
void BMDrawBrushedMetal(NSRect rect, CGFloat radius);
void BMDrawNoise(NSRect rect, CGFloat alpha);
NSImage *BMNoiseImage(void);
void BMDrawPill(NSString *text, NSRect rect, NSColor *color, NSFont *font, BOOL filled);
NSBezierPath *BMArcPath(NSPoint center, CGFloat radius, CGFloat startDeg, CGFloat endDeg, BOOL clockwise);

NS_ASSUME_NONNULL_END
