#import "BMStore.h"

static NSString *BMStoreDirectory(void) {
    NSArray<NSString *> *paths = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES);
    NSString *base = paths.firstObject ?: [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support"];
    NSString *dir = [base stringByAppendingPathComponent:@"Bonding Machine"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}

static NSString *BMRecipesPath(void) {
    return [BMStoreDirectory() stringByAppendingPathComponent:@"recipes.json"];
}

static NSDictionary *BMRecipeToDictionary(BMRecipe *r) {
    return @{
        @"identifier": r.identifier ?: @"",
        @"name": r.name ?: @"",
        @"summary": r.summary ?: @"",
        @"wireDiameterUM": @(r.wireDiameterUM),
        @"wireMaterial": r.wireMaterial ?: @"Al",
        @"power1": @(r.power1), @"time1": @(r.time1), @"force1": @(r.force1),
        @"power2": @(r.power2), @"time2": @(r.time2), @"force2": @(r.force2),
        @"stageTempC": @(r.stageTempC),
        @"loopHeightMil": @(r.loopHeightMil),
        @"tailMil": @(r.tailMil),
        @"pullbackPct": @(r.pullbackPct),
        @"rampEnabled": @(r.rampEnabled),
        @"rampMS": @(r.rampMS),
        @"highPower": @(r.highPower),
        @"stitchMode": r.stitchMode ?: @"1-2-2",
        @"stitchEnabled": @(r.stitchEnabled),
    };
}

static BMRecipe *BMRecipeFromDictionary(NSDictionary *d) {
    BMRecipe *r = [[BMRecipe alloc] init];
    r.identifier = [d[@"identifier"] isKindOfClass:NSString.class] ? d[@"identifier"] : [[NSUUID UUID] UUIDString];
    r.name = [d[@"name"] isKindOfClass:NSString.class] ? d[@"name"] : @"Custom recipe";
    r.summary = [d[@"summary"] isKindOfClass:NSString.class] ? d[@"summary"] : @"";
    r.wireDiameterUM = [d[@"wireDiameterUM"] doubleValue] ?: 25.0;
    r.wireMaterial = [d[@"wireMaterial"] isKindOfClass:NSString.class] ? d[@"wireMaterial"] : @"Al";
    r.power1 = [d[@"power1"] doubleValue] ?: 0.55;
    r.time1 = [d[@"time1"] doubleValue] ?: 45.0;
    r.force1 = [d[@"force1"] doubleValue] ?: 45.0;
    r.power2 = [d[@"power2"] doubleValue] ?: 0.48;
    r.time2 = [d[@"time2"] doubleValue] ?: 40.0;
    r.force2 = [d[@"force2"] doubleValue] ?: 40.0;
    r.stageTempC = [d[@"stageTempC"] doubleValue] ?: 120.0;
    r.loopHeightMil = [d[@"loopHeightMil"] doubleValue] ?: 8.0;
    r.tailMil = [d[@"tailMil"] doubleValue] ?: 6.0;
    r.pullbackPct = [d[@"pullbackPct"] doubleValue] ?: 35.0;
    r.rampEnabled = d[@"rampEnabled"] ? [d[@"rampEnabled"] boolValue] : YES;
    r.rampMS = [d[@"rampMS"] doubleValue] ?: 60.0;
    r.highPower = [d[@"highPower"] boolValue];
    r.stitchMode = [d[@"stitchMode"] isKindOfClass:NSString.class] ? d[@"stitchMode"] : @"1-2-2";
    r.stitchEnabled = [d[@"stitchEnabled"] boolValue];
    r.builtIn = NO;
    [r clampToLimits];
    return r;
}

@implementation BMStore

static BMStore *BMSharedStore = nil;

+ (instancetype)shared {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        BMSharedStore = [[BMStore alloc] init];
    });
    return BMSharedStore;
}

+ (void)resetPersistedData {
    [[NSFileManager defaultManager] removeItemAtPath:BMRecipesPath() error:nil];
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d removeObjectForKey:@"bm.guidedHints"];
    [d removeObjectForKey:@"bm.reducedMotion"];
    [d removeObjectForKey:@"bm.sound"];
    [d removeObjectForKey:@"bm.imperial"];
    if (BMSharedStore) {
        [BMSharedStore.userRecipes removeAllObjects];
        BMSharedStore->_guidedHints = YES;
        BMSharedStore->_reducedMotion = NO;
        BMSharedStore->_soundEnabled = YES;
        BMSharedStore->_imperialUnits = NO;
    }
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _userRecipes = [NSMutableArray array];
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        _guidedHints = [d objectForKey:@"bm.guidedHints"] ? [d boolForKey:@"bm.guidedHints"] : YES;
        _reducedMotion = [d boolForKey:@"bm.reducedMotion"];
        _soundEnabled = [d objectForKey:@"bm.sound"] ? [d boolForKey:@"bm.sound"] : YES;
        _imperialUnits = [d boolForKey:@"bm.imperial"];
        [self loadUserRecipes];
    }
    return self;
}

- (void)loadUserRecipes {
    NSData *data = [NSData dataWithContentsOfFile:BMRecipesPath()];
    if (!data) return;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![obj isKindOfClass:NSArray.class]) return;
    for (id item in (NSArray *)obj) {
        if (![item isKindOfClass:NSDictionary.class]) continue;
        BMRecipe *r = BMRecipeFromDictionary(item);
        [self.userRecipes addObject:r];
    }
}

- (void)addUserRecipe:(BMRecipe *)recipe {
    if (!recipe) return;
    NSUInteger existing = [self.userRecipes indexOfObjectPassingTest:^BOOL(BMRecipe *obj, NSUInteger idx, BOOL *stop) {
        return [obj.identifier isEqualToString:recipe.identifier];
    }];
    if (existing == NSNotFound) {
        [self.userRecipes addObject:recipe];
    } else {
        [self.userRecipes replaceObjectAtIndex:existing withObject:recipe];
    }
    [self saveUserRecipes];
}

- (void)saveUserRecipes {
    NSMutableArray *arr = [NSMutableArray array];
    for (BMRecipe *r in self.userRecipes) [arr addObject:BMRecipeToDictionary(r)];
    NSData *data = [NSJSONSerialization dataWithJSONObject:arr options:NSJSONWritingPrettyPrinted error:nil];
    if (data) [data writeToFile:BMRecipesPath() atomically:YES];
}

- (void)setGuidedHints:(BOOL)guidedHints { _guidedHints = guidedHints; [[NSUserDefaults standardUserDefaults] setBool:guidedHints forKey:@"bm.guidedHints"]; }
- (void)setReducedMotion:(BOOL)reducedMotion { _reducedMotion = reducedMotion; [[NSUserDefaults standardUserDefaults] setBool:reducedMotion forKey:@"bm.reducedMotion"]; }
- (void)setSoundEnabled:(BOOL)soundEnabled { _soundEnabled = soundEnabled; [[NSUserDefaults standardUserDefaults] setBool:soundEnabled forKey:@"bm.sound"]; }
- (void)setImperialUnits:(BOOL)imperialUnits { _imperialUnits = imperialUnits; [[NSUserDefaults standardUserDefaults] setBool:imperialUnits forKey:@"bm.imperial"]; }

- (void)resetPreferences {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d removeObjectForKey:@"bm.guidedHints"];
    [d removeObjectForKey:@"bm.reducedMotion"];
    [d removeObjectForKey:@"bm.sound"];
    [d removeObjectForKey:@"bm.imperial"];
    _guidedHints = YES;
    _reducedMotion = NO;
    _soundEnabled = YES;
    _imperialUnits = NO;
}

@end
