import '../entities/cardio_models.dart';

class CardioRulesService {
  BloodPressureCategory classifyBp(int? s, int? d, [CardioEvaluationContext? context]) {
    final CardioEvaluationContext effectiveContext = context ?? CardioEvaluationContext.legacy();
    if (s == null || d == null) return BloodPressureCategory.notRecorded;
    final int? age = effectiveContext.age;
    if (age == null) return _classifyAdultBp(s, d, severeInclusive: false);
    if (age >= 13) return _classifyAdultBp(s, d, severeInclusive: true);
    return _classifyPediatricBp(s, d, age, effectiveContext.ageInMonths);
  }

  BloodPressureCategory _classifyAdultBp(int s, int d, {required bool severeInclusive}) {
    if (severeInclusive ? (s >= 180 || d >= 120) : (s > 180 || d > 120)) {
      return BloodPressureCategory.severe;
    }
    if (s >= 140 || d >= 90) return BloodPressureCategory.stage2;
    if (s >= 130 || d >= 80) return BloodPressureCategory.stage1;
    if (s >= 120 && s <= 129 && d < 80) return BloodPressureCategory.elevated;
    return BloodPressureCategory.normal;
  }

  BloodPressureCategory _classifyPediatricBp(int s, int d, int age, int? ageInMonths) {
    // Simplificación técnica: la evaluación clínica pediátrica real debe usar percentiles por edad, sexo y talla.
    final ({int sMin, int sMax, int dMin, int dMax}) range = _pediatricBpRange(age, ageInMonths);
    final int sOver = s - range.sMax;
    final int dOver = d - range.dMax;
    final int over = sOver > dOver ? sOver : dOver;
    if (s >= range.sMax + 50 || d >= range.dMax + 35) return BloodPressureCategory.severe;
    if (over >= 25) return BloodPressureCategory.stage2;
    if (over >= 15) return BloodPressureCategory.stage1;
    if (over > 0) return BloodPressureCategory.elevated;
    return BloodPressureCategory.normal;
  }

  HeartRateCategory classifyHr(int? hr, [CardioEvaluationContext? context]) {
    final CardioEvaluationContext effectiveContext = context ?? CardioEvaluationContext.legacy();
    if (hr == null) return HeartRateCategory.notRecorded;
    final int? age = effectiveContext.age;
    if (age == null || age >= 18) {
      if (effectiveContext.isAthlete && hr >= 40 && hr <= 59) return HeartRateCategory.low;
      if (hr < 50) return HeartRateCategory.veryLow;
      if (hr <= 59) return HeartRateCategory.low;
      if (hr <= 100) return HeartRateCategory.normal;
      if (hr <= 119) return HeartRateCategory.high;
      return HeartRateCategory.veryHigh;
    }

    final ({int min, int max}) range = _restingHeartRateRangeForAge(age, effectiveContext.ageInMonths);
    if (hr >= range.min && hr <= range.max) return HeartRateCategory.normal;
    final int lowGap = range.min - hr;
    final int highGap = hr - range.max;
    if (lowGap > 0) return lowGap >= 30 ? HeartRateCategory.veryLow : HeartRateCategory.low;
    return highGap >= 30 ? HeartRateCategory.veryHigh : HeartRateCategory.high;
  }

  ({int min, int max}) restingHeartRateRangeForContext(CardioEvaluationContext context) {
    final int? age = context.age;
    if (age == null || age >= 18) return (min: 60, max: 100);
    return _restingHeartRateRangeForAge(age, context.ageInMonths);
  }

  ({int sMin, int sMax, int dMin, int dMax}) _pediatricBpRange(int age, int? ageInMonths) {
    if ((ageInMonths ?? age * 12) <= 1) return (sMin: 45, sMax: 80, dMin: 30, dMax: 55);
    if ((ageInMonths ?? age * 12) <= 12) return (sMin: 65, sMax: 100, dMin: 35, dMax: 65);
    if (age <= 5) return (sMin: 80, sMax: 115, dMin: 55, dMax: 80);
    return (sMin: 90, sMax: 130, dMin: 60, dMax: 80);
  }

  ({int min, int max}) _restingHeartRateRangeForAge(int age, int? ageInMonths) {
    final int months = ageInMonths ?? age * 12;
    if (months <= 1) return (min: 100, max: 160);
    if (months <= 12) return (min: 80, max: 140);
    if (age <= 3) return (min: 80, max: 130);
    if (age <= 5) return (min: 80, max: 110);
    if (age <= 12) return (min: 70, max: 100);
    return (min: 60, max: 100);
  }

  ({CardiovascularStatus status, AlertLevel alertLevel, bool fastRecommended})
  evaluateCardiovascularStatus({
    required BloodPressureCategory bp,
    required HeartRateCategory hr,
    CardioEvaluationContext? context,
  }) {
    final CardioEvaluationContext effectiveContext = context ?? CardioEvaluationContext.legacy();
    if (bp == BloodPressureCategory.notRecorded && hr == HeartRateCategory.notRecorded) {
      return (status: CardiovascularStatus.notRecorded, alertLevel: AlertLevel.neutral, fastRecommended: false);
    }

    if (bp == BloodPressureCategory.severe) {
      return (status: CardiovascularStatus.highRisk, alertLevel: AlertLevel.critical, fastRecommended: true);
    }

    if (bp == BloodPressureCategory.stage2 || hr == HeartRateCategory.veryHigh) {
      return (status: CardiovascularStatus.highRisk, alertLevel: AlertLevel.red, fastRecommended: true);
    }

    if (hr == HeartRateCategory.veryLow) {
      if (effectiveContext.isAthlete) {
        return (status: CardiovascularStatus.suspicion, alertLevel: AlertLevel.amber, fastRecommended: false);
      }
      return (status: CardiovascularStatus.highRisk, alertLevel: AlertLevel.red, fastRecommended: true);
    }

    if (bp == BloodPressureCategory.stage1 && effectiveContext.hasPreviousStroke) {
      return (status: CardiovascularStatus.suspicion, alertLevel: AlertLevel.amber, fastRecommended: true);
    }

    if (bp == BloodPressureCategory.elevated) {
      return (status: CardiovascularStatus.suspicion, alertLevel: AlertLevel.yellow, fastRecommended: false);
    }

    if (bp == BloodPressureCategory.stage1 || hr == HeartRateCategory.low || hr == HeartRateCategory.high) {
      return (status: CardiovascularStatus.suspicion, alertLevel: AlertLevel.amber, fastRecommended: false);
    }

    if (bp == BloodPressureCategory.normal && (hr == HeartRateCategory.normal || hr == HeartRateCategory.notRecorded)) {
      return (status: CardiovascularStatus.normal, alertLevel: AlertLevel.green, fastRecommended: false);
    }

    return (status: CardiovascularStatus.notRecorded, alertLevel: AlertLevel.neutral, fastRecommended: false);
  }
}
