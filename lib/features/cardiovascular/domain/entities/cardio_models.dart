import 'dart:convert';

enum BloodPressureCategory { notRecorded, normal, elevated, stage1, stage2, severe }

enum HeartRateCategory { notRecorded, normal, low, high, veryLow, veryHigh }

enum CardiovascularStatus { notRecorded, normal, suspicion, highRisk }

enum AlertLevel { neutral, green, yellow, amber, red, critical }

class CardioEvaluationContext {
  const CardioEvaluationContext({
    this.age,
    this.ageInMonths,
    required this.ageGroup,
    required this.usedAgeContext,
    this.hasHypertension = false,
    this.hasDiabetes = false,
    this.hasPreviousStroke = false,
    this.hasHeartDisease = false,
    this.hasKidneyDisease = false,
    this.isPregnant = false,
    this.isAthlete = false,
    this.usesBetaBlockers = false,
    this.usesHeartMedication = false,
    this.measurementContext = 'unknown',
  });

  factory CardioEvaluationContext.legacy() => const CardioEvaluationContext(
        ageGroup: 'unknown',
        usedAgeContext: false,
      );

  final int? age;
  final int? ageInMonths;
  final String ageGroup;
  final bool usedAgeContext;
  final bool hasHypertension;
  final bool hasDiabetes;
  final bool hasPreviousStroke;
  final bool hasHeartDisease;
  final bool hasKidneyDisease;
  final bool isPregnant;
  final bool isAthlete;
  final bool usesBetaBlockers;
  final bool usesHeartMedication;
  final String measurementContext;

  bool get clinicalRiskModifier =>
      hasHypertension || hasDiabetes || hasPreviousStroke || hasHeartDisease || hasKidneyDisease || isPregnant;

  String get ruleSetVersion => usedAgeContext ? 'age_context_rules_v1' : 'legacy_fixed_ranges_v1';

  List<String> get contextFlags => <String>[
        if (usedAgeContext) 'age_context_used' else 'unknown_age_fallback',
        if (usedAgeContext && (age ?? 0) >= 13) 'adult_rules',
        if (usedAgeContext && (age ?? 13) < 13) 'pediatric_simplified_rules',
        if (isAthlete) 'athlete_context',
        if (usesBetaBlockers) 'beta_blocker_context',
        if (usesHeartMedication) 'heart_medication_context',
        if (hasPreviousStroke) 'previous_stroke_context',
        if (hasDiabetes) 'diabetes_context',
        if (hasHypertension) 'hypertension_context',
        if (hasHeartDisease) 'heart_disease_context',
        if (hasKidneyDisease) 'kidney_disease_context',
        if (isPregnant) 'pregnancy_context',
        if (measurementContext != 'unknown') 'measurement_$measurementContext',
      ];
}

class CardioMeasurement {
  CardioMeasurement({
    required this.id,
    required this.createdAt,
    required this.period,
    this.systolic1,
    this.diastolic1,
    this.heartRate1,
    this.systolic2,
    this.diastolic2,
    this.heartRate2,
    this.averageSystolic,
    this.averageDiastolic,
    this.averageHeartRate,
    required this.source,
    required this.notes,
    required this.bloodPressureCategory,
    required this.heartRateCategory,
    required this.cardiovascularStatus,
    required this.alertLevel,
    required this.fastRecommended,
    required this.qualityFlag,
    this.ageAtMeasurement,
    this.ageInMonthsAtMeasurement,
    this.ageGroupAtMeasurement,
    this.ruleSetVersion = 'legacy_fixed_ranges_v1',
    this.usedAgeContext = false,
    this.clinicalRiskModifier = false,
    this.measurementContext = 'unknown',
    this.contextFlags = const <String>[],
  });

  final String id;
  final DateTime createdAt;
  final String period;
  final int? systolic1;
  final int? diastolic1;
  final int? heartRate1;
  final int? systolic2;
  final int? diastolic2;
  final int? heartRate2;
  final int? averageSystolic;
  final int? averageDiastolic;
  final int? averageHeartRate;
  final String source;
  final String notes;
  final BloodPressureCategory bloodPressureCategory;
  final HeartRateCategory heartRateCategory;
  final CardiovascularStatus cardiovascularStatus;
  final AlertLevel alertLevel;
  final bool fastRecommended;
  final String qualityFlag;
  final int? ageAtMeasurement;
  final int? ageInMonthsAtMeasurement;
  final String? ageGroupAtMeasurement;
  final String ruleSetVersion;
  final bool usedAgeContext;
  final bool clinicalRiskModifier;
  final String? measurementContext;
  final List<String> contextFlags;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'createdAt': createdAt.toIso8601String(),
    'period': period,
    'systolic1': systolic1,
    'diastolic1': diastolic1,
    'heartRate1': heartRate1,
    'systolic2': systolic2,
    'diastolic2': diastolic2,
    'heartRate2': heartRate2,
    'averageSystolic': averageSystolic,
    'averageDiastolic': averageDiastolic,
    'averageHeartRate': averageHeartRate,
    'source': source,
    'notes': notes,
    'bloodPressureCategory': bloodPressureCategory.name,
    'heartRateCategory': heartRateCategory.name,
    'cardiovascularStatus': cardiovascularStatus.name,
    'alertLevel': alertLevel.name,
    'fastRecommended': fastRecommended,
    'qualityFlag': qualityFlag,
    'ageAtMeasurement': ageAtMeasurement,
    'ageInMonthsAtMeasurement': ageInMonthsAtMeasurement,
    'ageGroupAtMeasurement': ageGroupAtMeasurement,
    'ruleSetVersion': ruleSetVersion,
    'usedAgeContext': usedAgeContext,
    'clinicalRiskModifier': clinicalRiskModifier,
    'measurementContext': measurementContext,
    'contextFlags': contextFlags,
  };

  static CardioMeasurement fromJson(Map<String, dynamic> json) => CardioMeasurement(
    id: json['id'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    period: json['period'] as String,
    systolic1: json['systolic1'] as int?,
    diastolic1: json['diastolic1'] as int?,
    heartRate1: json['heartRate1'] as int?,
    systolic2: json['systolic2'] as int?,
    diastolic2: json['diastolic2'] as int?,
    heartRate2: json['heartRate2'] as int?,
    averageSystolic: json['averageSystolic'] as int?,
    averageDiastolic: json['averageDiastolic'] as int?,
    averageHeartRate: json['averageHeartRate'] as int?,
    source: json['source'] as String? ?? 'unspecified',
    notes: json['notes'] as String? ?? '',
    bloodPressureCategory: BloodPressureCategory.values.byName(
      json['bloodPressureCategory'] as String? ?? 'notRecorded',
    ),
    heartRateCategory: HeartRateCategory.values.byName(
      json['heartRateCategory'] as String? ?? 'notRecorded',
    ),
    cardiovascularStatus: CardiovascularStatus.values.byName(
      json['cardiovascularStatus'] as String? ?? 'notRecorded',
    ),
    alertLevel: AlertLevel.values.byName(json['alertLevel'] as String? ?? 'neutral'),
    fastRecommended: json['fastRecommended'] as bool? ?? false,
    qualityFlag: json['qualityFlag'] as String? ?? 'missing_bp',
    ageAtMeasurement: json['ageAtMeasurement'] as int?,
    ageInMonthsAtMeasurement: json['ageInMonthsAtMeasurement'] as int?,
    ageGroupAtMeasurement: json['ageGroupAtMeasurement'] as String?,
    ruleSetVersion: json['ruleSetVersion'] as String? ?? 'legacy_fixed_ranges_v1',
    usedAgeContext: json['usedAgeContext'] as bool? ?? false,
    clinicalRiskModifier: json['clinicalRiskModifier'] as bool? ?? false,
    measurementContext: json['measurementContext'] as String? ?? 'unknown',
    contextFlags: (json['contextFlags'] as List<dynamic>? ?? const <dynamic>[]).whereType<String>().toList(),
  );
}

class CardioSettings {
  CardioSettings({
    required this.remindersEnabled,
    required this.mode,
    required this.morningHour,
    required this.morningMinute,
    required this.eveningHour,
    required this.eveningMinute,
    this.snoozeMinutes = 15,
    this.permissionDenied = false,
    this.notificationsPendingIntegration = false,
    this.lastReminderPromptAtIso,
  });

  final bool remindersEnabled;
  final String mode;
  final int morningHour;
  final int morningMinute;
  final int eveningHour;
  final int eveningMinute;
  final int snoozeMinutes;
  final bool permissionDenied;
  final bool notificationsPendingIntegration;
  final String? lastReminderPromptAtIso;

  CardioSettings copyWith({
    bool? remindersEnabled,
    String? mode,
    int? morningHour,
    int? morningMinute,
    int? eveningHour,
    int? eveningMinute,
    int? snoozeMinutes,
    bool? permissionDenied,
    bool? notificationsPendingIntegration,
    String? lastReminderPromptAtIso,
  }) =>
      CardioSettings(
        remindersEnabled: remindersEnabled ?? this.remindersEnabled,
        mode: mode ?? this.mode,
        morningHour: morningHour ?? this.morningHour,
        morningMinute: morningMinute ?? this.morningMinute,
        eveningHour: eveningHour ?? this.eveningHour,
        eveningMinute: eveningMinute ?? this.eveningMinute,
        snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
        permissionDenied: permissionDenied ?? this.permissionDenied,
        notificationsPendingIntegration: notificationsPendingIntegration ?? this.notificationsPendingIntegration,
        lastReminderPromptAtIso: lastReminderPromptAtIso ?? this.lastReminderPromptAtIso,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'remindersEnabled': remindersEnabled,
    'mode': mode,
    'morningHour': morningHour,
    'morningMinute': morningMinute,
    'eveningHour': eveningHour,
    'eveningMinute': eveningMinute,
    'snoozeMinutes': snoozeMinutes,
    'permissionDenied': permissionDenied,
    'notificationsPendingIntegration': notificationsPendingIntegration,
    'lastReminderPromptAtIso': lastReminderPromptAtIso,
  };

  String toRaw() => jsonEncode(toJson());

  static CardioSettings defaults() => CardioSettings(
    remindersEnabled: false,
    mode: 'normal',
    morningHour: 8,
    morningMinute: 0,
    eveningHour: 21,
    eveningMinute: 0,
  );

  static CardioSettings fromRaw(String? raw) {
    if (raw == null) return defaults();
    final Map<String, dynamic> json = jsonDecode(raw) as Map<String, dynamic>;
    return CardioSettings(
      remindersEnabled: json['remindersEnabled'] as bool? ?? false,
      mode: json['mode'] as String? ?? 'normal',
      morningHour: json['morningHour'] as int? ?? 8,
      morningMinute: json['morningMinute'] as int? ?? 0,
      eveningHour: json['eveningHour'] as int? ?? 21,
      eveningMinute: json['eveningMinute'] as int? ?? 0,
      snoozeMinutes: json['snoozeMinutes'] as int? ?? 15,
      permissionDenied: json['permissionDenied'] as bool? ?? false,
      notificationsPendingIntegration: json['notificationsPendingIntegration'] as bool? ?? false,
      lastReminderPromptAtIso: json['lastReminderPromptAtIso'] as String?,
    );
  }
}
