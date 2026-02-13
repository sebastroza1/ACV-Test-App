import 'package:equatable/equatable.dart';

/// Entidad principal del perfil clínico inicial y editable desde settings.
class ProfileClinical extends Equatable {
  final String name;
  final String lastName;
  final int age;
  final String phone;
  final bool consentAccepted;
  final List<String> medicalHistory;
  final List<String> faceConfounders;
  final List<String> armConfounders;
  final List<String> speechConfounders;
  final String smoking;
  final String alcohol;
  final String physicalActivity;
  final String sleep;
  final String stress;
  final bool takesMedication;
  final String medicationNotes;

  const ProfileClinical({
    required this.name,
    required this.lastName,
    required this.age,
    required this.phone,
    required this.consentAccepted,
    required this.medicalHistory,
    required this.faceConfounders,
    required this.armConfounders,
    required this.speechConfounders,
    required this.smoking,
    required this.alcohol,
    required this.physicalActivity,
    required this.sleep,
    required this.stress,
    required this.takesMedication,
    required this.medicationNotes,
  });

  @override
  List<Object?> get props => [
        name,
        lastName,
        age,
        phone,
        consentAccepted,
        medicalHistory,
        faceConfounders,
        armConfounders,
        speechConfounders,
        smoking,
        alcohol,
        physicalActivity,
        sleep,
        stress,
        takesMedication,
        medicationNotes,
      ];
}
