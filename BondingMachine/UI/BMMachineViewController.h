#import <Cocoa/Cocoa.h>
#import "BMSimulationEngine.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMMachineViewController : NSViewController
@property (nonatomic, weak, nullable) BMSimulationEngine *engine;
@property (nonatomic, copy, nullable) void (^onToast)(NSString *message);
/// YES when the 3D viewport is expanded over the bottom cards.
@property (nonatomic, assign, readonly, getter=isViewportFocused) BOOL viewportFocused;
/// Index of the machine part whose explanation is shown, or -1 when closed.
@property (nonatomic, assign) NSInteger selectedPartIndex;
- (void)refresh;
- (void)tick:(NSTimeInterval)dt;
- (void)setActive:(BOOL)active;
- (void)prepareSnapshotForExport;
- (void)selectPreset:(NSInteger)presetIndex;

// Viewport controls.
- (void)toggleViewportFocus;
- (void)setViewportFocused:(BOOL)focused;
- (void)zoomIn;
- (void)zoomOut;

// Part explanations (bond head, wedge tool, stage, spool, transducer, microscope).
- (NSInteger)partCount;
- (NSString *)titleForPart:(NSInteger)index;
- (NSString *)explanationForPart:(NSInteger)index;
- (NSString *)liveValueForPart:(NSInteger)index;
- (void)selectPart:(NSInteger)index;
- (void)clearSelectedPart;
@end

NS_ASSUME_NONNULL_END
