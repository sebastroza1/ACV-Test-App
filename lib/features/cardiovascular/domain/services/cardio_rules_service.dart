import '../entities/cardio_models.dart';

class CardioRulesService {
  BloodPressureCategory classifyBp(int? s, int? d) {
    if (s == null || d == null) return BloodPressureCategory.notRecorded;
    if (s > 180 || d > 120) return BloodPressureCategory.severe;
    if (s >= 140 || d >= 90) return BloodPressureCategory.stage2;
    if (s >= 130 || d >= 80) return BloodPressureCategory.stage1;
    if (s >= 120 && s <= 129 && d < 80) return BloodPressureCategory.elevated;
    return BloodPressureCategory.normal;
  }

  HeartRateCategory classifyHr(int? hr) {
    if (hr == null) return HeartRateCategory.notRecorded;
    if (hr < 50) return HeartRateCategory.veryLow;
    if (hr <= 59) return HeartRateCategory.low;
    if (hr <= 100) return HeartRateCategory.normal;
    if (hr <= 119) return HeartRateCategory.high;
    return HeartRateCategory.veryHigh;
  }

  ({CardiovascularStatus status, AlertLevel alertLevel, bool fastRecommended}) evaluateCardiovascularStatus({
    required BloodPressureCategory bp,
    required HeartRateCategory hr,
  }) {
    if (bp == BloodPressureCategory.notRecorded && hr == HeartRateCategory.notRecorded) {
      return (status: CardiovascularStatus.notRecorded, alertLevel: AlertLevel.neutral, fastRecommended: false);
    }
    final bool highRisk = bp == BloodPressureCategory.stage2 || bp == BloodPressureCategory.severe || hr == HeartRateCategory.veryLow || hr == HeartRateCategory.veryHigh;
    if (highRisk) {
      return (status: CardiovascularStatus.highRisk, alertLevel: bp == BloodPressureCategory.severe ? AlertLevel.critical : AlertLevel.red, fastRecommended: true);
    }
    final bool suspicion = bp == BloodPressureCategory.elevated || bp == BloodPressureCategory.stage1 || hr == HeartRateCategory.low || hr == HeartRateCategory.high;
    if (suspicion) {
      return (status: CardiovascularStatus.suspicion, alertLevel: bp == BloodPressureCategory.elevated ? AlertLevel.yellow : AlertLevel.amber, fastRecommended: false);
    }
    return (status: CardiovascularStatus.normal, alertLevel: AlertLevel.green, fastRecommended: false);
  }
}
