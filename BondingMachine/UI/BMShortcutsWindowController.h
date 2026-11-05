#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

/// Modeless "Keyboard Shortcuts" window: a two-column table (Keys / Action)
/// grouped into sections. Replaces the old plain-text alert.
@interface BMShortcutsWindowController : NSWindowController <NSTableViewDataSource, NSTableViewDelegate>

@property (nonatomic, strong, readonly) NSTableView *shortcutsTable;
/// Section groups: each entry is @{ @"title": …, @"rows": @[ @[keys, action], … ] }.
@property (nonatomic, copy, readonly) NSArray<NSDictionary<NSString *, id> *> *sections;

+ (instancetype)sharedController;
+ (void)showShortcutsWindow;

/// Flat row model for the table: section header rows interleaved with item rows.
- (NSArray<NSDictionary<NSString *, id> *> *)rowsForDisplay;

/// Dismisses the window (backing the Done button).
- (void)closeShortcuts:(nullable id)sender;

@end

NS_ASSUME_NONNULL_END