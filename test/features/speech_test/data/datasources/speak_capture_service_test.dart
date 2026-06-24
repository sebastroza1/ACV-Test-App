import 'dart:io';

import 'package:acv_test_app/features/speech_test/data/datasources/speak_capture_service.dart';
import 'package:acv_test_app/features/speech_test/domain/entities/speak_audio_metrics.dart';
import 'package:acv_test_app/features/speech_test/domain/entities/speak_audio_quality.dart';
import 'package:acv_test_app/features/speech_test/domain/entities/speak_result_model.dart';
import 'package:acv_test_app/features/speech_test/domain/services/speak_audio_quality_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('evaluateQuality delegates to SpeakAudioQualityService when raw levels are present', () {
    final _FakeQualityService qualityService = _FakeQualityService();
    final SpeakCaptureService service = SpeakCaptureService(qualityService: qualityService);
    final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
    final DateTime end = DateTime(2026, 1, 1, 10, 0, 2);

    final CaptureQualityGateResult result = service.evaluateQuality(
      SpeakCaptureMetrics(
        rawAudioLevels: const <double>[0.03, 0.04, 0.99],
        speechLevels: const <double>[0.99],
        startedAt: start,
        endedAt: end,
        firstSpeechAt: start.add(const Duration(milliseconds: 500)),
        pauseDurationsMs: const <int>[220, 500],
        transcript: 'hola',
      ),
    );

    expect(qualityService.calls, 1);
    expect(qualityService.lastRawLevels, const <double>[0.03, 0.04, 0.99]);
    expect(result.status, 'quality_ok');
    expect(result.noiseFloor, -45);
    expect(result.meanLevel, 0.2);
    expect(result.metrics.speechRateWpm, 60);
    expect(result.metrics.pauseCount, 0);
  });

  test('flags clean raw levels as quality ok', () {
    const SpeakCaptureService service = SpeakCaptureService();
    final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
    final DateTime end = DateTime(2026, 1, 1, 10, 0, 3);

    final CaptureQualityGateResult result = service.evaluateQuality(
      SpeakCaptureMetrics(
        rawAudioLevels: <double>[...List<double>.filled(25, 0.01), ...List<double>.filled(125, 0.25)],
        speechLevels: const <double>[0.25],
        startedAt: start,
        endedAt: end,
        firstSpeechAt: start.add(const Duration(milliseconds: 500)),
        pauseDurationsMs: const <int>[],
        transcript: 'hola mundo claro',
      ),
    );

    expect(result.status, 'quality_ok');
    expect(result.flags, isEmpty);
  });

  test('flags clipping when needed', () {
    const SpeakCaptureService service = SpeakCaptureService();
    final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
    final DateTime end = DateTime(2026, 1, 1, 10, 0, 2);

    final CaptureQualityGateResult result = service.evaluateQuality(
      SpeakCaptureMetrics(
        rawAudioLevels: const <double>[0.03, 0.04, 0.99, 1.0, 0.2, 0.3],
        speechLevels: const <double>[0.99, 1.0],
        startedAt: start,
        endedAt: end,
        firstSpeechAt: start.add(const Duration(milliseconds: 500)),
        pauseDurationsMs: const <int>[220, 500],
        transcript: 'hola',
      ),
    );

    expect(result.flags, contains('speech_clipping_detected'));
  });

  test('flags noisy raw levels with poor separation', () {
    const SpeakCaptureService service = SpeakCaptureService();
    final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
    final DateTime end = DateTime(2026, 1, 1, 10, 0, 2);

    final CaptureQualityGateResult result = service.evaluateQuality(
      SpeakCaptureMetrics(
        rawAudioLevels: <double>[...List<double>.filled(25, 0.18), ...List<double>.filled(80, 0.2)],
        speechLevels: const <double>[0.2],
        startedAt: start,
        endedAt: end,
        firstSpeechAt: start.add(const Duration(milliseconds: 500)),
        pauseDurationsMs: const <int>[],
        transcript: 'hola ruido',
      ),
    );

    expect(result.status, 'quality_failed');
    expect(result.flags, contains('speech_too_noisy'));
  });

  test('flags empty and short capture', () {
    const SpeakCaptureService service = SpeakCaptureService();
    final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
    final DateTime end = DateTime(2026, 1, 1, 10, 0, 0, 700);

    final CaptureQualityGateResult result = service.evaluateQuality(
      SpeakCaptureMetrics(
        rawAudioLevels: const <double>[],
        speechLevels: const <double>[],
        startedAt: start,
        endedAt: end,
        firstSpeechAt: null,
        pauseDurationsMs: const <int>[],
        transcript: '',
      ),
    );

    expect(result.status, 'quality_failed');
    expect(result.flags, contains('speech_empty'));
    expect(result.flags, contains('speech_unstable_capture'));
  });

  test('does not contain duplicate constructors or CaptureQualityGateResult fields', () {
    final String source = File('lib/features/speech_test/data/datasources/speak_capture_service.dart').readAsStringSync();

    expect(RegExp(r'const SpeakCaptureService\(').allMatches(source), hasLength(1));
    final String resultReturn = source.substring(source.indexOf('return CaptureQualityGateResult('));
    expect(RegExp(r'\bstatus:').allMatches(resultReturn), hasLength(1));
    expect(RegExp(r'\bflags:').allMatches(resultReturn), hasLength(1));
    expect(RegExp(r'\bnoiseFloor:').allMatches(resultReturn), hasLength(1));
    expect(RegExp(r'\bclippingRatio:').allMatches(resultReturn), hasLength(1));
    expect(RegExp(r'\bmeanLevel:').allMatches(resultReturn), hasLength(1));
    expect(RegExp(r'\bmetrics:').allMatches(resultReturn), hasLength(1));
  });
}

class _FakeQualityService extends SpeakAudioQualityService {
  int calls = 0;
  List<double> lastRawLevels = const <double>[];

  @override
  SpeakAudioQuality analyzeLevels({
    required List<double> rawLevels,
    required int totalDurationMs,
    required int wordCount,
    required bool hasTranscript,
  }) {
    calls++;
    lastRawLevels = rawLevels;
    return const SpeakAudioQuality(
      status: SpeakQualityStatus.ok,
      flags: <String>[],
      metrics: SpeakAudioMetrics(
        frameMs: 20,
        totalDurationMs: 2000,
        voicedDurationMs: 1200,
        firstSpeechFrame: 25,
        lastSpeechFrame: 84,
        speechWindowDurationMs: 1200,
        onsetLatencyMs: 500,
        pauseCount: 0,
        longPauseCount: 0,
        meanPauseMs: 0,
        maxPauseMs: 0,
        pauseRatio: 0,
        averageLevel: 0.2,
        averageLevelDbfs: -14,
        noiseFloorDbfs: -45,
        clippingRatio: 0,
        speechRateWpm: 60,
        articulationRateWpm: 80,
      ),
    );
  }
}
