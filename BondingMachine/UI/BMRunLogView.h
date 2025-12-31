#import <Cocoa/Cocoa.h>
#import "BMSimulationEngine.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMRunLogView : NSView
@property (nonatomic, weak, nullable) BMSimulationEngine *engine;
@property (nonatomic, copy, nullable) void (^onSelectEntry)(BMLogEntry *entry);
- (void)refresh;
@end

NS_ASSUME_NONNULL_END
