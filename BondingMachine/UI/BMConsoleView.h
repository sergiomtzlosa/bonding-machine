#import <Cocoa/Cocoa.h>
#import "BMSimulationEngine.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMConsoleView : NSView
@property (nonatomic, weak, nullable) BMSimulationEngine *engine;
@property (nonatomic, copy, nullable) void (^onRecipeChanged)(void);
@property (nonatomic, copy, nullable) void (^onToast)(NSString *message);
- (void)refresh;
- (void)tick;
@end

NS_ASSUME_NONNULL_END
