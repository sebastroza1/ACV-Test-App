import 'dart:convert';

enum BloodPressureCategory { notRecorded, normal, elevated, stage1, stage2, severe }
enum HeartRateCategory { notRecorded, normal, low, high, veryLow, veryHigh }
enum CardiovascularStatus { notRecorded, normal, suspicion, highRisk }
enum AlertLevel { neutral, green, yellow, amber, red, critical }
enum CardioMeasurementPeriod { morning, evening, manual }

class CardioMeasurement {
  CardioMeasurement({
    required this.id,
    required this.createdAt,
    required this.dateKey,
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
    required this.skipped,
    required this.qualityFlag,
  });

  final String id;
  final DateTime createdAt;
  final String dateKey;
  final CardioMeasurementPeriod period;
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
  final bool skipped;
  final String qualityFlag;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'createdAt': createdAt.toIso8601String(),
    'dateKey': dateKey,
    'period': period.name,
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
    'skipped': skipped,
    'qualityFlag': qualityFlag,
  };

  String toJson() => jsonEncode(toMap());

  static CardioMeasurement fromMap(Map<String, dynamic> map) => CardioMeasurement(
    id: map['id'] as String,
    createdAt: DateTime.parse(map['createdAt'] as String),
    dateKey: map['dateKey'] as String,
    period: CardioMeasurementPeriod.values.byName(map['period'] as String),
    systolic1: map['systolic1'] as int?,
    diastolic1: map['diastolic1'] as int?,
    heartRate1: map['heartRate1'] as int?,
    systolic2: map['systolic2'] as int?,
    diastolic2: map['diastolic2'] as int?,
    heartRate2: map['heartRate2'] as int?,
    averageSystolic: map['averageSystolic'] as int?,
    averageDiastolic: map['averageDiastolic'] as int?,
    averageHeartRate: map['averageHeartRate'] as int?,
    source: map['source'] as String? ?? 'not_specified',
    notes: map['notes'] as String? ?? '',
    bloodPressureCategory: BloodPressureCategory.values.byName(map['bloodPressureCategory'] as String),
    heartRateCategory: HeartRateCategory.values.byName(map['heartRateCategory'] as String),
    cardiovascularStatus: CardiovascularStatus.values.byName(map['cardiovascularStatus'] as String),
    alertLevel: AlertLevel.values.byName(map['alertLevel'] as String),
    fastRecommended: map['fastRecommended'] as bool? ?? false,
    skipped: map['skipped'] as bool? ?? false,
    qualityFlag: map['qualityFlag'] as String? ?? 'single_reading',
  );

  static CardioMeasurement fromJson(String json) => fromMap(jsonDecode(json) as Map<String, dynamic>);
}

class CardioSettings {
  CardioSettings({required this.remindersEnabled, required this.morningHour, required this.morningMinute, required this.eveningHour, required this.eveningMinute, this.permissionDenied = false});
  final bool remindersEnabled;
  final int morningHour;
  final int morningMinute;
  final int eveningHour;
  final int eveningMinute;
  final bool permissionDenied;

  Map<String, dynamic> toMap() => {
    'remindersEnabled': remindersEnabled,
    'morningHour': morningHour,
    'morningMinute': morningMinute,
    'eveningHour': eveningHour,
    'eveningMinute': eveningMinute,
    'permissionDenied': permissionDenied,
  };

  factory CardioSettings.fromMap(Map<String, dynamic> map) => CardioSettings(
    remindersEnabled: map['remindersEnabled'] as bool? ?? true,
    morningHour: map['morningHour'] as int? ?? 8,
    morningMinute: map['morningMinute'] as int? ?? 0,
    eveningHour: map['eveningHour'] as int? ?? 20,
    eveningMinute: map['eveningMinute'] as int? ?? 0,
    permissionDenied: map['permissionDenied'] as bool? ?? false,
  );
}
