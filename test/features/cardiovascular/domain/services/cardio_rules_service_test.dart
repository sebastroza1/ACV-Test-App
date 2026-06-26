import 'package:acv_test_app/features/cardiovascular/domain/entities/cardio_models.dart';
import 'package:acv_test_app/features/cardiovascular/domain/repositories/cardio_repository.dart';
import 'package:acv_test_app/features/cardiovascular/domain/services/cardio_rules_service.dart';
import 'package:acv_test_app/features/cardiovascular/presentation/cubit/cardiovascular_cubit.dart';
import 'package:acv_test_app/features/user_profile/domain/entities/user_profile.dart';
import 'package:acv_test_app/features/user_profile/domain/repositories/user_profile_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRepo implements CardioRepository {
  final List<CardioMeasurement> _data = <CardioMeasurement>[];
  CardioSettings _settings = CardioSettings.defaults();

  @override
  Future<void> deleteMeasurement(String id) async => _data.removeWhere((CardioMeasurement m) => m.id == id);

  @override
  List<CardioMeasurement> loadHistory({int? limit, DateTime? since}) => _data;

  @override
  CardioSettings loadSettings() => _settings;

  @override
  Future<void> saveMeasurement(CardioMeasurement measurement) async => _data.add(measurement);

  @override
  Future<void> saveSettings(CardioSettings settings) async => _settings = settings;
}

class _FakeUserRepo implements UserProfileRepository {
  _FakeUserRepo(this.profile);

  final UserProfile? profile;

  @override
  Future<UserProfile?> getProfile() async => profile;

  @override
  Future<bool> hasProfile() async => profile != null;

  @override
  Future<void> saveProfile(UserProfile profile) async {}
}

UserProfile _profile({required DateTime birthDate, int? age}) => UserProfile(
      firstName: 'Test',
      lastName: 'User',
      age: age,
      sex: BiologicalSex.other,
      birthDate: birthDate,
      isSmoker: false,
      drinksAlcohol: false,
      physicalActivityLevel: PhysicalActivityLevel.medium,
      sleepHours: null,
      dietQuality: DietQuality.intermediate,
      hasHypertension: false,
      hasDiabetes: false,
      hasPreviousStroke: false,
      hasHeartDisease: false,
      hasHighCholesterol: false,
    );

CardioEvaluationContext ctx(
  int? age, {
  int? ageInMonths,
  bool isAthlete = false,
  bool hasPreviousStroke = false,
  bool hasDiabetes = false,
}) =>
    CardioEvaluationContext(
      age: age,
      ageInMonths: ageInMonths,
      ageGroup: age == null ? 'unknown' : 'test',
      usedAgeContext: age != null,
      isAthlete: isAthlete,
      hasPreviousStroke: hasPreviousStroke,
      hasDiabetes: hasDiabetes,
    );

void main() {
  final CardioRulesService rules = CardioRulesService();

  test('Presión arterial adulta por edad', () {
    expect(rules.classifyBp(118, 76, ctx(25)), BloodPressureCategory.normal);
    expect(rules.classifyBp(125, 78, ctx(25)), BloodPressureCategory.elevated);
    expect(rules.classifyBp(135, 85, ctx(25)), BloodPressureCategory.stage1);
    expect(rules.classifyBp(145, 95, ctx(25)), BloodPressureCategory.stage2);
    expect(rules.classifyBp(181, 121, ctx(25)), BloodPressureCategory.severe);
  });

  test('Presión adulto mayor no se normaliza por edad', () {
    expect(rules.classifyBp(145, 90, ctx(70)), BloodPressureCategory.stage2);
    expect(rules.classifyBp(135, 85, ctx(70, hasDiabetes: true)), BloodPressureCategory.stage1);
    final evaluation = rules.evaluateCardiovascularStatus(
      bp: BloodPressureCategory.stage1,
      hr: HeartRateCategory.normal,
      context: ctx(70, hasPreviousStroke: true),
    );
    expect(evaluation.status, CardiovascularStatus.suspicion);
    expect(evaluation.fastRecommended, isTrue);
  });

  test('Presión arterial legado mantiene compatibilidad', () {
    expect(rules.classifyBp(null, null), BloodPressureCategory.notRecorded);
    expect(rules.classifyBp(119, 79), BloodPressureCategory.normal);
    expect(rules.classifyBp(125, 79), BloodPressureCategory.elevated);
    expect(rules.classifyBp(135, 85), BloodPressureCategory.stage1);
    expect(rules.classifyBp(145, 95), BloodPressureCategory.stage2);
    expect(rules.classifyBp(181, 90), BloodPressureCategory.severe);
    expect(rules.classifyBp(170, 121), BloodPressureCategory.severe);
  });

  test('Frecuencia cardiaca por edad', () {
    expect(rules.classifyHr(120, ctx(0, ageInMonths: 0)), HeartRateCategory.normal);
    expect(rules.classifyHr(120, ctx(0, ageInMonths: 6)), HeartRateCategory.normal);
    expect(rules.classifyHr(80, ctx(0, ageInMonths: 0)), HeartRateCategory.low);
    expect(rules.classifyHr(120, ctx(2)), HeartRateCategory.normal);
    expect(rules.classifyHr(145, ctx(2)), HeartRateCategory.high);
    expect(rules.classifyHr(95, ctx(8)), HeartRateCategory.normal);
    expect(rules.classifyHr(120, ctx(8)), HeartRateCategory.high);
    expect(rules.classifyHr(95, ctx(15)), HeartRateCategory.normal);
    expect(rules.classifyHr(72, ctx(30)), HeartRateCategory.normal);
    expect(rules.classifyHr(45, ctx(30, isAthlete: true)), HeartRateCategory.low);
    expect(rules.evaluateCardiovascularStatus(bp: BloodPressureCategory.normal, hr: HeartRateCategory.low, context: ctx(30, isAthlete: true)).status, CardiovascularStatus.suspicion);
    expect(rules.classifyHr(45, ctx(30)), HeartRateCategory.veryLow);
    expect(rules.evaluateCardiovascularStatus(bp: BloodPressureCategory.normal, hr: HeartRateCategory.veryLow, context: ctx(30)).status, CardiovascularStatus.highRisk);
    expect(rules.classifyHr(125, ctx(30)), HeartRateCategory.veryHigh);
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
      rules.evaluateCardiovascularStatus(bp: BloodPressureCategory.stage2, hr: HeartRateCategory.normal),
      (status: CardiovascularStatus.highRisk, alertLevel: AlertLevel.red, fastRecommended: true),
    );
    expect(
      rules.evaluateCardiovascularStatus(bp: BloodPressureCategory.notRecorded, hr: HeartRateCategory.notRecorded),
      (status: CardiovascularStatus.notRecorded, alertLevel: AlertLevel.neutral, fastRecommended: false),
    );
  });

  test('Compatibilidad historial JSON antiguo y medición nueva', () async {
    final Map<String, dynamic> oldJson = <String, dynamic>{
      'id': 'old',
      'createdAt': DateTime(2026).toIso8601String(),
      'period': 'manual',
      'averageSystolic': 120,
      'averageDiastolic': 80,
      'averageHeartRate': 70,
      'bloodPressureCategory': 'stage1',
      'heartRateCategory': 'normal',
      'cardiovascularStatus': 'suspicion',
      'alertLevel': 'amber',
      'fastRecommended': false,
      'qualityFlag': 'single_reading',
    };
    final CardioMeasurement old = CardioMeasurement.fromJson(oldJson);
    expect(old.ruleSetVersion, 'legacy_fixed_ranges_v1');
    expect(old.usedAgeContext, isFalse);
    expect(old.clinicalRiskModifier, isFalse);
    expect(old.contextFlags, isEmpty);
    expect(old.measurementContext, 'unknown');

    final CardiovascularCubit cubit = CardiovascularCubit(_FakeRepo(), rules);
    final CardioMeasurement measurement = await cubit.submit(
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
    expect(measurement.ruleSetVersion, 'legacy_fixed_ranges_v1');
    expect(measurement.toJson().containsKey('ruleSetVersion'), isTrue);
    expect(measurement.toJson().containsKey('ageAtMeasurement'), isTrue);
    expect(measurement.toJson().containsKey('ageInMonthsAtMeasurement'), isTrue);

    final CardiovascularCubit infantCubit = CardiovascularCubit(
      _FakeRepo(),
      rules,
      null,
      _FakeUserRepo(_profile(birthDate: DateTime.now().subtract(const Duration(days: 180)))),
    );
    final CardioMeasurement infantMeasurement = await infantCubit.submit(
      s1: 90,
      d1: 55,
      hr1: 120,
      s2: null,
      d2: null,
      hr2: null,
      skipSecond: true,
      source: 'upper_arm_cuff',
      notes: '',
      measurementContext: 'resting',
    );
    expect(infantMeasurement.usedAgeContext, isTrue);
    expect(infantMeasurement.ageAtMeasurement, 0);
    expect(infantMeasurement.ageInMonthsAtMeasurement, greaterThanOrEqualTo(5));
    expect(infantMeasurement.ruleSetVersion, 'age_context_rules_v1');
    expect(infantMeasurement.contextFlags, contains('age_context_used'));
    expect(infantMeasurement.measurementContext, 'resting');
  });

  test('Validaciones de entrada', () {
    final CardiovascularCubit cubit = CardiovascularCubit(_FakeRepo(), rules);
    expect(cubit.validateEntry(s1: 120, d1: null, hr1: 80, s2: null, d2: null, hr2: null, skipSecond: true), isNotNull);
    expect(cubit.validateEntry(s1: null, d1: 80, hr1: 80, s2: null, d2: null, hr2: null, skipSecond: true), isNotNull);
    expect(cubit.validateEntry(s1: 80, d1: 80, hr1: 80, s2: null, d2: null, hr2: null, skipSecond: true), isNotNull);
    expect(cubit.validateEntry(s1: 300, d1: 90, hr1: 80, s2: null, d2: null, hr2: null, skipSecond: true), isNotNull);
    expect(cubit.validateEntry(s1: 120, d1: 80, hr1: 80, s2: null, d2: null, hr2: null, skipSecond: true), isNull);
  });
}
