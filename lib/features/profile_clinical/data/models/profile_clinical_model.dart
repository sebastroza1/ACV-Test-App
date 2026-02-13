import '../../domain/entities/profile_clinical.dart';

/// Modelo serializable para persistencia local.
class ProfileClinicalModel extends ProfileClinical {
  const ProfileClinicalModel({
    required super.name,
    required super.lastName,
    required super.age,
    required super.phone,
    required super.consentAccepted,
    required super.medicalHistory,
    required super.faceConfounders,
    required super.armConfounders,
    required super.speechConfounders,
    required super.smoking,
    required super.alcohol,
    required super.physicalActivity,
    required super.sleep,
    required super.stress,
    required super.takesMedication,
    required super.medicationNotes,
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'lastName': lastName,
        'age': age,
        'phone': phone,
        'consentAccepted': consentAccepted,
        'medicalHistory': medicalHistory,
        'faceConfounders': faceConfounders,
        'armConfounders': armConfounders,
        'speechConfounders': speechConfounders,
        'smoking': smoking,
        'alcohol': alcohol,
        'physicalActivity': physicalActivity,
        'sleep': sleep,
        'stress': stress,
        'takesMedication': takesMedication,
        'medicationNotes': medicationNotes,
      };

  factory ProfileClinicalModel.fromMap(Map<dynamic, dynamic> map) => ProfileClinicalModel(
        name: map['name'] ?? '',
        lastName: map['lastName'] ?? '',
        age: map['age'] ?? 0,
        phone: map['phone'] ?? '',
        consentAccepted: map['consentAccepted'] ?? false,
        medicalHistory: List<String>.from(map['medicalHistory'] ?? []),
        faceConfounders: List<String>.from(map['faceConfounders'] ?? []),
        armConfounders: List<String>.from(map['armConfounders'] ?? []),
        speechConfounders: List<String>.from(map['speechConfounders'] ?? []),
        smoking: map['smoking'] ?? 'none',
        alcohol: map['alcohol'] ?? 'never',
        physicalActivity: map['physicalActivity'] ?? 'never',
        sleep: map['sleep'] ?? '<6',
        stress: map['stress'] ?? 'high',
        takesMedication: map['takesMedication'] ?? false,
        medicationNotes: map['medicationNotes'] ?? '',
      );
}
