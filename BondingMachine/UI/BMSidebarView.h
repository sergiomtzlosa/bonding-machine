#import <Cocoa/Cocoa.h>
#import "BMSimulationEngine.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMSidebarView : NSView
@property (nonatomic, weak, nullable) BMSimulationEngine *engine;
@property (nonatomic, assign) NSInteger highlightedSampleIndex;
@property (nonatomic, copy, nullable) void (^onRequestSample)(BMSample *sample);
@property (nonatomic, copy, nullable) void (^onUnloadSample)(void);
@property (nonatomic, copy, nullable) void (^onNewSession)(void);
@property (nonatomic, copy, nullable) void (^onLoadDemo)(void);
- (void)refresh;
@end

NS_ASSUME_NONNULL_END
