import 'package:flutter/material.dart';

import '../../../core/di/injection_container.dart';
import '../../user_profile/domain/entities/user_profile.dart';
import '../../user_profile/domain/repositories/user_profile_repository.dart';
import '../domain/alert_test_models.dart';
import 'alert_test_alarm_screen.dart';

class AutomaticAlertLauncher {
  const AutomaticAlertLauncher._();

  static Future<bool> show(
    BuildContext context, {
    required String reason,
    AlertKind alertKind = AlertKind.generic,
    DateTime? createdAt,
    int? fastAlertCount,
    String? faceStatus,
    String? armStatus,
    String? speechStatus,
    List<String> omittedModules = const <String>[],
    String? bloodPressureSummary,
    String? heartRateSummary,
    String? cardiovascularStatusLabel,
    String? bloodPressureCategoryLabel,
    String? heartRateCategoryLabel,
    String? primaryCardioReason,
    String? cardioAgeContextSummary,
    String? cardioRuleSetSummary,
    List<String> profileContext = const <String>[],
  }) async {
    final UserProfile? profile = await getIt<UserProfileRepository>().getProfile();
    if (!context.mounted || profile == null) return false;

    final List<EmergencyContact> validContacts = profile.emergencyContacts
        .where(
          (EmergencyContact item) =>
              item.name.trim().isNotEmpty && UserProfile.isValidPhone(item.phoneNumber),
        )
        .toList();
    final EmergencyContact? contact = validContacts.isEmpty ? null : validContacts.first;
    if (contact == null) return false;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => AlertTestAlarmScreen(
          input: AlertTestInput(
            userFirstName: profile.firstName,
            userLastName: profile.lastName,
            userPhone: profile.phoneNumber ?? '',
            emergencyContactName: contact.name,
            emergencyContactPhone: contact.phoneNumber,
            relationship: contact.relationship ?? '',
            reason: reason,
            alertKind: alertKind,
            createdAt: createdAt,
            fastAlertCount: fastAlertCount,
            faceStatus: faceStatus,
            armStatus: armStatus,
            speechStatus: speechStatus,
            omittedModules: omittedModules,
            bloodPressureSummary: bloodPressureSummary,
            heartRateSummary: heartRateSummary,
            cardiovascularStatusLabel: cardiovascularStatusLabel,
            bloodPressureCategoryLabel: bloodPressureCategoryLabel,
            heartRateCategoryLabel: heartRateCategoryLabel,
            primaryCardioReason: primaryCardioReason,
            cardioAgeContextSummary: cardioAgeContextSummary,
            cardioRuleSetSummary: cardioRuleSetSummary,
            userAgeLabel: _ageLabel(profile),
            medicalBackgroundSummary: _medicalBackgroundSummary(profile),
            allergiesSummary: _blankToNull(profile.relevantAllergies),
            relevantProfileSummary: _relevantProfileSummary(profile),
            profileContext: profileContext,
          ),
        ),
      ),
    );
    return true;
  }

  static String? _ageLabel(UserProfile profile) {
    final int? age = profile.age ?? _ageFromBirthDate(profile.birthDate);
    return age == null ? null : '$age años';
  }

  static int? _ageFromBirthDate(DateTime birthDate) {
    final DateTime now = DateTime.now();
    int age = now.year - birthDate.year;
    if (now.month < birthDate.month || (now.month == birthDate.month && now.day < birthDate.day)) {
      age--;
    }
    return age < 0 ? null : age;
  }

  static String? _medicalBackgroundSummary(UserProfile profile) {
    final List<String> items = <String>[
      if (profile.hasHypertension) 'Hipertensión',
      if (profile.hasDiabetes) 'Diabetes',
      if (profile.hasPreviousStroke) 'ACV/AIT previo',
      if (profile.hasHeartDisease) 'Enfermedad cardíaca',
      if (profile.hasHighCholesterol) 'Colesterol alto',
      if (profile.isSmoker) 'Tabaquismo',
      if (profile.drinksAlcohol) 'Consumo de alcohol',
      if (_blankToNull(profile.clinicalObservations) != null) profile.clinicalObservations!.trim(),
    ];
    return items.isEmpty ? null : items.join(', ');
  }

  static String? _relevantProfileSummary(UserProfile profile) {
    final List<String> items = <String>[
      if (_blankToNull(profile.relevantMedication) != null) 'Medicamentos: ${profile.relevantMedication!.trim()}',
      if (_blankToNull(profile.clinicalObservations) != null) 'Observaciones: ${profile.clinicalObservations!.trim()}',
    ];
    return items.isEmpty ? null : items.join(' · ');
  }

  static String? _blankToNull(String? value) {
    final String trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
