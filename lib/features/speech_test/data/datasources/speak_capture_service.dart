import 'dart:math';

class CaptureQualityGateResult {
  const CaptureQualityGateResult({
    required this.status,
    required this.flags,
    required this.noiseFloor,
    required this.clippingRatio,
    required this.meanLevel,
  });

  final String status;
  final List<String> flags;
  final double noiseFloor;
  final double clippingRatio;
  final double meanLevel;
}

class SpeakCaptureMetrics {
  const SpeakCaptureMetrics({
    required this.rawAudioLevels,
    required this.speechLevels,
    required this.startedAt,
    required this.endedAt,
    required this.firstSpeechAt,
    required this.pauseDurationsMs,
    required this.transcript,
  });

  final List<double> rawAudioLevels;
  final List<double> speechLevels;
  final DateTime startedAt;
  final DateTime endedAt;
  final DateTime? firstSpeechAt;
  final List<int> pauseDurationsMs;
  final String transcript;
}

class SpeakCaptureService {
  const SpeakCaptureService();

  CaptureQualityGateResult evaluateQuality(SpeakCaptureMetrics metrics) {
    final List<String> flags = <String>[];
    final int durationMs = metrics.endedAt.difference(metrics.startedAt).inMilliseconds;

    if (metrics.transcript.trim().isEmpty) {
      flags.add('speech_empty');
    }
    if (durationMs < 900) {
      flags.add('speech_too_short');
    }

    if (metrics.rawAudioLevels.isNotEmpty) {
      final List<double> sorted = <double>[...metrics.rawAudioLevels]..sort();
      final double noiseFloor = sorted[(sorted.length * 0.2).floor().clamp(0, sorted.length - 1)];
      final double meanLevel = metrics.rawAudioLevels.reduce((double a, double b) => a + b) / metrics.rawAudioLevels.length;
      final int clippingCount = metrics.rawAudioLevels.where((double e) => e >= 0.98).length;
      final double clippingRatio = clippingCount / metrics.rawAudioLevels.length;

      if (meanLevel < 0.08) {
        flags.add('speech_low_volume');
      }
      if ((noiseFloor > 0.22) && ((meanLevel - noiseFloor) < 0.15)) {
        flags.add('speech_too_noisy');
      }
      if (clippingRatio > 0.08) {
        flags.add('speech_clipping_detected');
      }

      return CaptureQualityGateResult(
        status: flags.isEmpty ? 'quality_ok' : (flags.contains('speech_empty') || flags.contains('speech_too_short') ? 'quality_failed' : 'quality_degraded'),
        flags: flags,
        noiseFloor: noiseFloor,
        clippingRatio: clippingRatio,
        meanLevel: meanLevel,
      );
    }

    return CaptureQualityGateResult(
      status: flags.isEmpty ? 'quality_unknown' : 'quality_failed',
      flags: flags,
      noiseFloor: 0,
      clippingRatio: 0,
      meanLevel: 0,
    );
  }

  double normalizeLevel({required double rawLevel, required double maxObservedLevel}) {
    final double positiveLevel = rawLevel < 0 ? 0 : rawLevel;
    return (positiveLevel / max(maxObservedLevel, 1)).clamp(0, 1).toDouble();
  }
}
