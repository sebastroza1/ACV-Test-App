import '../datasources/motion_data_sources.dart';

class MotionMetrics {
  const MotionMetrics({
    required this.symmetry,
    required this.startDelayMs,
    required this.stability,
  });

  final double symmetry;
  final int startDelayMs;
  final double stability;
}

class MotionSignalProcessor {
  const MotionSignalProcessor();

  MotionMetrics process({
    required List<MotionSample> phoneSamples,
    required List<MotionSample> wearableSamples,
  }) {
    final List<MotionSample> alignedPhone = _interpolate(_window(_align(phoneSamples)));
    final List<MotionSample> alignedWearable = _interpolate(_window(_align(wearableSamples)));
    final int usableLength = alignedPhone.length < alignedWearable.length
        ? alignedPhone.length
        : alignedWearable.length;
    if (usableLength == 0) {
      return const MotionMetrics(symmetry: 0, startDelayMs: 4000, stability: 10);
    }

    final List<double> diffs = List<double>.generate(
      usableLength,
      (int index) => (alignedPhone[index].magnitude - alignedWearable[index].magnitude).abs(),
    );
    final double averageDiff = diffs.reduce((double a, double b) => a + b) / diffs.length;
    final double variance = diffs
            .map((double diff) => (diff - averageDiff) * (diff - averageDiff))
            .reduce((double a, double b) => a + b) /
        diffs.length;
    final int startDelay = (alignedWearable.first.timestampMs - alignedPhone.first.timestampMs).abs();

    return MotionMetrics(
      symmetry: (1 - (averageDiff / 10)).clamp(0, 1).toDouble(),
      startDelayMs: startDelay,
      stability: variance,
    );
  }

  List<MotionSample> _align(List<MotionSample> samples) {
    if (samples.isEmpty) {
      return samples;
    }
    final int offset = samples.first.timestampMs;
    return samples
        .map((MotionSample sample) => MotionSample(
              timestampMs: sample.timestampMs - offset,
              magnitude: sample.magnitude,
            ))
        .toList();
  }

  List<MotionSample> _window(List<MotionSample> samples) {
    return samples.where((MotionSample sample) => sample.timestampMs <= 10000).toList();
  }

  List<MotionSample> _interpolate(List<MotionSample> samples) {
    if (samples.length < 2) {
      return samples;
    }
    final List<MotionSample> result = <MotionSample>[samples.first];
    for (int index = 1; index < samples.length; index++) {
      final MotionSample previous = samples[index - 1];
      final MotionSample current = samples[index];
      if (current.timestampMs - previous.timestampMs > 1000) {
        final int midpoint = previous.timestampMs + ((current.timestampMs - previous.timestampMs) ~/ 2);
        result.add(MotionSample(
          timestampMs: midpoint,
          magnitude: (previous.magnitude + current.magnitude) / 2,
        ));
      }
      result.add(current);
    }
    return result;
  }
}
