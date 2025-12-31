#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, BMSampleKind) {
    BMSampleKindSuperconducting = 0,
    BMSampleKindIII_V,
    BMSampleKindSilicon,
    BMSampleKindCalibration,
    BMSampleKindFreeform
};

typedef NS_ENUM(NSInteger, BMBondGrade) {
    BMBondGradeA = 0,
    BMBondGradeB,
    BMBondGradeC,
    BMBondGradeD,
    BMBondGradeF
};

typedef NS_ENUM(NSInteger, BMBreakMode) {
    BMBreakModeNone = 0,
    BMBreakModeWire,
    BMBreakModeHeel,
    BMBreakModeLift,
    BMBreakModeCrater
};

typedef NS_ENUM(NSInteger, BMMachineState) {
    BMMachineStateOff = 0,
    BMMachineStateBoot,
    BMMachineStateIdle,
    BMMachineStateStandby,
    BMMachineStateHeating,
    BMMachineStateReady,
    BMMachineStateFirstBond,
    BMMachineStateLooping,
    BMMachineStateSecondBond,
    BMMachineStateStitchBond,
    BMMachineStateComplete,
    BMMachineStateFault,
    BMMachineStateEmergencyStop,
    BMMachineStateCooling,
    BMMachineStateMeasuring
};

typedef NS_OPTIONS(NSInteger, BMFaultCode) {
    BMFaultCodeNone        = 0,
    BMFaultCodeVacuum      = 1 << 0,
    BMFaultCodeTemperature = 1 << 1,
    BMFaultCodeWire        = 1 << 2,
    BMFaultCodeTool        = 1 << 3,
    BMFaultCodeBond        = 1 << 4,
    BMFaultCodeEmergency   = 1 << 5,
    BMFaultCodeSpool       = 1 << 6
};

typedef NS_ENUM(NSInteger, BMLogKind) {
    BMLogKindInfo = 0,
    BMLogKindBond,
    BMLogKindFault,
    BMLogKindExperiment
};

@interface BMPad : NSObject
@property (nonatomic, copy) NSString *label;
@property (nonatomic, assign) CGPoint stagePoint; // millimetres relative to stage centre
@property (nonatomic, assign) CGFloat widthMM;
@property (nonatomic, assign) CGFloat heightMM;
@property (nonatomic, copy) NSString *metal;
@property (nonatomic, assign) BOOL lineSide;
@property (nonatomic, assign) NSInteger netIndex;
@property (nonatomic, assign) BOOL bonded;
@property (nonatomic, assign) CGFloat bondQuality;
@end

@interface BMBond : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, strong) NSDate *timestamp;
@property (nonatomic, assign) NSInteger netIndex;
@property (nonatomic, assign) NSInteger ordinal;
@property (nonatomic, assign) CGFloat power;
@property (nonatomic, assign) CGFloat timeMS;
@property (nonatomic, assign) CGFloat forceG;
@property (nonatomic, assign) CGFloat temperatureC;
@property (nonatomic, assign) CGFloat quality;
@property (nonatomic, assign) CGFloat strengthGF;
@property (nonatomic, assign) CGFloat resistanceMOhm;
@property (nonatomic, assign) CGFloat damage;
@property (nonatomic, assign) BMBondGrade grade;
@property (nonatomic, copy) NSString *defect;
@property (nonatomic, assign) BOOL pulled;
@property (nonatomic, assign) BMBreakMode breakMode;
@property (nonatomic, assign) BOOL stitch;
@property (nonatomic, assign) CGFloat predictedStrengthGF;
- (NSString *)gradeText;
- (NSString *)breakModeText;
@end

@interface BMNet : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, copy) NSString *label;
@property (nonatomic, assign) NSInteger index;
@property (nonatomic, strong) BMPad *chipPad;
@property (nonatomic, strong) BMPad *linePad;
@property (nonatomic, strong) BMPad *stitchPad;
@property (nonatomic, assign) BOOL closed;
@property (nonatomic, assign) CGFloat resistanceMOhm;
@property (nonatomic, strong) NSMutableArray<BMBond *> *bonds;
@property (nonatomic, assign) BOOL pullTested;
@property (nonatomic, assign) BOOL damaged;
@end

@interface BMRecipe : NSObject <NSCopying>
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *summary;
@property (nonatomic, assign) CGFloat wireDiameterUM;
@property (nonatomic, copy) NSString *wireMaterial;
@property (nonatomic, assign) CGFloat power1;
@property (nonatomic, assign) CGFloat time1;
@property (nonatomic, assign) CGFloat force1;
@property (nonatomic, assign) CGFloat power2;
@property (nonatomic, assign) CGFloat time2;
@property (nonatomic, assign) CGFloat force2;
@property (nonatomic, assign) CGFloat stageTempC;
@property (nonatomic, assign) CGFloat loopHeightMil;
@property (nonatomic, assign) CGFloat tailMil;
@property (nonatomic, assign) CGFloat pullbackPct;
@property (nonatomic, assign) BOOL rampEnabled;
@property (nonatomic, assign) CGFloat rampMS;
@property (nonatomic, assign) BOOL highPower;
@property (nonatomic, copy) NSString *stitchMode;
@property (nonatomic, assign) BOOL stitchEnabled;
@property (nonatomic, assign) BOOL builtIn;
- (void)clampToLimits;
- (NSArray<NSString *> *)validationWarnings;
- (NSString *)wireDescription;
@end

@interface BMSample : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic, copy) NSString *lot;
@property (nonatomic, assign) BMSampleKind kind;
@property (nonatomic, assign) CGFloat dieWidthMM;
@property (nonatomic, assign) CGFloat dieHeightMM;
@property (nonatomic, copy) NSString *padMetal;
@property (nonatomic, assign) CGFloat maxStageTempC;
@property (nonatomic, assign) BOOL fragile;
@property (nonatomic, assign) BOOL superconducting;
@property (nonatomic, assign) BOOL freeform;
@property (nonatomic, assign) CGFloat tcKelvin;
@property (nonatomic, assign) CGFloat baseTempK;
@property (nonatomic, copy) NSString *experimentName;
@property (nonatomic, copy) NSString *experimentUnit;
@property (nonatomic, copy) NSString *structure;
@property (nonatomic, copy) NSString *accentHex;
@property (nonatomic, copy) NSString *notes;
@property (nonatomic, strong) NSArray<BMNet *> *nets;
- (NSInteger)padCount;
- (NSInteger)closedNetCount;
- (NSString *)kindText;
- (NSString *)baseTemperatureText;
@end

@interface BMLogEntry : NSObject
@property (nonatomic, strong) NSDate *timestamp;
@property (nonatomic, assign) BMLogKind kind;
@property (nonatomic, copy) NSString *message;
@property (nonatomic, copy) NSString *netLabel;
@property (nonatomic, copy) NSString *gradeText;
@property (nonatomic, assign) CGFloat strengthGF;
@property (nonatomic, assign) CGFloat resistanceMOhm;
@end

@interface BMSession : NSObject
@property (nonatomic, strong) BMSample *sample;
@property (nonatomic, strong, nullable) BMRecipe *recipe;
@property (nonatomic, strong) NSMutableArray<BMBond *> *bonds;
@property (nonatomic, strong) NSMutableArray<BMLogEntry *> *log;
@property (nonatomic, strong) NSDate *startedAt;
@property (nonatomic, copy) NSString *operatorName;
@property (nonatomic, assign) BOOL demo;
- (NSInteger)goodBondCount;
- (NSInteger)closedNetCount;
- (CGFloat)yieldPercent;
- (CGFloat)averageQuality;
- (CGFloat)averageStrengthGF;
- (CGFloat)totalResistanceMOhm;
@end

@interface BMMachineLimits : NSObject
+ (CGFloat)minPowerLow;
+ (CGFloat)maxPowerLow;
+ (CGFloat)maxPowerHigh;
+ (CGFloat)minTimeMS;
+ (CGFloat)maxTimeMS;
+ (CGFloat)minForceG;
+ (CGFloat)maxForceG;
+ (CGFloat)minStageTempC;
+ (CGFloat)maxStageTempC;
+ (CGFloat)minWireUM;
+ (CGFloat)maxWireUM;
+ (CGFloat)minVacuumInHg;
+ (CGFloat)ambientC;
+ (CGFloat)zTravelMM;
+ (NSInteger)toolLifeBonds;
+ (NSInteger)maxFreeformContacts;
+ (CGFloat)freeformDieInsetMM;
+ (CGFloat)freeformMinSpacingMM;
+ (CGFloat)freeformChipPadWidthMM;
+ (CGFloat)freeformChipPadHeightMM;
+ (CGFloat)freeformStitchOffsetMM;
+ (CGFloat)freeformLineOffsetMM;
+ (CGFloat)clamp:(CGFloat)value min:(CGFloat)min max:(CGFloat)max;
+ (NSString *)stringFromTemperature:(CGFloat)celsius;
+ (NSString *)stringFromMicrons:(CGFloat)microns;
@end

@interface BMSampleLibrary : NSObject
+ (NSArray<BMSample *> *)allSamples;
+ (nullable BMSample *)sampleWithIdentifier:(NSString *)identifier;
+ (BMSample *)demoSample;
+ (BMSample *)cryostatSample;
+ (BMSample *)freeformSample;
+ (BMNet *)freeformNetWithLabel:(NSString *)label index:(NSInteger)index
                              x:(CGFloat)x y:(CGFloat)y dieWidth:(CGFloat)dieW metal:(nullable NSString *)metal;
+ (BMSession *)demoSession;
+ (BMSession *)inspectionSession;
+ (BMSession *)cryostatSession;
+ (BMSession *)newSessionWithSample:(BMSample *)sample recipe:(BMRecipe *)recipe;
@end

@interface BMRecipeLibrary : NSObject
+ (NSArray<BMRecipe *> *)builtInRecipes;
+ (BMRecipe *)defaultRecipe;
+ (BMRecipe *)recipeForSample:(BMSample *)sample;
+ (nullable BMRecipe *)recipeWithIdentifier:(NSString *)identifier;
@end

NS_ASSUME_NONNULL_END
