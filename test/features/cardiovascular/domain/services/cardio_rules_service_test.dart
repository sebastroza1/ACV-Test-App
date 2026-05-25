import 'package:acv_test_app/features/cardiovascular/domain/entities/cardio_models.dart';
import 'package:acv_test_app/features/cardiovascular/domain/repositories/cardio_repository.dart';
import 'package:acv_test_app/features/cardiovascular/domain/services/cardio_rules_service.dart';
import 'package:acv_test_app/features/cardiovascular/presentation/cubit/cardiovascular_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRepo implements CardioRepository {
  final List<CardioMeasurement> _data = <CardioMeasurement>[];
  CardioSettings _settings = CardioSettings.defaults();
  @override
  Future<void> deleteMeasurement(String id) async => _data.removeWhere((m) => m.id == id);
  @override
  List<CardioMeasurement> loadHistory() => _data;
  @override
  CardioSettings loadSettings() => _settings;
  @override
  Future<void> saveMeasurement(CardioMeasurement measurement) async => _data.add(measurement);
  @override
  Future<void> saveSettings(CardioSettings settings) async => _settings = settings;
}

void main() {
  final CardioRulesService svc = CardioRulesService();

  test('bp classification incl notRecorded', () {
    expect(svc.classifyBp(null, null), BloodPressureCategory.notRecorded);
    expect(svc.classifyBp(119, 79), BloodPressureCategory.normal);
    expect(svc.classifyBp(125, 79), BloodPressureCategory.elevated);
    expect(svc.classifyBp(135, 85), BloodPressureCategory.stage1);
    expect(svc.classifyBp(145, 95), BloodPressureCategory.stage2);
    expect(svc.classifyBp(181, 90), BloodPressureCategory.severe);
    expect(svc.classifyBp(170, 121), BloodPressureCategory.severe);
  });

  test('hr classification incl notRecorded', () {
    expect(svc.classifyHr(null), HeartRateCategory.notRecorded);
    expect(svc.classifyHr(70), HeartRateCategory.normal);
    expect(svc.classifyHr(55), HeartRateCategory.possibleBradycardia);
    expect(svc.classifyHr(105), HeartRateCategory.possibleTachycardia);
  });

  test('FAST and alert rules', () {
    expect(
      svc.evaluate(bp: BloodPressureCategory.notRecorded, hr: HeartRateCategory.notRecorded, rhythm: RhythmStatus.unknown, symptoms: const <String>[], severePersisted: false).alert,
      AlertLevel.neutral,
    );
    expect(
      svc.evaluate(bp: BloodPressureCategory.normal, hr: HeartRateCategory.normal, rhythm: RhythmStatus.regular, symptoms: const <String>['facial_droop'], severePersisted: false).fastRequired,
      true,
    );
    expect(
      svc.evaluate(bp: BloodPressureCategory.stage2, hr: HeartRateCategory.normal, rhythm: RhythmStatus.regular, symptoms: const <String>[], severePersisted: false).fastRecommended,
      true,
    );
    expect(
      svc.evaluate(bp: BloodPressureCategory.severe, hr: HeartRateCategory.normal, rhythm: RhythmStatus.regular, symptoms: const <String>['chest_pain'], severePersisted: true).emergencyWarning,
      true,
    );
    expect(
      svc.evaluate(bp: BloodPressureCategory.normal, hr: HeartRateCategory.possibleTachycardia, rhythm: RhythmStatus.regular, symptoms: const <String>[], severePersisted: false).alert,
      AlertLevel.amber,
    );
  });

  test('entry validation', () {
    final CardiovascularCubit cubit = CardiovascularCubit(_FakeRepo(), svc);
    expect(cubit.validateEntry(s1: 100, d1: null, hr1: null, s2: null, d2: null, hr2: null, skipSecond: true), isNotNull);
    expect(cubit.validateEntry(s1: 90, d1: 95, hr1: null, s2: null, d2: null, hr2: null, skipSecond: true), isNotNull);
    expect(cubit.validateEntry(s1: 261, d1: 80, hr1: null, s2: null, d2: null, hr2: null, skipSecond: true), isNotNull);
    expect(cubit.validateEntry(s1: 120, d1: 80, hr1: 29, s2: null, d2: null, hr2: null, skipSecond: true), isNotNull);
    expect(cubit.validateEntry(s1: 120, d1: 80, hr1: 70, s2: 130, d2: null, hr2: null, skipSecond: false), isNotNull);
    expect(cubit.validateEntry(s1: 120, d1: 80, hr1: 70, s2: 130, d2: 85, hr2: 75, skipSecond: false), isNull);
  });
}
