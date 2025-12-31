#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@interface BMToastView : NSView
@property (nonatomic, copy, readonly) NSString *message;
- (void)showMessage:(nullable NSString *)message duration:(NSTimeInterval)duration;
@end

NS_ASSUME_NONNULL_END
