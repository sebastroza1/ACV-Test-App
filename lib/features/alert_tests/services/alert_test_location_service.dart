import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import '../domain/alert_test_models.dart';

class AlertTestLocationResult {
  const AlertTestLocationResult({
    required this.location,
    required this.permissionDenied,
  });

  final AlertTestLocation location;
  final bool permissionDenied;
}

class AlertTestLocationService {
  Future<AlertTestLocationResult> getCurrentLocation([Locale locale = const Locale('es', 'CL')]) async {
    PermissionStatus permission = await Permission.locationWhenInUse.status;
    if (!permission.isGranted) {
      permission = await Permission.locationWhenInUse.request();
    }
    if (!permission.isGranted) {
      return AlertTestLocationResult(
        location: AlertTestLocation.unavailable(
          reasonKey: 'alert_location_permission_denied',
          locale: locale,
        ),
        permissionDenied: true,
      );
    }

    if (!await Geolocator.isLocationServiceEnabled()) {
      return AlertTestLocationResult(
        location: AlertTestLocation.unavailable(
          reasonKey: 'alert_location_service_disabled',
          locale: locale,
        ),
        permissionDenied: false,
      );
    }

    try {
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return AlertTestLocationResult(
        location: AlertTestLocation.available(
          latitude: position.latitude,
          longitude: position.longitude,
          locale: locale,
        ),
        permissionDenied: false,
      );
    } catch (_) {
      return AlertTestLocationResult(
        location: AlertTestLocation.unavailable(locale: locale),
        permissionDenied: false,
      );
    }
  }
}
