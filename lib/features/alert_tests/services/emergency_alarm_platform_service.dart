import 'package:flutter/services.dart';

class EmergencyAlarmPlatformService {
  const EmergencyAlarmPlatformService();

  static const MethodChannel _channel = MethodChannel('acv_test_app/emergency_alarm');

  Future<void> startEmergencyMode() async {
    await _channel.invokeMethod<void>('startEmergencyMode');
  }

  Future<void> stopEmergencyMode() async {
    await _channel.invokeMethod<void>('stopEmergencyMode');
  }

  Future<void> keepEmergencyModeAlive() async {
    await _channel.invokeMethod<void>('keepEmergencyModeAlive');
  }
}
