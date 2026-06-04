import 'package:acv_test_app/features/user_profile/domain/entities/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  UserProfile profileWith(List<EmergencyContact> contacts) => UserProfile(
        firstName: 'Ana',
        lastName: 'Pérez',
        sex: BiologicalSex.female,
        birthDate: DateTime(1980),
        isSmoker: false,
        drinksAlcohol: false,
        physicalActivityLevel: PhysicalActivityLevel.medium,
        sleepHours: 8,
        dietQuality: DietQuality.healthy,
        hasHypertension: false,
        hasDiabetes: false,
        hasPreviousStroke: false,
        hasHeartDisease: false,
        hasHighCholesterol: false,
        emergencyContacts: contacts,
      );

  test('profile requires at least one valid emergency contact', () {
    expect(profileWith(const <EmergencyContact>[]).isComplete, isFalse);
    expect(
      profileWith(const <EmergencyContact>[
        EmergencyContact(name: 'Luis', phoneNumber: '123'),
      ]).isComplete,
      isFalse,
    );
    expect(
      profileWith(const <EmergencyContact>[
        EmergencyContact(name: '', phoneNumber: '+1 (555) 123-4567'),
      ]).isComplete,
      isFalse,
    );
    expect(
      profileWith(const <EmergencyContact>[
        EmergencyContact(name: 'Luis', phoneNumber: '+1 (555) 123-4567'),
      ]).isComplete,
      isTrue,
    );
  });
}
