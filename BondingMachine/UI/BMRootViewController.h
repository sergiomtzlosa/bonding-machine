#import <Cocoa/Cocoa.h>
#import "BMSimulationEngine.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMRootViewController : NSViewController
@property (nonatomic, weak, nullable) NSWindow *hostWindow;
@property (nonatomic, assign) NSInteger selectedTab;
@property (nonatomic, assign) BOOL focusMode;
@property (nonatomic, assign) BOOL logVisible;
@property (nonatomic, assign, readonly) BOOL screenshotMode;
@property (nonatomic, strong, readonly) BMSimulationEngine *engine;

- (instancetype)initWithScreenshotMode:(BOOL)screenshotMode;

- (void)loadDemoLot;
- (void)startNewSession;
- (void)replaceSessionForScreenshot:(BMSession *)session;
- (void)setSelectedTab:(NSInteger)tab animated:(BOOL)animated;
- (void)toggleFocusMode;
- (void)refreshAll;
- (void)showToast:(NSString *)message;

// Screenshot / demo helpers
- (void)prepareMachineSnapshotForExport;
- (void)inspectionSelectBondAtIndex:(NSInteger)index;
- (void)recipesSelectRecipeWithIdentifier:(NSString *)identifier;

// Menu and toolbar actions
- (IBAction)newSession:(nullable id)sender;
- (IBAction)loadDemoLot:(nullable id)sender;
- (IBAction)showMachine:(nullable id)sender;
- (IBAction)showBonder:(nullable id)sender;
- (IBAction)showInspection:(nullable id)sender;
- (IBAction)showCryostat:(nullable id)sender;
- (IBAction)showRecipes:(nullable id)sender;
- (IBAction)toggleFocusMode:(nullable id)sender;
- (IBAction)toggleLog:(nullable id)sender;
- (IBAction)powerKey:(nullable id)sender;
- (IBAction)toggleVacuum:(nullable id)sender;
- (IBAction)toggleHeater:(nullable id)sender;
- (IBAction)ultrasonicTest:(nullable id)sender;
- (IBAction)abortBond:(nullable id)sender;
- (IBAction)emergencyStop:(nullable id)sender;
- (IBAction)resetEstop:(nullable id)sender;
- (IBAction)clearFault:(nullable id)sender;
- (IBAction)exportBondLog:(nullable id)sender;
- (IBAction)showAbout:(nullable id)sender;
- (IBAction)showPreferences:(nullable id)sender;
- (IBAction)showHelp:(nullable id)sender;
- (IBAction)showShortcuts:(nullable id)sender;
- (IBAction)showSimulationGuide:(nullable id)sender;
@end

NS_ASSUME_NONNULL_END
