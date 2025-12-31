#import <Cocoa/Cocoa.h>
#import "BMSimulationEngine.h"

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, BMFreeformTool) {
    BMFreeformToolSelect = 0,
    BMFreeformToolPlace,
    BMFreeformToolRemove
};

@interface BMMicroscopeView : NSView
@property (nonatomic, weak, nullable) BMSimulationEngine *engine;
@property (nonatomic, assign) CGFloat zoom;      // optical magnification, 28–120, default 45
@property (nonatomic, assign) BOOL showHUD;
@property (nonatomic, assign) CGFloat focus;     // 0..1, 1 = sharp
@property (nonatomic, assign) BMFreeformTool freeformTool;
@property (nonatomic, copy, nullable) void (^onFreeformMessage)(NSString *message);
@property (nonatomic, copy, nullable) void (^onFreeformToolChange)(BMFreeformTool tool);
- (void)tick:(NSTimeInterval)dt;
- (void)resetView;

// Freeform practice controls
- (BOOL)isFreeformActive;
- (NSRect)freeformToolbarRect;
- (NSRect)toolbarRectForTool:(BMFreeformTool)tool;
- (BOOL)handleFreeformClickAtViewPoint:(NSPoint)viewPoint;
- (NSString *)placementIssueAtViewPoint:(NSPoint)viewPoint;
- (BOOL)toolbarVisible;
@end

NS_ASSUME_NONNULL_END
