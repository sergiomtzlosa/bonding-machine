#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import "BMModel.h"

NS_ASSUME_NONNULL_BEGIN

@class BMSimulationEngine;

@protocol BMSimulationEngineDelegate <NSObject>
@optional
- (void)engineDidUpdate:(BMSimulationEngine *)engine;
- (void)engine:(BMSimulationEngine *)engine didAppendLog:(BMLogEntry *)entry;
@end

@interface BMSimulationEngine : NSObject

@property (nonatomic, weak, nullable) id<BMSimulationEngineDelegate> delegate;
@property (nonatomic, strong, nullable) BMSession *session;
@property (nonatomic, assign) BOOL sampleLoaded;

@property (nonatomic, assign) BMMachineState state;
@property (nonatomic, assign) BOOL powerOn;
@property (nonatomic, assign) BOOL vacuumOn;
@property (nonatomic, assign) BOOL heaterOn;
@property (nonatomic, assign) BOOL lampOn;
@property (nonatomic, assign) BOOL pllLocked;
@property (nonatomic, assign) BOOL estop;
@property (nonatomic, assign) CGFloat vacuumInHg;
@property (nonatomic, assign) CGFloat stageTempSet;
@property (nonatomic, assign) CGFloat stageTempActual;
@property (nonatomic, assign) CGFloat lampIntensity;
@property (nonatomic, assign) CGFloat spoolRemainingPct;
@property (nonatomic, assign) CGFloat toolLifePct;
@property (nonatomic, assign) NSInteger toolBondCount;
@property (nonatomic, assign) NSInteger toolLifeBonds;
@property (nonatomic, assign) CGFloat wireTailMil;

@property (nonatomic, assign) BOOL assistedStaging;
@property (nonatomic, assign) NSInteger selectedNetIndex;
@property (nonatomic, assign) NSInteger currentOrdinal;
@property (nonatomic, assign) CGFloat bondProgress;
@property (nonatomic, assign, readonly) NSTimeInterval bondElapsed;
@property (nonatomic, assign) CGFloat toolZ;
@property (nonatomic, assign) BOOL ultrasonicOn;
@property (nonatomic, assign) CGFloat scrubPhase;
@property (nonatomic, assign) BOOL bonding;
/// 0…1 progress of the clamp pull-back during the final bond of a net.
@property (nonatomic, assign) CGFloat severPull;
/// 1→0 decay envelope for the wire-sever flash shown right after the final bond.
@property (nonatomic, assign) CGFloat severFlash;
/// Seconds elapsed since the wire was severed (drives the settle wobble).
@property (nonatomic, assign) NSTimeInterval severAge;
/// The net whose wire was last severed; cleared once the flash has decayed.
@property (nonatomic, strong, nullable) BMNet *severedNet;
@property (nonatomic, assign) CGPoint toolPointMM;
@property (nonatomic, assign) CGPoint toolTargetMM;
@property (nonatomic, assign) CGFloat bootProgress;
@property (nonatomic, assign) CGFloat ultrasonicTestProgress;
@property (nonatomic, assign) CGFloat autoMoveProgress;
@property (nonatomic, assign) CGFloat resistanceMeasureProgress;

@property (nonatomic, assign) BMFaultCode faults;
@property (nonatomic, copy) NSString *statusMessage;
@property (nonatomic, copy) NSString *hintMessage;
@property (nonatomic, strong, nullable) BMBond *lastBond;

@property (nonatomic, assign) BOOL focusMode;
@property (nonatomic, assign) BOOL screenshotMode;

// Cryostat and experiment
@property (nonatomic, assign) BOOL cryostatRunning;
@property (nonatomic, assign) BOOL cryostatAtBase;
@property (nonatomic, assign) CGFloat cryostatTemperatureK;
@property (nonatomic, assign) CGFloat cryostatProgress;
@property (nonatomic, strong) NSArray<NSNumber *> *cryostatRTemperatures;
@property (nonatomic, strong) NSArray<NSNumber *> *cryostatRValues;
@property (nonatomic, strong) NSArray<NSNumber *> *experimentX;
@property (nonatomic, strong) NSArray<NSNumber *> *experimentY;
@property (nonatomic, strong) NSArray<NSNumber *> *experimentY2;
@property (nonatomic, copy) NSString *experimentTitle;
@property (nonatomic, copy) NSString *experimentXUnit;
@property (nonatomic, copy) NSString *experimentYUnit;
@property (nonatomic, assign) CGFloat experimentResult;
@property (nonatomic, copy) NSString *experimentResultText;
@property (nonatomic, copy) NSString *experimentStatus;
@property (nonatomic, assign) BOOL experimentComplete;

- (instancetype)initWithSession:(nullable BMSession *)session NS_DESIGNATED_INITIALIZER;
- (instancetype)init;

- (void)start;
- (void)stop;
- (void)advanceBy:(NSTimeInterval)dt;

- (void)powerKey;
- (void)toggleVacuum;
- (void)toggleHeater;
- (void)toggleLamp;
- (BOOL)loadSample:(nullable BMSample *)sample;
- (void)unloadSample;
- (void)applyRecipe:(nullable BMRecipe *)recipe;
- (void)loadSession:(nullable BMSession *)session;
- (void)selectNetAtIndex:(NSInteger)index;
- (BOOL)selectPad:(nullable BMPad *)pad;
- (BOOL)beginBond;
- (void)endBondHold;
- (void)abortBond;
- (void)emergencyStop;
- (void)resetEmergencyStop;
- (void)runUltrasonicTest;
- (nullable BMBond *)pullTestBond:(nullable BMBond *)bond;
- (void)measureResistance;
- (BOOL)startCooldown;
- (void)fastCool;
- (void)stopCooldown;
- (void)runExperiment;
- (void)clearFault;

- (BOOL)canBond;
- (NSString *)interlockReason;

// Freeform practice chip
- (BOOL)isFreeformSample;
- (nullable NSString *)nextFreeformLabel;
- (NSString *)freeformPlacementIssueAtPointMM:(CGPoint)mm;
- (BOOL)canAddFreeformContactAtPointMM:(CGPoint)mm;
- (BOOL)addFreeformContactAtPointMM:(CGPoint)mm;
- (BOOL)removeFreeformContactAtIndex:(NSInteger)index;
- (CGFloat)predictedQuality;
- (NSArray<NSNumber *> *)currentPattern;
- (nullable BMNet *)currentNet;
- (nullable BMPad *)currentTargetPad;
- (NSInteger)currentParameterSet;
- (BOOL)isCurrentBondFinal;
- (BOOL)allNetsClosed;
- (NSString *)stateText;
- (NSString *)gradeColorKeyForBond:(BMBond *)bond;

- (void)prepareFocusScene;
- (void)prepareCryostatDemo;
- (void)generateCryostatData;
- (void)generateExperimentData;

@end

NS_ASSUME_NONNULL_END
