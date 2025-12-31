#import <Cocoa/Cocoa.h>
#import "BMTheme.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMLEDDisplay : NSView
@property (nonatomic, copy, nullable) NSString *text;
@property (nonatomic, copy, nullable) NSString *unit;
@property (nonatomic, strong, nullable) NSColor *accent;
@property (nonatomic, assign) BOOL enabled;
@property (nonatomic, assign) NSInteger digitCount;
- (instancetype)initWithDigits:(NSInteger)digits unit:(nullable NSString *)unit accent:(nullable NSColor *)accent;
- (void)setText:(nullable NSString *)text;
@end

@interface BMKnob : NSView
@property (nonatomic, assign) CGFloat value;
@property (nonatomic, assign) CGFloat minValue;
@property (nonatomic, assign) CGFloat maxValue;
@property (nonatomic, assign) CGFloat step;
@property (nonatomic, assign) CGFloat defaultValue;
@property (nonatomic, assign) CGFloat fineStep;
@property (nonatomic, assign) BOOL enabled;
@property (nonatomic, assign, readonly) BOOL tracking;
@property (nonatomic, strong, nullable) NSColor *accent;
@property (nonatomic, copy, nullable) void (^onChange)(CGFloat value);
- (void)setValue:(CGFloat)value notify:(BOOL)notify;
@end

@interface BMToggleSwitch : NSView
@property (nonatomic, assign) BOOL on;
@property (nonatomic, assign) BOOL enabled;
@property (nonatomic, strong) NSColor *accent;
@property (nonatomic, copy, nullable) void (^onChange)(BOOL on);
- (void)setOn:(BOOL)on notify:(BOOL)notify;
@end

typedef NS_ENUM(NSInteger, BMPushButtonStyle) {
    BMPushButtonStyleDark = 0,
    BMPushButtonStylePrimary,
    BMPushButtonStyleDanger,
    BMPushButtonStyleGhost,
    BMPushButtonStyleCyan
};

@interface BMPushButton : NSView
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy, nullable) NSString *subtitle;
@property (nonatomic, assign) BMPushButtonStyle style;
@property (nonatomic, assign) BOOL enabled;
@property (nonatomic, assign) BOOL holdBehavior;
@property (nonatomic, assign, readonly) BOOL pressed;
@property (nonatomic, copy, nullable) void (^onPress)(void);
@property (nonatomic, copy, nullable) void (^onHoldBegan)(void);
@property (nonatomic, copy, nullable) void (^onHoldEnded)(void);
- (instancetype)initWithTitle:(NSString *)title style:(BMPushButtonStyle)style;
@end

@interface BMRotarySwitch : NSView
@property (nonatomic, copy, nullable) NSArray<NSString *> *positions;
@property (nonatomic, assign) NSInteger selectedIndex;
@property (nonatomic, assign) BOOL enabled;
@property (nonatomic, strong, nullable) NSColor *accent;
@property (nonatomic, copy, nullable) void (^onChange)(NSInteger index);
- (instancetype)initWithPositions:(nullable NSArray<NSString *> *)positions;
@end

@interface BMLamp : NSView
@property (nonatomic, strong, nullable) NSColor *color;
@property (nonatomic, assign) BOOL on;
- (instancetype)initWithColor:(nullable NSColor *)color;
@end

@interface BMAnalogMeter : NSView
@property (nonatomic, assign) CGFloat value; // 0..1
@property (nonatomic, assign) CGFloat minValue;
@property (nonatomic, assign) CGFloat maxValue;
@property (nonatomic, copy) NSString *label;
@property (nonatomic, copy) NSString *unit;
@property (nonatomic, assign) NSInteger decimals;
@property (nonatomic, strong) NSColor *accent;
@end

@interface BMSegmentedBar : NSView
@property (nonatomic, assign) CGFloat value; // 0..1
@property (nonatomic, assign) NSInteger segments;
@property (nonatomic, strong, nullable) NSColor *color;
- (instancetype)initWithSegments:(NSInteger)segments color:(nullable NSColor *)color;
@end

@interface BMPlotView : NSView
@property (nonatomic, copy, nullable) NSArray<NSNumber *> *xValues;
@property (nonatomic, copy, nullable) NSArray<NSNumber *> *yValues;
@property (nonatomic, copy, nullable) NSArray<NSNumber *> *y2Values;
@property (nonatomic, copy, nullable) NSString *title;
@property (nonatomic, copy, nullable) NSString *xLabel;
@property (nonatomic, copy, nullable) NSString *yLabel;
@property (nonatomic, copy, nullable) NSString *legend1;
@property (nonatomic, copy, nullable) NSString *legend2;
@property (nonatomic, assign) BOOL xLog;
@property (nonatomic, assign) BOOL yLog;
@property (nonatomic, assign) BOOL showFill;
@property (nonatomic, strong, nullable) NSColor *color1;
@property (nonatomic, strong, nullable) NSColor *color2;
@property (nonatomic, assign) CGFloat visibleFraction;
@property (nonatomic, copy, nullable) NSString *emptyText;
@end

@interface BMDonutView : NSView
@property (nonatomic, assign) CGFloat fraction; // 0..1
@property (nonatomic, copy, nullable) NSString *centerText;
@property (nonatomic, copy, nullable) NSString *caption;
@property (nonatomic, strong, nullable) NSColor *color;
@end

NS_ASSUME_NONNULL_END
