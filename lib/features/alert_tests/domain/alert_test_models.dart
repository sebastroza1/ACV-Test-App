import 'package:flutter/material.dart';

import '../../../core/i18n/app_localizations.dart';

class AlertTestInput {
  const AlertTestInput({
    required this.userFirstName,
    required this.userLastName,
    required this.userPhone,
    required this.emergencyContactName,
    required this.emergencyContactPhone,
    required this.relationship,
    this.reason = 'emergencia detectada',
    this.alertKind = AlertKind.generic,
    this.createdAt,
    this.fastAlertCount,
    this.faceStatus,
    this.armStatus,
    this.speechStatus,
    this.omittedModules = const <String>[],
    this.bloodPressureSummary,
    this.heartRateSummary,
    this.userAgeLabel,
    this.medicalBackgroundSummary,
    this.allergiesSummary,
    this.relevantProfileSummary,
    this.cardiovascularStatusLabel,
    this.bloodPressureCategoryLabel,
    this.heartRateCategoryLabel,
    this.primaryCardioReason,
    this.cardioAgeContextSummary,
    this.cardioRuleSetSummary,
    this.profileContext = const <String>[],
  });

  final String userFirstName;
  final String userLastName;
  final String userPhone;
  final String emergencyContactName;
  final String emergencyContactPhone;
  final String relationship;
  final String reason;
  final AlertKind alertKind;
  final DateTime? createdAt;
  final int? fastAlertCount;
  final String? faceStatus;
  final String? armStatus;
  final String? speechStatus;
  final List<String> omittedModules;
  final String? bloodPressureSummary;
  final String? heartRateSummary;
  final String? userAgeLabel;
  final String? medicalBackgroundSummary;
  final String? allergiesSummary;
  final String? relevantProfileSummary;
  final String? cardiovascularStatusLabel;
  final String? bloodPressureCategoryLabel;
  final String? heartRateCategoryLabel;
  final String? primaryCardioReason;
  final String? cardioAgeContextSummary;
  final String? cardioRuleSetSummary;
  final List<String> profileContext;

  String get userFullName => '$userFirstName $userLastName'.trim();
}

enum AlertKind { generic, fast, cardiovascular }

class AlertTestLocation {
  const AlertTestLocation._({
    required this.description,
    required this.smsValue,
  });

  factory AlertTestLocation.available({
    required double latitude,
    required double longitude,
    Locale locale = const Locale('es', 'CL'),
  }) {
    final String coordinates = '$latitude,$longitude';
    return AlertTestLocation._(
      description: AppLocalizations.translate(
        locale,
        'alert_location_available',
        <String, Object?>{'coordinates': coordinates},
      ),
      smsValue: 'https://maps.google.com/?q=$coordinates',
    );
  }

  factory AlertTestLocation.unavailable({
    String? reasonKey,
    Locale locale = const Locale('es', 'CL'),
  }) {
    final String key = reasonKey ?? 'alert_location_unavailable';
    return AlertTestLocation._(
      description: AppLocalizations.translate(locale, key),
      smsValue: AppLocalizations.translate(locale, 'alert_location_unavailable'),
    );
  }

  final String description;
  final String smsValue;
}

enum AlertTestStatus {
  preparing('alert_status_preparing'),
  requestingPermissions('alert_status_requesting_permissions'),
  gettingLocation('alert_status_getting_location'),
  locationPermissionDenied('alert_status_location_permission_denied'),
  sendingSms('alert_status_sending_sms'),
  smsSent('alert_status_sms_sent'),
  smsPermissionDenied('alert_status_sms_permission_denied'),
  smsCancelled('alert_status_sms_cancelled'),
  smsError('alert_status_sms_error'),
  iosUnavailable('alert_status_ios_unavailable'),
  finished('alert_status_finished');

  const AlertTestStatus(this.localizationKey);
  final String localizationKey;

}
