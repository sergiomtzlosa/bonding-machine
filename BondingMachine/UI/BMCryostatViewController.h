#import <Cocoa/Cocoa.h>
#import "BMSimulationEngine.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMCryostatViewController : NSViewController
@property (nonatomic, weak, nullable) BMSimulationEngine *engine;
@property (nonatomic, copy, nullable) void (^onToast)(NSString *message);
@property (nonatomic, copy, nullable) void (^onReturnToBonder)(void);
- (void)refresh;
- (void)tick:(NSTimeInterval)dt;
- (void)resetForNewSession;
@end

NS_ASSUME_NONNULL_END
