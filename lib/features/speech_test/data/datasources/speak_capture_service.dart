import 'dart:math';

import '../../domain/entities/speak_audio_metrics.dart';
import '../../domain/services/speak_audio_quality_service.dart';

class CaptureQualityGateResult {
  const CaptureQualityGateResult({
    required this.status,
    required this.flags,
    required this.noiseFloor,
    required this.clippingRatio,
    required this.meanLevel,
    required this.metrics,
  });

  final String status;
  final List<String> flags;
  final double noiseFloor;
  final double clippingRatio;
  final double meanLevel;
  final SpeakAudioMetrics metrics;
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
  const SpeakCaptureService({this.qualityService = const SpeakAudioQualityService()});

  final SpeakAudioQualityService qualityService;

  CaptureQualityGateResult evaluateQuality(SpeakCaptureMetrics metrics) {
    final int durationMs = metrics.endedAt.difference(metrics.startedAt).inMilliseconds;
    final int words = metrics.transcript.split(RegExp(r'\s+')).where((String token) => token.isNotEmpty).length;
    final quality = qualityService.analyzeLevels(
      rawLevels: metrics.rawAudioLevels,
      totalDurationMs: durationMs,
      wordCount: words,
      hasTranscript: metrics.transcript.trim().isNotEmpty,
    );

    return CaptureQualityGateResult(
      status: switch (quality.status.name) {
        'ok' => 'quality_ok',
        'failed' => 'quality_failed',
        'degraded' => 'quality_degraded',
        _ => 'quality_unknown',
      },
      flags: quality.flags,
      noiseFloor: quality.metrics.noiseFloorDbfs,
      clippingRatio: quality.metrics.clippingRatio,
      meanLevel: quality.metrics.averageLevel,
      metrics: quality.metrics,
    );
  }

  double normalizeLevel({required double rawLevel, required double maxObservedLevel}) {
    final double positiveLevel = rawLevel < 0 ? 0 : rawLevel;
    return (positiveLevel / max(maxObservedLevel, 1)).clamp(0, 1).toDouble();
  }
}
