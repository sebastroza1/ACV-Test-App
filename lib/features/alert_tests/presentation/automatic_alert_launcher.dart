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
            profileContext: profileContext,
          ),
        ),
      ),
    );
    return true;
  }
}
