#import <Cocoa/Cocoa.h>
#import "BMSimulationEngine.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMRecipesViewController : NSViewController
@property (nonatomic, weak, nullable) BMSimulationEngine *engine;
@property (nonatomic, copy, nullable) void (^onToast)(NSString *message);
- (void)refresh;
- (void)selectRecipeWithIdentifier:(NSString *)identifier;
@end

NS_ASSUME_NONNULL_END
