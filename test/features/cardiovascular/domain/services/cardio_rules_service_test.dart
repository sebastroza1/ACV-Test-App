import 'package:acv_test_app/features/cardiovascular/domain/entities/cardio_models.dart';
import 'package:acv_test_app/features/cardiovascular/domain/services/cardio_rules_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final s = CardioRulesService();
  test('bp categories', () {
    expect(s.classifyBloodPressure(null, null), BloodPressureCategory.notRecorded);
    expect(s.classifyBloodPressure(119, 79), BloodPressureCategory.normal);
    expect(s.classifyBloodPressure(125, 79), BloodPressureCategory.elevated);
    expect(s.classifyBloodPressure(135, 85), BloodPressureCategory.stage1);
    expect(s.classifyBloodPressure(145, 95), BloodPressureCategory.stage2);
    expect(s.classifyBloodPressure(181, 90), BloodPressureCategory.severe);
    expect(s.classifyBloodPressure(170, 121), BloodPressureCategory.severe);
  });
  test('hr categories', () {
    expect(s.classifyHeartRate(null), HeartRateCategory.notRecorded);
    expect(s.classifyHeartRate(70), HeartRateCategory.normal);
    expect(s.classifyHeartRate(55), HeartRateCategory.low);
    expect(s.classifyHeartRate(105), HeartRateCategory.high);
    expect(s.classifyHeartRate(45), HeartRateCategory.veryLow);
    expect(s.classifyHeartRate(120), HeartRateCategory.veryHigh);
  });
}
