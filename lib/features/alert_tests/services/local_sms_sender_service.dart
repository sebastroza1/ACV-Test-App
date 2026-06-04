import 'dart:io';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

enum LocalSmsSendResult { sent, permissionDenied, iosUnavailable, failed }

class LocalSmsSenderService {
  static const MethodChannel _channel = MethodChannel('acv_test_app/local_sms');

  Future<LocalSmsSendResult> sendSms({
    required String phoneNumber,
    required String message,
  }) async {
    if (Platform.isIOS) {
      return LocalSmsSendResult.iosUnavailable;
    }
    if (!Platform.isAndroid) {
      return LocalSmsSendResult.failed;
    }

    PermissionStatus permission = await Permission.sms.status;
    if (!permission.isGranted) {
      permission = await Permission.sms.request();
    }
    if (!permission.isGranted) {
      return LocalSmsSendResult.permissionDenied;
    }

    try {
      await _channel.invokeMethod<void>('sendSms', <String, String>{
        'phoneNumber': phoneNumber,
        'message': message,
      });
      return LocalSmsSendResult.sent;
    } on PlatformException {
      return LocalSmsSendResult.failed;
    }
  }
}
