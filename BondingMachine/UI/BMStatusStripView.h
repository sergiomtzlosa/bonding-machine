#import <Cocoa/Cocoa.h>
#import "BMSimulationEngine.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMStatusStripView : NSView
@property (nonatomic, weak, nullable) BMSimulationEngine *engine;
@property (nonatomic, copy) NSString *clockText;
@property (nonatomic, assign) BOOL guidedHints;
@end

NS_ASSUME_NONNULL_END
