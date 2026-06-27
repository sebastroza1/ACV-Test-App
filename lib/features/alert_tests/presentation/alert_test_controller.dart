import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/i18n/app_localizations.dart';

import '../domain/alert_test_models.dart';
import '../services/alert_test_location_service.dart';
import '../services/local_sms_sender_service.dart';

class AlertTestController extends ChangeNotifier {
  AlertTestController({
    required this.input,
    this.locale = const Locale('es', 'CL'),
    AlertTestLocationService? locationService,
    LocalSmsSenderService? smsSenderService,
  })  : location = AlertTestLocation.unavailable(locale: locale),
        _locationService = locationService ?? AlertTestLocationService(),
        _smsSenderService = smsSenderService ?? LocalSmsSenderService();

  final AlertTestInput input;
  final Locale locale;
  final AlertTestLocationService _locationService;
  final LocalSmsSenderService _smsSenderService;

  AlertTestStatus status = AlertTestStatus.preparing;
  AlertTestLocation location;
  bool _isFinished = false;
  bool _isDisposed = false;
  bool _locationPrepared = false;
  bool _smsSent = false;
  bool _smsSending = false;
  bool _smsCancelled = false;

  bool get isSmsSent => _smsSent;
  bool get isSmsSending => _smsSending;
  bool get isSmsCancelled => _smsCancelled;
  bool get isLocationPrepared => _locationPrepared;

  Future<void> start({bool autoSendSms = false}) async {
    await prepareLocation();
    if (autoSendSms) {
      await sendEmergencySms();
    }
  }

  Future<void> prepareLocation() async {
    if (_isFinished || _isDisposed || _locationPrepared) {
      return;
    }
    _setStatus(AlertTestStatus.requestingPermissions);
    _setStatus(AlertTestStatus.gettingLocation);
    final AlertTestLocationResult locationResult =
        await _locationService.getCurrentLocation(locale);
    location = locationResult.location;
    _locationPrepared = true;
    if (_isFinished || _isDisposed) {
      return;
    }
    if (locationResult.permissionDenied) {
      _setStatus(AlertTestStatus.locationPermissionDenied);
    } else if (!_isDisposed) {
      notifyListeners();
    }
  }

  Future<void> sendEmergencySms() async {
    if (_isFinished || _isDisposed || _smsSent || _smsSending || _smsCancelled) {
      return;
    }
    _smsSending = true;
    _setStatus(AlertTestStatus.requestingPermissions);
    _setStatus(AlertTestStatus.sendingSms);
    final LocalSmsSendResult smsResult = await _smsSenderService.sendSms(
      phoneNumber: input.emergencyContactPhone,
      message: buildSmsMessage(),
    );
    _smsSending = false;
    if (_isFinished || _isDisposed) {
      return;
    }
    switch (smsResult) {
      case LocalSmsSendResult.sent:
        _smsSent = true;
        _setStatus(AlertTestStatus.smsSent);
      case LocalSmsSendResult.permissionDenied:
        _setStatus(AlertTestStatus.smsPermissionDenied);
      case LocalSmsSendResult.iosUnavailable:
        _setStatus(AlertTestStatus.iosUnavailable);
      case LocalSmsSendResult.failed:
        _setStatus(AlertTestStatus.smsError);
    }
  }

  void cancelPendingSms() {
    if (_smsSent || _smsSending || _smsCancelled) return;
    _smsCancelled = true;
    _setStatus(AlertTestStatus.smsCancelled);
  }

  String buildSmsMessage() {
    if (input.alertKind == AlertKind.fast) {
      return _buildFastSmsMessage();
    }
    if (input.alertKind == AlertKind.cardiovascular) {
      return _buildCardiovascularSmsMessage();
    }
    return AppLocalizations.translate(
      locale,
      'alert_sms_message',
      <String, Object?>{
        'user': input.userFullName,
        'reason': input.reason == 'emergencia detectada'
            ? AppLocalizations.translate(locale, 'alert_default_reason')
            : input.reason,
        'location': location.smsValue,
        'contact': input.emergencyContactName,
      },
    );
  }

  String _buildFastSmsMessage() {
    final DateTime createdAt = input.createdAt ?? DateTime.now();
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final String timestamp =
        '${twoDigits(createdAt.day)}/${twoDigits(createdAt.month)}/${createdAt.year} '
        '${twoDigits(createdAt.hour)}:${twoDigits(createdAt.minute)}';
    final String omitted = input.omittedModules.isEmpty ? 'Ninguno' : input.omittedModules.join(', ');
    final String profileNotes = input.profileContext.isEmpty ? '' : '\nContexto de perfil:\n${input.profileContext.join('\n')}';
    return '''
ALERTA FAST

La app detectó signos compatibles con posible sospecha de ACV.

Usuario: ${input.userFullName}
Fecha/hora: $timestamp
Motivo: ${input.reason}

Módulos FAST alterados: ${input.fastAlertCount ?? 0}/3
Face: ${input.faceStatus ?? 'No disponible'}
Arm: ${input.armStatus ?? 'No disponible'}
Speech: ${input.speechStatus ?? 'No disponible'}
Módulos omitidos/inconclusos: $omitted

Signos vitales:
Presión arterial: ${input.bloodPressureSummary ?? 'No registrada'}
Pulso: ${input.heartRateSummary ?? 'No registrado'}
$profileNotes

Ubicación aproximada:
${location.smsValue}

Contacto de emergencia usado: ${input.emergencyContactName}

Se recomienda contactar al usuario de inmediato. Si los síntomas son reales, repentinos o persisten, llamar a emergencias/SAMU 131.''';
  }

  String _buildCardiovascularSmsMessage() {
    final DateTime createdAt = input.createdAt ?? DateTime.now();
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final String timestamp =
        '${twoDigits(createdAt.day)}/${twoDigits(createdAt.month)}/${createdAt.year} '
        '${twoDigits(createdAt.hour)}:${twoDigits(createdAt.minute)}';
    return '''
ALERTA CARDIOVASCULAR

La app detectó signos vitales en estado ${input.cardiovascularStatusLabel ?? 'alterado'}.

Usuario: ${input.userFullName}
Edad: ${input.userAgeLabel ?? 'No registrada'}
Evaluación: ${input.cardioAgeContextSummary ?? input.cardioRuleSetSummary ?? 'Contexto de edad no informado'}
Teléfono: ${input.userPhone.isEmpty ? 'No registrado' : input.userPhone}
Fecha/hora: $timestamp

Signos vitales:
Presión arterial: ${input.bloodPressureSummary ?? 'No registrada'}
Pulso: ${input.heartRateSummary ?? 'No registrado'}
Estado: ${input.cardiovascularStatusLabel ?? 'No especificado'}
Motivo principal: ${input.primaryCardioReason ?? 'Signos vitales alterados'}
Categoría presión: ${input.bloodPressureCategoryLabel ?? 'No registrada'}
Categoría pulso: ${input.heartRateCategoryLabel ?? 'No registrada'}

Perfil médico:
Antecedentes: ${input.medicalBackgroundSummary ?? 'No registrados'}
Alergias: ${input.allergiesSummary ?? 'No registradas'}
Información relevante: ${input.relevantProfileSummary ?? 'No registrada'}

Ubicación aproximada:
${location.smsValue}

Contacto de emergencia usado: ${input.emergencyContactName}

Se recomienda contactar al usuario de inmediato. Si presenta dolor de pecho, dificultad para respirar, debilidad, dificultad para hablar, pérdida de visión, desmayo o síntomas neurológicos súbitos, llamar a emergencias/SAMU 131.''';
  }

  void finish() {
    _isFinished = true;
    _setStatus(AlertTestStatus.finished);
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _setStatus(AlertTestStatus nextStatus) {
    if (_isDisposed || (_isFinished && nextStatus != AlertTestStatus.finished)) {
      return;
    }
    status = nextStatus;
    notifyListeners();
  }
}
