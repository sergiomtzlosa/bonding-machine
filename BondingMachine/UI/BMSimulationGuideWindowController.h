#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

/// Modeless "Simulation Guide" window: a step-by-step table (Step / Action /
/// What happens) that walks a new user through a full demo session. Replaces
/// the old plain-text alert.
@interface BMSimulationGuideWindowController : NSWindowController <NSTableViewDataSource, NSTableViewDelegate>

@property (nonatomic, strong, readonly) NSTableView *guideTable;
/// Workflow rows: @{ @"step": @(n), @"action": …, @"detail": … }.
@property (nonatomic, copy, readonly) NSArray<NSDictionary<NSString *, id> *> *steps;

+ (instancetype)sharedController;
+ (void)showGuideWindow;

/// Flat row model for the table (same dictionaries as `steps`).
- (NSArray<NSDictionary<NSString *, id> *> *)rowsForDisplay;

/// Dismisses the window (backing the Done button).
- (void)closeGuide:(nullable id)sender;

@end

NS_ASSUME_NONNULL_END