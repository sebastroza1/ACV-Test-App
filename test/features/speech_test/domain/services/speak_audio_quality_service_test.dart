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

  test('flags too short voiced duration under 800ms', () {
    final result = service.analyzeLevels(
      rawLevels: <double>[...List<double>.filled(25, 0.01), ...List<double>.filled(20, 0.2)],
      totalDurationMs: 900,
      wordCount: 1,
      hasTranscript: true,
    );

    expect(result.status.name, 'failed');
    expect(result.metrics.voicedDurationMs, lessThan(800));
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

  test('flags clipping above one percent', () {
    final result = service.analyzeLevels(
      rawLevels: <double>[...List<double>.filled(25, 0.01), ...List<double>.filled(80, 0.22), 1, 1],
      totalDurationMs: 2140,
      wordCount: 3,
      hasTranscript: true,
    );

    expect(result.status.name, 'failed');
    expect(result.metrics.clippingRatio, greaterThan(0.01));
    expect(result.flags, contains('speech_clipping_detected'));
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
