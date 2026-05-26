import 'dart:convert';

enum BloodPressureCategory { notRecorded, normal, elevated, stage1, stage2, severe }
enum HeartRateCategory { notRecorded, normal, low, high, veryLow, veryHigh }
enum CardiovascularStatus { notRecorded, normal, suspicion, highRisk }
enum AlertLevel { neutral, green, yellow, amber, red, critical }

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
    this.legacyRhythmStatus,
    this.legacySymptoms,
    this.legacyEmergencyWarning,
  });
  final String id; final DateTime createdAt; final String period;
  final int? systolic1, diastolic1, heartRate1, systolic2, diastolic2, heartRate2, averageSystolic, averageDiastolic, averageHeartRate;
  final String source, notes;
  final BloodPressureCategory bloodPressureCategory; final HeartRateCategory heartRateCategory;
  final CardiovascularStatus cardiovascularStatus; final AlertLevel alertLevel;
  final bool fastRecommended; final String qualityFlag;
  final String? legacyRhythmStatus; final List<String>? legacySymptoms; final bool? legacyEmergencyWarning;

  Map<String, dynamic> toJson()=>{'id':id,'createdAt':createdAt.toIso8601String(),'period':period,'systolic1':systolic1,'diastolic1':diastolic1,'heartRate1':heartRate1,'systolic2':systolic2,'diastolic2':diastolic2,'heartRate2':heartRate2,'averageSystolic':averageSystolic,'averageDiastolic':averageDiastolic,'averageHeartRate':averageHeartRate,'source':source,'notes':notes,'bloodPressureCategory':bloodPressureCategory.name,'heartRateCategory':heartRateCategory.name,'cardiovascularStatus':cardiovascularStatus.name,'alertLevel':alertLevel.name,'fastRecommended':fastRecommended,'qualityFlag':qualityFlag,'legacyRhythmStatus':legacyRhythmStatus,'legacySymptoms':legacySymptoms,'legacyEmergencyWarning':legacyEmergencyWarning};

  static CardioMeasurement fromJson(Map<String,dynamic> j)=>CardioMeasurement(
    id:j['id'] as String, createdAt:DateTime.parse(j['createdAt'] as String), period:j['period'] as String,
    systolic1:j['systolic1'] as int?, diastolic1:j['diastolic1'] as int?, heartRate1:j['heartRate1'] as int?,
    systolic2:j['systolic2'] as int?, diastolic2:j['diastolic2'] as int?, heartRate2:j['heartRate2'] as int?,
    averageSystolic:j['averageSystolic'] as int?, averageDiastolic:j['averageDiastolic'] as int?, averageHeartRate:j['averageHeartRate'] as int?,
    source:j['source'] as String? ?? 'unspecified', notes:j['notes'] as String? ?? '',
    bloodPressureCategory: BloodPressureCategory.values.byName(j['bloodPressureCategory'] as String? ?? 'notRecorded'),
    heartRateCategory: HeartRateCategory.values.byName(j['heartRateCategory'] as String? ?? 'notRecorded'),
    cardiovascularStatus: CardiovascularStatus.values.byName(j['cardiovascularStatus'] as String? ?? 'notRecorded'),
    alertLevel: AlertLevel.values.byName(j['alertLevel'] as String? ?? 'neutral'),
    fastRecommended:j['fastRecommended'] as bool? ?? false,
    qualityFlag:j['qualityFlag'] as String? ?? 'missing_bp',
    legacyRhythmStatus:j['rhythmStatus'] as String?,
    legacySymptoms:(j['symptoms'] as List<dynamic>?)?.cast<String>(),
    legacyEmergencyWarning:j['emergencyWarning'] as bool?,
  );
}

class CardioSettings {
  CardioSettings({required this.remindersEnabled,required this.mode,required this.morningHour,required this.morningMinute,required this.eveningHour,required this.eveningMinute,this.snoozeMinutes=15,this.permissionDenied=false,this.notificationsPendingIntegration=true});
  final bool remindersEnabled, permissionDenied, notificationsPendingIntegration; final String mode; final int morningHour,morningMinute,eveningHour,eveningMinute,snoozeMinutes;
  Map<String,dynamic> toJson()=>{'remindersEnabled':remindersEnabled,'mode':mode,'morningHour':morningHour,'morningMinute':morningMinute,'eveningHour':eveningHour,'eveningMinute':eveningMinute,'snoozeMinutes':snoozeMinutes,'permissionDenied':permissionDenied,'notificationsPendingIntegration':notificationsPendingIntegration};
  String toRaw()=>jsonEncode(toJson());
  static CardioSettings defaults()=>CardioSettings(remindersEnabled:false,mode:'normal',morningHour:8,morningMinute:0,eveningHour:21,eveningMinute:0);
  static CardioSettings fromRaw(String? raw){ if(raw==null) return defaults(); final j=jsonDecode(raw) as Map<String,dynamic>; return CardioSettings(remindersEnabled:j['remindersEnabled']??false,mode:j['mode']??'normal',morningHour:j['morningHour']??8,morningMinute:j['morningMinute']??0,eveningHour:j['eveningHour']??21,eveningMinute:j['eveningMinute']??0,snoozeMinutes:j['snoozeMinutes']??15,permissionDenied:j['permissionDenied']??false,notificationsPendingIntegration:j['notificationsPendingIntegration']??true); }
}
