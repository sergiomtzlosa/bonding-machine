#import <Cocoa/Cocoa.h>

@class BMRootViewController;

NS_ASSUME_NONNULL_BEGIN

@interface BMScreenshotExporter : NSObject
- (instancetype)initWithRoot:(BMRootViewController *)root window:(NSWindow *)window;
- (void)runWithDirectory:(NSString *)directory completion:(void (^)(BOOL ok, NSArray<NSString *> *paths))completion;
@end

NS_ASSUME_NONNULL_END
