#import <Cocoa/Cocoa.h>
#import "BMSimulationEngine.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMInspectionViewController : NSViewController
@property (nonatomic, weak, nullable) BMSimulationEngine *engine;
@property (nonatomic, copy, nullable) void (^onToast)(NSString *message);
@property (nonatomic, copy, nullable) void (^onExportCSV)(void);
- (void)refresh;
- (void)tick:(NSTimeInterval)dt;
- (void)selectBondAtIndex:(NSInteger)index;
- (void)resetSelection;
@end

NS_ASSUME_NONNULL_END
