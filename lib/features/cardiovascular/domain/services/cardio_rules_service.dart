import '../entities/cardio_models.dart';

class CardioEvaluation {
  const CardioEvaluation(this.status, this.alertLevel, this.fastRecommended);
  final CardiovascularStatus status;
  final AlertLevel alertLevel;
  final bool fastRecommended;
}

class CardioRulesService {
  BloodPressureCategory classifyBloodPressure(int? systolic, int? diastolic) {
    if (systolic == null || diastolic == null) return BloodPressureCategory.notRecorded;
    if (systolic > 180 || diastolic > 120) return BloodPressureCategory.severe;
    if (systolic >= 140 || diastolic >= 90) return BloodPressureCategory.stage2;
    if ((systolic >= 130 && systolic <= 139) || (diastolic >= 80 && diastolic <= 89)) return BloodPressureCategory.stage1;
    if (systolic >= 120 && systolic <= 129 && diastolic < 80) return BloodPressureCategory.elevated;
    if (systolic < 120 && diastolic < 80) return BloodPressureCategory.normal;
    return BloodPressureCategory.notRecorded;
  }

  HeartRateCategory classifyHeartRate(int? heartRate) {
    if (heartRate == null) return HeartRateCategory.notRecorded;
    if (heartRate >= 120) return HeartRateCategory.veryHigh;
    if (heartRate > 100) return HeartRateCategory.high;
    if (heartRate >= 60) return HeartRateCategory.normal;
    if (heartRate >= 50) return HeartRateCategory.low;
    return HeartRateCategory.veryLow;
  }

  CardioEvaluation evaluateCardiovascularStatus({required BloodPressureCategory bp, required HeartRateCategory hr}) {
    if (bp == BloodPressureCategory.notRecorded && hr == HeartRateCategory.notRecorded) {
      return const CardioEvaluation(CardiovascularStatus.notRecorded, AlertLevel.neutral, false);
    }
    if (bp == BloodPressureCategory.severe) {
      return const CardioEvaluation(CardiovascularStatus.highRisk, AlertLevel.critical, true);
    }
    if (bp == BloodPressureCategory.stage2 || hr == HeartRateCategory.veryLow || hr == HeartRateCategory.veryHigh) {
      return const CardioEvaluation(CardiovascularStatus.highRisk, AlertLevel.red, true);
    }
    if (bp == BloodPressureCategory.elevated || bp == BloodPressureCategory.stage1 || hr == HeartRateCategory.low || hr == HeartRateCategory.high) {
      return const CardioEvaluation(CardiovascularStatus.suspicion, AlertLevel.yellow, false);
    }
    if (bp == BloodPressureCategory.normal && (hr == HeartRateCategory.normal || hr == HeartRateCategory.notRecorded)) {
      return const CardioEvaluation(CardiovascularStatus.normal, AlertLevel.green, false);
    }
    return const CardioEvaluation(CardiovascularStatus.suspicion, AlertLevel.amber, false);
  }

  CardioMeasurementPeriod? currentPeriod(DateTime now) {
    final int h = now.hour;
    if (h >= 6 && h < 12) return CardioMeasurementPeriod.morning;
    if (h >= 18 && h < 23) return CardioMeasurementPeriod.evening;
    return null;
  }

  String dateKey(DateTime dateTime) => '${dateTime.year.toString().padLeft(4, '0')}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')}';
}
