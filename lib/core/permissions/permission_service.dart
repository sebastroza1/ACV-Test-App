import 'package:permission_handler/permission_handler.dart';

import '../errors/failures.dart';
import '../utils/result.dart';
import 'package:dartz/dartz.dart';

/// Servicio común para solicitar permisos de hardware de forma uniforme.
class PermissionService {
  Future<Result<void>> requestFastPermissions() async {
    final statuses = await [
      Permission.camera,
      Permission.microphone,
      Permission.sensors,
    ].request();

    final denied = statuses.values.any((status) => !status.isGranted);
    if (denied) {
      return const Left(PermissionFailure('Permisos requeridos no concedidos'));
    }
    return const Right(null);
  }
}
