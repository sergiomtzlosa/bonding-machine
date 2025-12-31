#import "BMBondPhysics.h"
#import <math.h>

static CGFloat BMClamp(CGFloat v, CGFloat lo, CGFloat hi) {
    return fmax(lo, fmin(hi, v));
}

static CGFloat BMDiameterScale(CGFloat diameterUM) {
    return pow(diameterUM / 25.0, 1.6);
}

static CGFloat BMPadPowerFactor(NSString *metal) {
    if ([metal isEqualToString:@"Au"]) return 0.86;
    if ([metal isEqualToString:@"Nb"] || [metal isEqualToString:@"NbTiN"]) return 1.32;
    if ([metal isEqualToString:@"GaAs"]) return 0.80;
    return 1.0;
}

static CGFloat BMPadForceFactor(NSString *metal) {
    if ([metal isEqualToString:@"Au"]) return 0.82;
    if ([metal isEqualToString:@"Nb"] || [metal isEqualToString:@"NbTiN"]) return 1.28;
    if ([metal isEqualToString:@"GaAs"]) return 0.72;
    return 1.0;
}

static CGFloat BMPadTempOffset(NSString *metal) {
    if ([metal isEqualToString:@"Au"]) return -10.0;
    if ([metal isEqualToString:@"Nb"] || [metal isEqualToString:@"NbTiN"]) return 18.0;
    if ([metal isEqualToString:@"GaAs"]) return -38.0;
    return 0.0;
}

static CGFloat BMPadCleanliness(NSString *metal) {
    if ([metal isEqualToString:@"Au"]) return 0.95;
    if ([metal isEqualToString:@"Nb"] || [metal isEqualToString:@"NbTiN"]) return 0.78;
    if ([metal isEqualToString:@"GaAs"]) return 0.86;
    return 0.91;
}

@implementation BMBondPhysics

+ (void)targetsForSample:(BMSample *)sample
                  recipe:(BMRecipe *)recipe
                 ordinal:(NSInteger)ordinal
                   power:(CGFloat *)outPower
                    time:(CGFloat *)outTime
                   force:(CGFloat *)outForce
                    temp:(CGFloat *)outTemp
                  sigmaP:(CGFloat *)outSigmaP
                  sigmaT:(CGFloat *)outSigmaT
                  sigmaF:(CGFloat *)outSigmaF
               sigmaTemp:(CGFloat *)outSigmaTemp
{
    CGFloat diameter = recipe.wireDiameterUM;
    CGFloat scale = BMDiameterScale(diameter);
    BOOL second = (ordinal > 0);
    CGFloat ordinalPower = second ? 0.87 : 1.0;
    CGFloat ordinalTime = second ? 0.90 : 1.0;
    CGFloat ordinalForce = second ? 0.90 : 1.0;

    NSString *pad = sample.padMetal;
    CGFloat p = 0.55 * scale * BMPadPowerFactor(pad) * ordinalPower;
    CGFloat t = 45.0 * (0.88 + 0.12 * (diameter / 25.0)) * ordinalTime;
    CGFloat f = 45.0 * scale * BMPadForceFactor(pad) * ordinalForce;
    CGFloat temp = 120.0 + BMPadTempOffset(pad);
    temp = BMClamp(temp, BMMachineLimits.minStageTempC, fmin(sample.maxStageTempC, 200.0));

    if (outPower) *outPower = p;
    if (outTime) *outTime = t;
    if (outForce) *outForce = f;
    if (outTemp) *outTemp = temp;
    if (outSigmaP) *outSigmaP = fmax(0.08, 0.18 * scale);
    if (outSigmaT) *outSigmaT = 18.0;
    if (outSigmaF) *outSigmaF = fmax(6.0, 14.0 * scale);
    if (outSigmaTemp) *outSigmaTemp = 35.0;
}

+ (CGFloat)qualityForSample:(BMSample *)sample
                     recipe:(BMRecipe *)recipe
                    ordinal:(NSInteger)ordinal
                      power:(CGFloat)power
                       time:(CGFloat)timeMS
                      force:(CGFloat)forceG
                temperature:(CGFloat)temperatureC
                   toolWear:(CGFloat)toolWear
                      noise:(CGFloat)noise
{
    CGFloat pStar, tStar, fStar, tempStar, sP, sT, sF, sTemp;
    [self targetsForSample:sample recipe:recipe ordinal:ordinal
                     power:&pStar time:&tStar force:&fStar temp:&tempStar
                    sigmaP:&sP sigmaT:&sT sigmaF:&sF sigmaTemp:&sTemp];

    CGFloat qP = exp(-0.5 * pow((power - pStar) / sP, 2.0));
    CGFloat qT = exp(-0.5 * pow((timeMS - tStar) / sT, 2.0));
    CGFloat qF = exp(-0.5 * pow((forceG - fStar) / sF, 2.0));
    CGFloat qTemp = exp(-0.5 * pow((temperatureC - tempStar) / sTemp, 2.0));
    CGFloat qR = recipe.rampEnabled ? 1.0 : (sample.fragile ? 0.55 : 0.90);

    CGFloat raw = 100.0 * (0.32 * qP + 0.22 * qT + 0.26 * qF + 0.10 * qTemp + 0.10 * qR);
    CGFloat wearPenalty = 12.0 * BMClamp(toolWear, 0.0, 1.5);
    CGFloat cleanPenalty = 15.0 * (1.0 - BMPadCleanliness(sample.padMetal));
    CGFloat q = raw - wearPenalty - cleanPenalty + noise;
    return BMClamp(q, 0.0, 100.0);
}

+ (CGFloat)damageForSample:(BMSample *)sample
                    recipe:(BMRecipe *)recipe
                   ordinal:(NSInteger)ordinal
                     power:(CGFloat)power
                      time:(CGFloat)timeMS
                     force:(CGFloat)forceG
               temperature:(CGFloat)temperatureC
{
    CGFloat pStar, tStar, fStar, tempStar;
    [self targetsForSample:sample recipe:recipe ordinal:ordinal
                     power:&pStar time:&tStar force:&fStar temp:&tempStar
                    sigmaP:NULL sigmaT:NULL sigmaF:NULL sigmaTemp:NULL];

    CGFloat overP = fmax(0.0, (power - pStar) / fmax(0.05, 0.5 * pStar));
    CGFloat overF = fmax(0.0, (forceG - fStar) / fmax(5.0, 0.5 * fStar));
    CGFloat overT = fmax(0.0, (timeMS - tStar) / fmax(5.0, 0.5 * tStar));
    CGFloat overTemp = fmax(0.0, (temperatureC - tempStar) / 45.0);

    CGFloat damage = 0.35 * overP + 0.30 * overF + 0.20 * overTemp + 0.20 * overT;
    damage *= recipe.rampEnabled ? 0.60 : 1.0;
    damage *= sample.fragile ? 1.35 : 1.0;

    if (temperatureC > sample.maxStageTempC) {
        damage += 0.45 + 0.04 * (temperatureC - sample.maxStageTempC);
    }
    return BMClamp(damage, 0.0, 1.5);
}

+ (CGFloat)strengthForQuality:(CGFloat)quality
                     diameter:(CGFloat)diameterUM
                        force:(CGFloat)forceG
                  targetForce:(CGFloat)targetForceG
                       damage:(CGFloat)damage
{
    CGFloat q = BMClamp(quality, 0.0, 100.0) / 100.0;
    CGFloat base = (3.0 + 11.0 * pow(q, 1.4)) * pow(diameterUM / 25.0, 1.6);
    CGFloat forceTerm = 0.90 + 0.10 * fmin(1.0, forceG / fmax(1.0, targetForceG));
    return fmax(0.0, base * forceTerm * (1.0 - 0.25 * damage));
}

+ (CGFloat)resistanceForQuality:(CGFloat)quality
                       diameter:(CGFloat)diameterUM
                       padMetal:(NSString *)padMetal
{
    CGFloat q = BMClamp(quality, 0.0, 100.0) / 100.0;
    CGFloat base = 8.0 + 90.0 * pow(1.0 - q, 2.0);
    CGFloat metalFactor = 1.0;
    if ([padMetal isEqualToString:@"Au"]) metalFactor = 0.82;
    else if ([padMetal isEqualToString:@"Nb"] || [padMetal isEqualToString:@"NbTiN"]) metalFactor = 1.18;
    else if ([padMetal isEqualToString:@"GaAs"]) metalFactor = 1.10;
    return base * metalFactor * pow(25.0 / fmax(12.7, diameterUM), 1.3);
}

+ (BMBondGrade)gradeForQuality:(CGFloat)quality {
    if (quality >= 90.0) return BMBondGradeA;
    if (quality >= 78.0) return BMBondGradeB;
    if (quality >= 65.0) return BMBondGradeC;
    if (quality >= 50.0) return BMBondGradeD;
    return BMBondGradeF;
}

+ (NSString *)gradeTextForGrade:(BMBondGrade)grade {
    switch (grade) {
        case BMBondGradeA: return @"A";
        case BMBondGradeB: return @"B";
        case BMBondGradeC: return @"C";
        case BMBondGradeD: return @"D";
        default: return @"F";
    }
}

+ (NSString *)defectForQuality:(CGFloat)quality damage:(CGFloat)damage sample:(BMSample *)sample {
    if (damage > 0.80) return @"Cratering / pad damage";
    if (quality < 45.0) return @"Non-stick / lift";
    if (quality < 60.0) return @"Weak bond";
    if (sample.fragile && quality < 78.0) return @"Marginal heel";
    return @"—";
}

+ (CGFloat)predictedQualityForRecipe:(BMRecipe *)recipe sample:(BMSample *)sample {
    if (!recipe || !sample) return 0.0;
    CGFloat q1 = [self qualityForSample:sample recipe:recipe ordinal:0
                                  power:recipe.power1 time:recipe.time1 force:recipe.force1
                            temperature:recipe.stageTempC toolWear:0.09 noise:0.0];
    CGFloat q2 = [self qualityForSample:sample recipe:recipe ordinal:1
                                  power:recipe.power2 time:recipe.time2 force:recipe.force2
                            temperature:recipe.stageTempC toolWear:0.09 noise:0.0];
    return 0.5 * (q1 + q2);
}

+ (CGFloat)wireResistanceMOhmForDiameter:(CGFloat)diameterUM lengthMM:(CGFloat)lengthMM {
    CGFloat radiusM = (diameterUM * 1e-6) / 2.0;
    CGFloat area = M_PI * radiusM * radiusM;
    CGFloat lengthM = lengthMM * 1e-3;
    CGFloat ohms = 2.65e-8 * lengthM / fmax(area, 1e-18);
    return ohms * 1000.0;
}

@end
