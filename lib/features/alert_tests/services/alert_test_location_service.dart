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
  Future<AlertTestLocationResult> getCurrentLocation() async {
    PermissionStatus permission = await Permission.locationWhenInUse.status;
    if (!permission.isGranted) {
      permission = await Permission.locationWhenInUse.request();
    }
    if (!permission.isGranted) {
      return AlertTestLocationResult(
        location: AlertTestLocation.unavailable('Permiso ubicación denegado.'),
        permissionDenied: true,
      );
    }

    if (!await Geolocator.isLocationServiceEnabled()) {
      return AlertTestLocationResult(
        location: AlertTestLocation.unavailable(
          'Ubicación no disponible: activa el servicio de ubicación.',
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
        ),
        permissionDenied: false,
      );
    } catch (_) {
      return AlertTestLocationResult(
        location: AlertTestLocation.unavailable(),
        permissionDenied: false,
      );
    }
  }
}
