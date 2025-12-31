#import <Foundation/Foundation.h>
#import "BMModel.h"

NS_ASSUME_NONNULL_BEGIN

@interface BMBondPhysics : NSObject

+ (void)targetsForSample:(BMSample *)sample
                  recipe:(BMRecipe *)recipe
                 ordinal:(NSInteger)ordinal
                   power:(nullable CGFloat *)outPower
                    time:(nullable CGFloat *)outTime
                   force:(nullable CGFloat *)outForce
                    temp:(nullable CGFloat *)outTemp
                  sigmaP:(nullable CGFloat *)outSigmaP
                  sigmaT:(nullable CGFloat *)outSigmaT
                  sigmaF:(nullable CGFloat *)outSigmaF
               sigmaTemp:(nullable CGFloat *)outSigmaTemp;

+ (CGFloat)qualityForSample:(BMSample *)sample
                     recipe:(BMRecipe *)recipe
                    ordinal:(NSInteger)ordinal
                      power:(CGFloat)power
                       time:(CGFloat)timeMS
                      force:(CGFloat)forceG
                temperature:(CGFloat)temperatureC
                   toolWear:(CGFloat)toolWear
                      noise:(CGFloat)noise;

+ (CGFloat)damageForSample:(BMSample *)sample
                    recipe:(BMRecipe *)recipe
                   ordinal:(NSInteger)ordinal
                     power:(CGFloat)power
                      time:(CGFloat)timeMS
                     force:(CGFloat)forceG
               temperature:(CGFloat)temperatureC;

+ (CGFloat)strengthForQuality:(CGFloat)quality
                     diameter:(CGFloat)diameterUM
                        force:(CGFloat)forceG
                  targetForce:(CGFloat)targetForceG
                       damage:(CGFloat)damage;

+ (CGFloat)resistanceForQuality:(CGFloat)quality
                       diameter:(CGFloat)diameterUM
                       padMetal:(NSString *)padMetal;

+ (BMBondGrade)gradeForQuality:(CGFloat)quality;
+ (NSString *)gradeTextForGrade:(BMBondGrade)grade;
+ (NSString *)defectForQuality:(CGFloat)quality damage:(CGFloat)damage sample:(BMSample *)sample;
+ (CGFloat)predictedQualityForRecipe:(nullable BMRecipe *)recipe sample:(nullable BMSample *)sample;
+ (CGFloat)wireResistanceMOhmForDiameter:(CGFloat)diameterUM lengthMM:(CGFloat)lengthMM;

@end

NS_ASSUME_NONNULL_END
