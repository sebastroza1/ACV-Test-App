import 'package:flutter/foundation.dart';

import '../domain/alert_test_models.dart';
import '../services/alert_test_location_service.dart';
import '../services/local_sms_sender_service.dart';

class AlertTestController extends ChangeNotifier {
  AlertTestController({
    required this.input,
    required this.sendSms,
    AlertTestLocationService? locationService,
    LocalSmsSenderService? smsSenderService,
  })  : _locationService = locationService ?? AlertTestLocationService(),
        _smsSenderService = smsSenderService ?? LocalSmsSenderService();

  final AlertTestInput input;
  final bool sendSms;
  final AlertTestLocationService _locationService;
  final LocalSmsSenderService _smsSenderService;

  AlertTestStatus status = AlertTestStatus.preparing;
  AlertTestLocation location = AlertTestLocation.unavailable();
  bool _isFinished = false;
  bool _isDisposed = false;

  Future<void> start() async {
    if (_isFinished || _isDisposed) {
      return;
    }
    if (!sendSms) {
      _setStatus(AlertTestStatus.preview);
      return;
    }

    _setStatus(AlertTestStatus.requestingPermissions);
    _setStatus(AlertTestStatus.gettingLocation);
    final AlertTestLocationResult locationResult =
        await _locationService.getCurrentLocation();
    location = locationResult.location;
    if (_isFinished || _isDisposed) {
      return;
    }
    if (locationResult.permissionDenied) {
      _setStatus(AlertTestStatus.locationPermissionDenied);
    } else if (!_isDisposed) {
      notifyListeners();
    }

    _setStatus(AlertTestStatus.requestingPermissions);
    _setStatus(AlertTestStatus.sendingSms);
    final LocalSmsSendResult smsResult = await _smsSenderService.sendSms(
      phoneNumber: input.emergencyContactPhone,
      message: buildSmsMessage(),
    );
    switch (smsResult) {
      case LocalSmsSendResult.sent:
        _setStatus(AlertTestStatus.smsSent);
      case LocalSmsSendResult.permissionDenied:
        _setStatus(AlertTestStatus.smsPermissionDenied);
      case LocalSmsSendResult.iosUnavailable:
        _setStatus(AlertTestStatus.iosUnavailable);
      case LocalSmsSendResult.failed:
        _setStatus(AlertTestStatus.smsError);
    }
  }

  String buildSmsMessage() {
    return 'Hola ${input.emergencyContactName}, este es un mensaje de prueba de ACV Test.\n\n'
        'El usuario ${input.userFullName} te ha registrado como contacto de emergencia.\n\n'
        'Ubicación actual aproximada:\n${location.smsValue}\n\n'
        'Este mensaje fue enviado desde la app ACV Test para probar el sistema de alertas.';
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
