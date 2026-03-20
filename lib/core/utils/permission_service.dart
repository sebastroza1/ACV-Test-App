import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  Future<Map<Permission, PermissionStatus>> requestFastPermissions() {
    return <Permission>[
      Permission.microphone,
      Permission.camera,
      Permission.bluetooth,
    ].request();
  }
}
