#import <Cocoa/Cocoa.h>
#import "BMRootViewController.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMMainWindowController : NSWindowController
@property (nonatomic, strong, readonly) BMRootViewController *rootViewController;
- (instancetype)initWithScreenshotMode:(BOOL)screenshotMode;
@end

NS_ASSUME_NONNULL_END
