import 'dart:async';

import 'package:sensors_plus/sensors_plus.dart';

import '../models/smartwatch_data.dart';

class SmartwatchSensorService {
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  StreamSubscription<GyroscopeEvent>? _gyroscopeSubscription;
  AccelerometerEvent? _accelerometerEvent;
  GyroscopeEvent? _gyroscopeEvent;

  final StreamController<SmartwatchData> _controller = StreamController<SmartwatchData>.broadcast();

  Stream<SmartwatchData> get movementStream => _controller.stream;

  void startPhoneFallback() {
    stop();
    _accelerometerSubscription = accelerometerEventStream().listen((AccelerometerEvent event) {
      _accelerometerEvent = event;
      _emit();
    });
    _gyroscopeSubscription = gyroscopeEventStream().listen((GyroscopeEvent event) {
      _gyroscopeEvent = event;
      _emit();
    });
  }

  void stop() {
    _accelerometerSubscription?.cancel();
    _gyroscopeSubscription?.cancel();
    _accelerometerSubscription = null;
    _gyroscopeSubscription = null;
  }

  void dispose() {
    stop();
    _controller.close();
  }

  void _emit() {
    _controller.add(SmartwatchData(
      accelerometerX: _accelerometerEvent?.x,
      accelerometerY: _accelerometerEvent?.y,
      accelerometerZ: _accelerometerEvent?.z,
      gyroscopeX: _gyroscopeEvent?.x,
      gyroscopeY: _gyroscopeEvent?.y,
      gyroscopeZ: _gyroscopeEvent?.z,
      movementSource: 'Teléfono',
      lastUpdated: DateTime.now(),
      statusMessage: 'Datos del smartwatch no disponibles desde el plugin actual. Fuente actual: teléfono.',
    ));
  }
}
