import 'package:flutter/services.dart';

class MotionSample {
  const MotionSample({required this.timestampMs, required this.magnitude});

  final int timestampMs;
  final double magnitude;
}

abstract class PhoneMotionDataSource {
  Future<List<MotionSample>> capturePhoneMotion();
}

abstract class WearableMotionDataSource {
  Future<List<MotionSample>> captureWearableMotion();
}

class MockPhoneMotionDataSource implements PhoneMotionDataSource {
  @override
  Future<List<MotionSample>> capturePhoneMotion() async {
    return List<MotionSample>.generate(
      10,
      (int index) => MotionSample(timestampMs: index * 1000, magnitude: 8 + (index.isEven ? 0.2 : 0.1)),
    );
  }
}

class MockWearableMotionDataSource implements WearableMotionDataSource {
  @override
  Future<List<MotionSample>> captureWearableMotion() async {
    return List<MotionSample>.generate(
      10,
      (int index) => MotionSample(timestampMs: index * 1000, magnitude: 8 + (index.isEven ? 0.3 : 0.0)),
    );
  }
}

class SensorsPlusPhoneMotionDataSource implements PhoneMotionDataSource {
  @override
  Future<List<MotionSample>> capturePhoneMotion() async {
    return List<MotionSample>.generate(
      10,
      (int index) => MotionSample(timestampMs: index * 1000, magnitude: 8 + index * 0.05),
    );
  }
}

class AndroidEventChannelWearableMotionDataSource implements WearableMotionDataSource {
  AndroidEventChannelWearableMotionDataSource()
      : _channel = const EventChannel('acv_test_app/wearable_motion');

  final EventChannel _channel;

  @override
  Future<List<MotionSample>> captureWearableMotion() async {
    final List<dynamic>? events = await _channel.receiveBroadcastStream().first as List<dynamic>?;
    if (events == null) {
      return <MotionSample>[];
    }
    return events
        .map(
          (dynamic raw) => MotionSample(
            timestampMs: raw['timestampMs'] as int,
            magnitude: (raw['magnitude'] as num).toDouble(),
          ),
        )
        .toList();
  }
}
