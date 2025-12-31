#import <Foundation/Foundation.h>
#import "BMModel.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMStore : NSObject

+ (instancetype)shared;

/// Removes saved user recipes and preference overrides. Does not instantiate the store.
+ (void)resetPersistedData;

@property (nonatomic, strong, readonly) NSMutableArray<BMRecipe *> *userRecipes;

- (void)addUserRecipe:(BMRecipe *)recipe;
- (void)saveUserRecipes;

@property (nonatomic, assign) BOOL guidedHints;
@property (nonatomic, assign) BOOL reducedMotion;
@property (nonatomic, assign) BOOL soundEnabled;
@property (nonatomic, assign) BOOL imperialUnits;

- (void)resetPreferences;

@end

NS_ASSUME_NONNULL_END
