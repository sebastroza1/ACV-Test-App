import 'dart:async';

import 'package:sensors_plus/sensors_plus.dart';

import '../models/arm_imu_sample.dart';

class ArmSensorService {
  Stream<ArmImuSample> streamSamples() {
    final StreamController<ArmImuSample> controller = StreamController<ArmImuSample>();
    AccelerometerEvent? latestAcc;
    final StreamSubscription<AccelerometerEvent> accSub =
        accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen((AccelerometerEvent e) {
      latestAcc = e;
    });
    final StreamSubscription<GyroscopeEvent> gyroSub =
        gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval).listen((GyroscopeEvent gyro) {
      final AccelerometerEvent? acc = latestAcc;
      if (acc == null) return;
      controller.add(
        ArmImuSample(
          timestampUs: DateTime.now().microsecondsSinceEpoch,
          accX: acc.x,
          accY: acc.y,
          accZ: acc.z,
          gyroX: gyro.x,
          gyroY: gyro.y,
          gyroZ: gyro.z,
        ),
      );
    });
    controller.onCancel = () async {
      await accSub.cancel();
      await gyroSub.cancel();
    };
    return controller.stream;
  }
}
