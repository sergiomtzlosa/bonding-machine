#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@interface BMTopBarView : NSView
@property (nonatomic, assign) NSInteger selectedTab;
@property (nonatomic, assign) BOOL focusMode;
@property (nonatomic, assign) BOOL screenshotMode;
@property (nonatomic, copy) NSString *clockText;
@property (nonatomic, copy) NSString *operatorName;
@property (nonatomic, copy, nullable) void (^onSelectTab)(NSInteger tab);
@property (nonatomic, copy, nullable) void (^onFocus)(void);
@property (nonatomic, copy, nullable) void (^onPreferences)(void);
@property (nonatomic, copy, nullable) void (^onHelp)(void);
+ (NSArray<NSString *> *)tabTitles;
@end

NS_ASSUME_NONNULL_END
