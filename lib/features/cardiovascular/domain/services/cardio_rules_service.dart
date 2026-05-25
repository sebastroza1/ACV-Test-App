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
    if (hr < 60) return HeartRateCategory.possibleBradycardia;
    if (hr > 100) return HeartRateCategory.possibleTachycardia;
    return HeartRateCategory.normal;
  }

  bool hasFastSymptoms(List<String> symptoms) => symptoms.any(
    (String code) => const <String>{
      'facial_droop',
      'arm_weakness',
      'speech_difficulty',
      'vision_change',
      'balance_loss',
    }.contains(code),
  );

  bool hasCriticalSymptoms(List<String> symptoms) => symptoms.any(
    (String code) => const <String>{
      'chest_pain',
      'shortness_breath',
      'numbness_weakness',
      'vision_change',
      'speech_difficulty',
    }.contains(code),
  );

  ({AlertLevel alert, bool fastRecommended, bool fastRequired, bool emergencyWarning}) evaluate({
    required BloodPressureCategory bp,
    required HeartRateCategory hr,
    required RhythmStatus rhythm,
    required List<String> symptoms,
    required bool severePersisted,
  }) {
    final bool fastSymptoms = hasFastSymptoms(symptoms);
    final bool criticalSymptoms = hasCriticalSymptoms(symptoms);
    final bool emergencyWarning = bp == BloodPressureCategory.severe && criticalSymptoms;
    final bool fastRequired = fastSymptoms || severePersisted;

    final bool fastRecommended =
        fastRequired ||
        bp == BloodPressureCategory.stage2 ||
        (hr != HeartRateCategory.normal && hr != HeartRateCategory.notRecorded && symptoms.isNotEmpty) ||
        (rhythm == RhythmStatus.irregular && symptoms.isNotEmpty);

    AlertLevel alert = AlertLevel.neutral;
    if (emergencyWarning || fastSymptoms) {
      alert = AlertLevel.critical;
    } else if (bp == BloodPressureCategory.severe || bp == BloodPressureCategory.stage2) {
      alert = AlertLevel.red;
    } else if (bp == BloodPressureCategory.stage1 ||
        hr == HeartRateCategory.possibleBradycardia ||
        hr == HeartRateCategory.possibleTachycardia ||
        rhythm == RhythmStatus.irregular) {
      alert = AlertLevel.amber;
    } else if (bp == BloodPressureCategory.elevated) {
      alert = AlertLevel.yellow;
    } else if (bp == BloodPressureCategory.normal && hr == HeartRateCategory.normal && symptoms.isEmpty) {
      alert = AlertLevel.green;
    }

    return (
      alert: alert,
      fastRecommended: fastRecommended,
      fastRequired: fastRequired,
      emergencyWarning: emergencyWarning,
    );
  }
}
