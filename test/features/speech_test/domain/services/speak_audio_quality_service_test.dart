import 'package:acv_test_app/features/speech_test/domain/services/speak_audio_quality_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const SpeakAudioQualityService service = SpeakAudioQualityService();

  test('flags empty audio as failed quality', () {
    final result = service.analyzeLevels(
      rawLevels: const <double>[],
      totalDurationMs: 0,
      wordCount: 0,
      hasTranscript: false,
    );

    expect(result.status.name, 'failed');
    expect(result.flags, contains('speech_empty'));
    expect(result.flags, contains('speech_unstable_capture'));
  });

  test('treats short voiced duration with transcript as degraded but scoreable', () {
    final result = service.analyzeLevels(
      rawLevels: <double>[...List<double>.filled(25, 0.01), ...List<double>.filled(30, 0.2)],
      totalDurationMs: 1100,
      wordCount: 1,
      hasTranscript: true,
    );

    expect(result.status.name, 'degraded');
    expect(result.metrics.voicedDurationMs, inInclusiveRange(400, 800));
    expect(result.flags, contains('speech_too_short'));
  });

  test('fails extremely short voiced duration even with transcript', () {
    final result = service.analyzeLevels(
      rawLevels: <double>[...List<double>.filled(25, 0.01), ...List<double>.filled(10, 0.2)],
      totalDurationMs: 700,
      wordCount: 1,
      hasTranscript: true,
    );

    expect(result.status.name, 'failed');
    expect(result.metrics.voicedDurationMs, lessThan(400));
    expect(result.flags, contains('speech_too_short'));
  });

  test('flags noisy audio with poor voice/noise separation', () {
    final result = service.analyzeLevels(
      rawLevels: <double>[...List<double>.filled(25, 0.18), ...List<double>.filled(80, 0.2)],
      totalDurationMs: 2100,
      wordCount: 3,
      hasTranscript: true,
    );

    expect(result.status.name, 'failed');
    expect(result.flags, contains('speech_too_noisy'));
  });

  test('treats mild consecutive clipping as degraded', () {
    final result = service.analyzeLevels(
      rawLevels: <double>[...List<double>.filled(25, 0.01), ...List<double>.filled(80, 0.22), 1, 1],
      totalDurationMs: 2140,
      wordCount: 3,
      hasTranscript: true,
    );

    expect(result.status.name, 'degraded');
    expect(result.metrics.clippingRatio, greaterThan(0.01));
    expect(result.flags, contains('speech_clipping_detected'));
  });

  test('fails severe consecutive clipping above five percent', () {
    final result = service.analyzeLevels(
      rawLevels: <double>[...List<double>.filled(25, 0.01), ...List<double>.filled(60, 0.22), ...List<double>.filled(10, 1)],
      totalDurationMs: 1900,
      wordCount: 3,
      hasTranscript: true,
    );

    expect(result.status.name, 'failed');
    expect(result.metrics.clippingRatio, greaterThan(0.05));
    expect(result.flags, contains('speech_clipping_detected'));
  });

  test('does not count initial or trailing silence as internal pause', () {
    final result = service.analyzeLevels(
      rawLevels: <double>[
        ...List<double>.filled(25, 0.01),
        ...List<double>.filled(60, 0.25),
        ...List<double>.filled(50, 0.01),
      ],
      totalDurationMs: 2700,
      wordCount: 4,
      hasTranscript: true,
    );

    expect(result.metrics.onsetLatencyMs, closeTo(500, 40));
    expect(result.metrics.pauseCount, 0);
    expect(result.metrics.pauseRatio, 0);
    expect(result.metrics.maxPauseMs, 0);
  });

  test('counts only real internal pauses inside speech window', () {
    final result = service.analyzeLevels(
      rawLevels: <double>[
        ...List<double>.filled(25, 0.01),
        ...List<double>.filled(30, 0.25),
        ...List<double>.filled(15, 0.01),
        ...List<double>.filled(30, 0.25),
        ...List<double>.filled(50, 0.01),
      ],
      totalDurationMs: 3000,
      wordCount: 6,
      hasTranscript: true,
    );

    expect(result.metrics.pauseCount, 1);
    expect(result.metrics.meanPauseMs, closeTo(300, 40));
    expect(result.metrics.maxPauseMs, closeTo(300, 40));
  });

  test('clamps impossible speech and articulation rates', () {
    final result = service.analyzeLevels(
      rawLevels: <double>[...List<double>.filled(25, 0.01), ...List<double>.filled(30, 0.25)],
      totalDurationMs: 1100,
      wordCount: 200,
      hasTranscript: true,
    );

    expect(result.metrics.speechRateWpm, lessThanOrEqualTo(250));
    expect(result.metrics.articulationRateWpm, lessThanOrEqualTo(300));
  });

  test('treats mildly low volume as degraded but still scoreable', () {
    final result = service.analyzeLevels(
      rawLevels: <double>[...List<double>.filled(25, 0.0001), ...List<double>.filled(100, 0.007)],
      totalDurationMs: 2500,
      wordCount: 4,
      hasTranscript: true,
    );

    expect(result.status.name, 'degraded');
    expect(result.flags, contains('speech_low_volume'));
  });

  test('computes conservative metrics for clean speech without quality flags', () {
    final result = service.analyzeLevels(
      rawLevels: <double>[...List<double>.filled(25, 0.01), ...List<double>.filled(100, 0.25)],
      totalDurationMs: 2500,
      wordCount: 5,
      hasTranscript: true,
    );

    expect(result.status.name, 'ok');
    expect(result.flags, isEmpty);
    expect(result.metrics.noiseFloorDbfs, lessThan(result.metrics.averageLevelDbfs));
    expect(result.metrics.articulationRateWpm, greaterThan(0));
  });
}
