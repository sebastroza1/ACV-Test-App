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

  Future<void> start() async {
    if (_isFinished || _isDisposed) {
      return;
    }
    _setStatus(AlertTestStatus.requestingPermissions);
    _setStatus(AlertTestStatus.gettingLocation);
    final AlertTestLocationResult locationResult =
        await _locationService.getCurrentLocation(locale);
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
