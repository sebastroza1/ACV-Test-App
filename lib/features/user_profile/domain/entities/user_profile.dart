import 'package:equatable/equatable.dart';

enum BiologicalSex { female, male, other }

enum PhysicalActivityLevel { low, medium, high }

enum DietQuality { healthy, intermediate, poor }

class EmergencyContact extends Equatable {
  const EmergencyContact({
    required this.name,
    required this.phoneNumber,
    this.relationship,
  });

  final String name;
  final String phoneNumber;
  final String? relationship;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'phoneNumber': phoneNumber,
        'relationship': relationship,
      };

  factory EmergencyContact.fromJson(Map<String, dynamic> json) {
    return EmergencyContact(
      name: (json['name'] as String? ?? '').trim(),
      phoneNumber: (json['phoneNumber'] as String? ?? '').trim(),
      relationship: json['relationship'] as String?,
    );
  }

  @override
  List<Object?> get props => <Object?>[name, phoneNumber, relationship];
}

class UserProfile extends Equatable {
  const UserProfile({
    required this.firstName,
    required this.lastName,
    required this.sex,
    required this.birthDate,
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
    this.runIdentifier,
    this.phoneNumber,
    this.relevantMedication,
    this.relevantAllergies,
    this.clinicalObservations,
    this.emergencyContacts = const <EmergencyContact>[],
  });

  final String firstName;
  final String lastName;
  final int? age;
  final BiologicalSex sex;
  final DateTime birthDate;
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
  final List<EmergencyContact> emergencyContacts;

  String get fullName => '$firstName $lastName'.trim();

  static bool isValidPhone(String? value) {
    final String digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    return digits.length >= 7;
  }

  bool get isComplete =>
      firstName.trim().isNotEmpty &&
      lastName.trim().isNotEmpty &&
      emergencyContacts.any(
        (EmergencyContact contact) =>
            contact.name.trim().isNotEmpty && isValidPhone(contact.phoneNumber),
      );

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
    String? firstName,
    String? lastName,
    int? age,
    bool clearAge = false,
    BiologicalSex? sex,
    DateTime? birthDate,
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
    List<EmergencyContact>? emergencyContacts,
  }) {
    return UserProfile(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      age: clearAge ? null : age ?? this.age,
      sex: sex ?? this.sex,
      birthDate: birthDate ?? this.birthDate,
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
      emergencyContacts: emergencyContacts ?? this.emergencyContacts,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'firstName': firstName,
        'lastName': lastName,
        'fullName': fullName,
        'age': age,
        'sex': sex.name,
        'birthDate': birthDate.toIso8601String(),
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
        'emergencyContacts': emergencyContacts.map((EmergencyContact contact) => contact.toJson()).toList(),
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final String fullName = (json['fullName'] as String? ?? '').trim();
    final String firstName = (json['firstName'] as String? ?? '').trim();
    final String lastName = (json['lastName'] as String? ?? '').trim();
    final List<String> split = fullName.split(RegExp(r'\s+')).where((String part) => part.isNotEmpty).toList();

    final int? parsedAge = json['age'] as int?;
    final DateTime now = DateTime.now();
    final DateTime fallbackBirthDate = parsedAge == null ? DateTime(now.year - 30, now.month, now.day) : DateTime(now.year - parsedAge, now.month, now.day);
    final DateTime parsedBirthDate = json['birthDate'] == null
        ? fallbackBirthDate
        : (DateTime.tryParse(json['birthDate'] as String) ?? fallbackBirthDate);

    return UserProfile(
      firstName: firstName.isNotEmpty ? firstName : (split.isNotEmpty ? split.first : ''),
      lastName: lastName.isNotEmpty ? lastName : (split.length > 1 ? split.sublist(1).join(' ') : ''),
      age: parsedAge,
      sex: BiologicalSex.values.firstWhere(
        (BiologicalSex value) => value.name == json['sex'],
        orElse: () => BiologicalSex.other,
      ),
      birthDate: parsedBirthDate,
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
      emergencyContacts: (json['emergencyContacts'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(EmergencyContact.fromJson)
          .where((EmergencyContact contact) => contact.name.isNotEmpty && contact.phoneNumber.isNotEmpty)
          .toList(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        firstName,
        lastName,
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
        emergencyContacts,
      ];
}
