import 'dart:convert';

enum BloodPressureCategory { notRecorded, normal, elevated, stage1, stage2, severe }

enum HeartRateCategory { notRecorded, normal, possibleBradycardia, possibleTachycardia }

enum AlertLevel { neutral, green, yellow, amber, red, critical }

enum RhythmStatus { regular, irregular, unknown }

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
    required this.rhythmStatus,
    required this.symptoms,
    required this.source,
    required this.notes,
    required this.bloodPressureCategory,
    required this.heartRateCategory,
    required this.alertLevel,
    required this.fastRecommended,
    required this.fastRequired,
    required this.emergencyWarning,
    required this.qualityFlag,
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
  final RhythmStatus rhythmStatus;
  final List<String> symptoms;
  final String source;
  final String notes;
  final BloodPressureCategory bloodPressureCategory;
  final HeartRateCategory heartRateCategory;
  final AlertLevel alertLevel;
  final bool fastRecommended;
  final bool fastRequired;
  final bool emergencyWarning;
  final String qualityFlag;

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
    'rhythmStatus': rhythmStatus.name,
    'symptoms': symptoms,
    'source': source,
    'notes': notes,
    'bloodPressureCategory': bloodPressureCategory.name,
    'heartRateCategory': heartRateCategory.name,
    'alertLevel': alertLevel.name,
    'fastRecommended': fastRecommended,
    'fastRequired': fastRequired,
    'emergencyWarning': emergencyWarning,
    'qualityFlag': qualityFlag,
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
    rhythmStatus: RhythmStatus.values.byName(json['rhythmStatus'] as String),
    symptoms: (json['symptoms'] as List<dynamic>).cast<String>(),
    source: json['source'] as String,
    notes: json['notes'] as String,
    bloodPressureCategory: BloodPressureCategory.values.byName(json['bloodPressureCategory'] as String),
    heartRateCategory: HeartRateCategory.values.byName(json['heartRateCategory'] as String),
    alertLevel: AlertLevel.values.byName(json['alertLevel'] as String),
    fastRecommended: json['fastRecommended'] as bool,
    fastRequired: json['fastRequired'] as bool,
    emergencyWarning: json['emergencyWarning'] as bool,
    qualityFlag: json['qualityFlag'] as String,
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
    this.morningReminderEnabled = true,
    this.eveningReminderEnabled = true,
    this.permissionDenied = false,
    this.notificationsPendingIntegration = true,
  });

  final bool remindersEnabled;
  final String mode;
  final int morningHour;
  final int morningMinute;
  final int eveningHour;
  final int eveningMinute;
  final int snoozeMinutes;
  final bool morningReminderEnabled;
  final bool eveningReminderEnabled;
  final bool permissionDenied;
  final bool notificationsPendingIntegration;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'remindersEnabled': remindersEnabled,
    'mode': mode,
    'morningHour': morningHour,
    'morningMinute': morningMinute,
    'eveningHour': eveningHour,
    'eveningMinute': eveningMinute,
    'snoozeMinutes': snoozeMinutes,
    'morningReminderEnabled': morningReminderEnabled,
    'eveningReminderEnabled': eveningReminderEnabled,
    'permissionDenied': permissionDenied,
    'notificationsPendingIntegration': notificationsPendingIntegration,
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
      morningReminderEnabled: json['morningReminderEnabled'] as bool? ?? true,
      eveningReminderEnabled: json['eveningReminderEnabled'] as bool? ?? true,
      permissionDenied: json['permissionDenied'] as bool? ?? false,
      notificationsPendingIntegration: json['notificationsPendingIntegration'] as bool? ?? true,
    );
  }
}
