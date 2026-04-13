import 'package:equatable/equatable.dart';

enum BiologicalSex { female, male, other }

enum PhysicalActivityLevel { low, medium, high }

enum DietQuality { healthy, intermediate, poor }

class UserProfile extends Equatable {
  const UserProfile({
    required this.fullName,
    required this.sex,
    required this.isSmoker,
    required this.drinksAlcohol,
    required this.physicalActivityLevel,
    required this.sleepHours,
    required this.dietQuality,
    required this.hasHypertension,
    required this.hasDiabetes,
    required this.hasPreviousStroke,
    required this.hasHeartDisease,
    required this.hasHighCholesterol,
    this.age,
    this.birthDate,
    this.runIdentifier,
    this.phoneNumber,
    this.relevantMedication,
    this.relevantAllergies,
    this.clinicalObservations,
  });

  final String fullName;
  final int? age;
  final BiologicalSex sex;
  final DateTime? birthDate;
  final String? runIdentifier;
  final String? phoneNumber;

  final bool isSmoker;
  final bool drinksAlcohol;
  final PhysicalActivityLevel physicalActivityLevel;
  final double? sleepHours;
  final DietQuality dietQuality;

  final bool hasHypertension;
  final bool hasDiabetes;
  final bool hasPreviousStroke;
  final bool hasHeartDisease;
  final bool hasHighCholesterol;
  final String? relevantMedication;
  final String? relevantAllergies;
  final String? clinicalObservations;

  bool get hasRelevantRiskFactors =>
      hasHypertension ||
      hasDiabetes ||
      hasPreviousStroke ||
      hasHeartDisease ||
      hasHighCholesterol ||
      isSmoker;

  List<String> get riskFactorKeys {
    final List<String> flags = <String>[];
    if (hasHypertension) flags.add('profile_risk_hypertension');
    if (hasDiabetes) flags.add('profile_risk_diabetes');
    if (hasPreviousStroke) flags.add('profile_risk_previous_stroke');
    if (hasHeartDisease) flags.add('profile_risk_heart_disease');
    if (hasHighCholesterol) flags.add('profile_risk_high_cholesterol');
    if (isSmoker) flags.add('profile_risk_smoker');
    return flags;
  }

  UserProfile copyWith({
    String? fullName,
    int? age,
    bool clearAge = false,
    BiologicalSex? sex,
    DateTime? birthDate,
    bool clearBirthDate = false,
    String? runIdentifier,
    String? phoneNumber,
    String? relevantMedication,
    String? relevantAllergies,
    String? clinicalObservations,
    bool? isSmoker,
    bool? drinksAlcohol,
    PhysicalActivityLevel? physicalActivityLevel,
    double? sleepHours,
    bool clearSleepHours = false,
    DietQuality? dietQuality,
    bool? hasHypertension,
    bool? hasDiabetes,
    bool? hasPreviousStroke,
    bool? hasHeartDisease,
    bool? hasHighCholesterol,
  }) {
    return UserProfile(
      fullName: fullName ?? this.fullName,
      age: clearAge ? null : age ?? this.age,
      sex: sex ?? this.sex,
      birthDate: clearBirthDate ? null : birthDate ?? this.birthDate,
      runIdentifier: runIdentifier ?? this.runIdentifier,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      isSmoker: isSmoker ?? this.isSmoker,
      drinksAlcohol: drinksAlcohol ?? this.drinksAlcohol,
      physicalActivityLevel: physicalActivityLevel ?? this.physicalActivityLevel,
      sleepHours: clearSleepHours ? null : sleepHours ?? this.sleepHours,
      dietQuality: dietQuality ?? this.dietQuality,
      hasHypertension: hasHypertension ?? this.hasHypertension,
      hasDiabetes: hasDiabetes ?? this.hasDiabetes,
      hasPreviousStroke: hasPreviousStroke ?? this.hasPreviousStroke,
      hasHeartDisease: hasHeartDisease ?? this.hasHeartDisease,
      hasHighCholesterol: hasHighCholesterol ?? this.hasHighCholesterol,
      relevantMedication: relevantMedication ?? this.relevantMedication,
      relevantAllergies: relevantAllergies ?? this.relevantAllergies,
      clinicalObservations: clinicalObservations ?? this.clinicalObservations,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'fullName': fullName,
        'age': age,
        'sex': sex.name,
        'birthDate': birthDate?.toIso8601String(),
        'runIdentifier': runIdentifier,
        'phoneNumber': phoneNumber,
        'isSmoker': isSmoker,
        'drinksAlcohol': drinksAlcohol,
        'physicalActivityLevel': physicalActivityLevel.name,
        'sleepHours': sleepHours,
        'dietQuality': dietQuality.name,
        'hasHypertension': hasHypertension,
        'hasDiabetes': hasDiabetes,
        'hasPreviousStroke': hasPreviousStroke,
        'hasHeartDisease': hasHeartDisease,
        'hasHighCholesterol': hasHighCholesterol,
        'relevantMedication': relevantMedication,
        'relevantAllergies': relevantAllergies,
        'clinicalObservations': clinicalObservations,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      fullName: json['fullName'] as String,
      age: json['age'] as int?,
      sex: BiologicalSex.values.firstWhere(
        (BiologicalSex value) => value.name == json['sex'],
        orElse: () => BiologicalSex.other,
      ),
      birthDate:
          json['birthDate'] == null ? null : DateTime.tryParse(json['birthDate'] as String),
      runIdentifier: json['runIdentifier'] as String?,
      phoneNumber: json['phoneNumber'] as String?,
      isSmoker: json['isSmoker'] as bool? ?? false,
      drinksAlcohol: json['drinksAlcohol'] as bool? ?? false,
      physicalActivityLevel: PhysicalActivityLevel.values.firstWhere(
        (PhysicalActivityLevel value) => value.name == json['physicalActivityLevel'],
        orElse: () => PhysicalActivityLevel.medium,
      ),
      sleepHours: (json['sleepHours'] as num?)?.toDouble(),
      dietQuality: DietQuality.values.firstWhere(
        (DietQuality value) => value.name == json['dietQuality'],
        orElse: () => DietQuality.intermediate,
      ),
      hasHypertension: json['hasHypertension'] as bool? ?? false,
      hasDiabetes: json['hasDiabetes'] as bool? ?? false,
      hasPreviousStroke: json['hasPreviousStroke'] as bool? ?? false,
      hasHeartDisease: json['hasHeartDisease'] as bool? ?? false,
      hasHighCholesterol: json['hasHighCholesterol'] as bool? ?? false,
      relevantMedication: json['relevantMedication'] as String?,
      relevantAllergies: json['relevantAllergies'] as String?,
      clinicalObservations: json['clinicalObservations'] as String?,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        fullName,
        age,
        sex,
        birthDate,
        runIdentifier,
        phoneNumber,
        isSmoker,
        drinksAlcohol,
        physicalActivityLevel,
        sleepHours,
        dietQuality,
        hasHypertension,
        hasDiabetes,
        hasPreviousStroke,
        hasHeartDisease,
        hasHighCholesterol,
        relevantMedication,
        relevantAllergies,
        clinicalObservations,
      ];
}
