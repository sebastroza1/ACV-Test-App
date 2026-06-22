import 'dart:math';

class CaptureQualityGateResult {
  const CaptureQualityGateResult({
    required this.status,
    required this.flags,
    required this.noiseFloor,
    required this.noiseFloorDbfs,
    required this.clippingRatio,
    required this.meanLevel,
  });

  final String status;
  final List<String> flags;
  final double noiseFloor;
  final double noiseFloorDbfs;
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

    if (durationMs < 900) {
      flags.add('speech_too_short');
    }

    if (metrics.rawAudioLevels.isNotEmpty) {
      final List<double> levels = metrics.rawAudioLevels.map((double e) => e.clamp(0, 1).toDouble()).toList();
      final int calibrationFrames = (levels.length * 0.2).round().clamp(1, levels.length).toInt();
      final List<double> calibration = levels.take(calibrationFrames).toList()..sort();
      final double noiseFloor = _percentile(calibration, 0.5);
      final double noiseFloorDbfs = _dbfs(noiseFloor);
      final double meanLevel = levels.reduce((double a, double b) => a + b) / levels.length;
      final int clippingCount = levels.where((double e) => e >= 0.98).length;
      final double clippingRatio = clippingCount / levels.length;
      final double voiceThreshold = (noiseFloor * _dbGain(6)).clamp(0.02, 1).toDouble();
      final int minVoiceFrames = _framesForMs(levels.length, durationMs, 100);
      final int voiceFrames = levels.where((double e) => e > voiceThreshold).length;
      final bool voiceDetected = voiceFrames >= minVoiceFrames;
      final double speechMean = metrics.speechLevels.isEmpty
          ? 0
          : metrics.speechLevels.reduce((double a, double b) => a + b) / metrics.speechLevels.length;
      final double separationDb = speechMean <= 0 ? 0 : _dbfs(speechMean) - noiseFloorDbfs;

      if (noiseFloorDbfs > -35 || separationDb < 6 && voiceDetected) {
        flags.add('speech_too_noisy');
      }
      if (clippingRatio > 0.01) {
        flags.add('speech_clipping_detected');
      }
      if (!voiceDetected || metrics.transcript.trim().isEmpty) {
        flags.add('no_speech_detected');
      }
      if (voiceDetected && speechMean < 0.04) {
        flags.add('speech_low_volume');
      }

      final bool invalid = flags.contains('speech_too_short') || flags.contains('speech_clipping_detected');
      final bool noisy = flags.contains('speech_too_noisy');
      final String status = invalid
          ? 'quality_invalid'
          : noisy
              ? 'quality_noisy'
              : flags.contains('no_speech_detected')
                  ? 'quality_no_speech_detected'
                  : 'quality_ok';

      return CaptureQualityGateResult(
        status: status,
        flags: flags,
        noiseFloor: noiseFloor,
        noiseFloorDbfs: noiseFloorDbfs,
        clippingRatio: clippingRatio,
        meanLevel: meanLevel,
      );
    }

    if (metrics.transcript.trim().isEmpty) {
      flags.add('no_speech_detected');
    }

    return CaptureQualityGateResult(
      status: flags.isEmpty ? 'quality_unknown' : 'quality_no_speech_detected',
      flags: flags,
      noiseFloor: 0,
      noiseFloorDbfs: -120,
      clippingRatio: 0,
      meanLevel: 0,
    );
  }

  int _framesForMs(int totalFrames, int durationMs, int ms) {
    if (durationMs <= 0 || totalFrames <= 0) return 1;
    return max(1, (totalFrames * (ms / durationMs)).ceil());
  }

  double _percentile(List<double> sorted, double ratio) {
    if (sorted.isEmpty) return 0;
    final int index = (sorted.length * ratio).floor().clamp(0, sorted.length - 1).toInt();
    return sorted[index];
  }

  double _dbfs(double level) => 20 * log(max(level, 0.000001)) / ln10;

  double _dbGain(double db) => pow(10, db / 20).toDouble();

  double normalizeLevel({required double rawLevel, required double maxObservedLevel}) {
    final double positiveLevel = rawLevel < 0 ? 0 : rawLevel;
    return (positiveLevel / max(maxObservedLevel, 1)).clamp(0, 1).toDouble();
  }
}
