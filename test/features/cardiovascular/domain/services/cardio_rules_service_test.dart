import 'package:acv_test_app/features/cardiovascular/domain/entities/cardio_models.dart';
import 'package:acv_test_app/features/cardiovascular/domain/repositories/cardio_repository.dart';
import 'package:acv_test_app/features/cardiovascular/domain/services/cardio_rules_service.dart';
import 'package:acv_test_app/features/cardiovascular/presentation/cubit/cardiovascular_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRepo implements CardioRepository {
  final List<CardioMeasurement> _data = <CardioMeasurement>[];
  CardioSettings _settings = CardioSettings.defaults();

  @override
  Future<void> deleteMeasurement(String id) async => _data.removeWhere((CardioMeasurement m) => m.id == id);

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
  final CardioRulesService rules = CardioRulesService();

  test('Presión arterial', () {
    expect(rules.classifyBp(null, null), BloodPressureCategory.notRecorded);
    expect(rules.classifyBp(119, 79), BloodPressureCategory.normal);
    expect(rules.classifyBp(125, 79), BloodPressureCategory.elevated);
    expect(rules.classifyBp(135, 85), BloodPressureCategory.stage1);
    expect(rules.classifyBp(145, 95), BloodPressureCategory.stage2);
    expect(rules.classifyBp(181, 90), BloodPressureCategory.severe);
    expect(rules.classifyBp(170, 121), BloodPressureCategory.severe);
  });

  test('Frecuencia cardiaca', () {
    expect(rules.classifyHr(null), HeartRateCategory.notRecorded);
    expect(rules.classifyHr(70), HeartRateCategory.normal);
    expect(rules.classifyHr(55), HeartRateCategory.low);
    expect(rules.classifyHr(105), HeartRateCategory.high);
    expect(rules.classifyHr(45), HeartRateCategory.veryLow);
    expect(rules.classifyHr(120), HeartRateCategory.veryHigh);
  });

  test('Estado cardiovascular', () {
    expect(
      rules.evaluateCardiovascularStatus(bp: BloodPressureCategory.normal, hr: HeartRateCategory.normal),
      (status: CardiovascularStatus.normal, alertLevel: AlertLevel.green, fastRecommended: false),
    );
    expect(
      rules.evaluateCardiovascularStatus(bp: BloodPressureCategory.elevated, hr: HeartRateCategory.normal),
      (status: CardiovascularStatus.suspicion, alertLevel: AlertLevel.yellow, fastRecommended: false),
    );
    expect(
      rules.evaluateCardiovascularStatus(bp: BloodPressureCategory.stage1, hr: HeartRateCategory.normal),
      (status: CardiovascularStatus.suspicion, alertLevel: AlertLevel.amber, fastRecommended: false),
    );
    expect(
      rules.evaluateCardiovascularStatus(bp: BloodPressureCategory.stage2, hr: HeartRateCategory.normal),
      (status: CardiovascularStatus.highRisk, alertLevel: AlertLevel.red, fastRecommended: true),
    );
    expect(
      rules.evaluateCardiovascularStatus(bp: BloodPressureCategory.severe, hr: HeartRateCategory.normal),
      (status: CardiovascularStatus.highRisk, alertLevel: AlertLevel.critical, fastRecommended: true),
    );
    expect(
      rules.evaluateCardiovascularStatus(bp: BloodPressureCategory.normal, hr: HeartRateCategory.veryLow),
      (status: CardiovascularStatus.highRisk, alertLevel: AlertLevel.red, fastRecommended: true),
    );
    expect(
      rules.evaluateCardiovascularStatus(bp: BloodPressureCategory.normal, hr: HeartRateCategory.veryHigh),
      (status: CardiovascularStatus.highRisk, alertLevel: AlertLevel.red, fastRecommended: true),
    );
    expect(
      rules.evaluateCardiovascularStatus(bp: BloodPressureCategory.notRecorded, hr: HeartRateCategory.notRecorded),
      (status: CardiovascularStatus.notRecorded, alertLevel: AlertLevel.neutral, fastRecommended: false),
    );
  });

  test('Validaciones de entrada', () {
    final CardiovascularCubit cubit = CardiovascularCubit(_FakeRepo(), rules);
    expect(cubit.validateEntry(s1: 120, d1: null, hr1: 80, s2: null, d2: null, hr2: null, skipSecond: true), isNotNull);
    expect(cubit.validateEntry(s1: null, d1: 80, hr1: 80, s2: null, d2: null, hr2: null, skipSecond: true), isNotNull);
    expect(cubit.validateEntry(s1: 80, d1: 80, hr1: 80, s2: null, d2: null, hr2: null, skipSecond: true), isNotNull);
    expect(cubit.validateEntry(s1: 300, d1: 90, hr1: 80, s2: null, d2: null, hr2: null, skipSecond: true), isNotNull);
    expect(cubit.validateEntry(s1: 120, d1: 80, hr1: 80, s2: null, d2: null, hr2: null, skipSecond: true), isNull);
  });

  test('Recordatorio interno cada una hora si no hay registro del día', () async {
    final CardiovascularCubit cubit = CardiovascularCubit(_FakeRepo(), rules);
    final DateTime base = DateTime(2026, 5, 28, 8);

    expect(cubit.shouldShowHourlyEntryReminder(now: base), isTrue);
    await cubit.markEntryReminderShown(now: base);
    expect(cubit.shouldShowHourlyEntryReminder(now: base.add(const Duration(minutes: 59))), isFalse);
    expect(cubit.shouldShowHourlyEntryReminder(now: base.add(const Duration(hours: 1))), isTrue);

    await cubit.submit(
      s1: 120,
      d1: 80,
      hr1: 70,
      s2: null,
      d2: null,
      hr2: null,
      skipSecond: true,
      source: 'upper_arm_cuff',
      notes: '',
    );
    expect(cubit.shouldShowHourlyEntryReminder(now: DateTime.now()), isFalse);
  });
}
