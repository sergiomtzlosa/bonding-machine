#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

/// Modeless help browser: a topic list on the left and rendered guidance on the right.
@interface BMHelpWindowController : NSWindowController

@property (nonatomic, assign, readonly) NSInteger selectedTopicIndex;
@property (nonatomic, copy, readonly) NSArray<NSString *> *topicTitles;
@property (nonatomic, strong, readonly) NSTableView *topicTable;
@property (nonatomic, strong, readonly) NSTextView *textView;
@property (nonatomic, strong, readonly) NSTextField *topicTitleLabel;

+ (instancetype)sharedHelpController;
+ (void)showHelpWindow;
+ (void)showHelpWindowSelectingTopic:(NSInteger)index;
+ (NSArray<NSString *> *)topicTitles;

- (void)selectTopic:(NSInteger)index;
- (NSString *)plainTextForTopic:(NSInteger)index;
- (NSString *)markdownForTopic:(NSInteger)index;
- (NSAttributedString *)attributedStringForMarkdown:(nullable NSString *)markdown;

/// Illustration referenced by a topic's `![caption](file.png)` directive, or nil.
- (nullable NSString *)imageNameForTopic:(NSInteger)index;
/// Caption that accompanies the topic illustration, or an empty string.
- (NSString *)imageCaptionForTopic:(NSInteger)index;
/// Loads the bundled illustration for a topic, or nil when the topic has none.
- (nullable NSImage *)imageForTopic:(NSInteger)index;
/// Numbered step texts (`1. ...`) in source order for a topic.
- (NSArray<NSString *> *)stepsForTopic:(NSInteger)index;
/// Looks up a Help illustration by base name (e.g. `help-bonder`) in the bundle.
+ (nullable NSImage *)helpImageNamed:(NSString *)name;

@end

NS_ASSUME_NONNULL_END
