import 'package:acv_test_app/features/speech_test/data/datasources/speak_capture_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('flags clipping when needed', () {
    const SpeakCaptureService service = SpeakCaptureService();
    final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
    final DateTime end = DateTime(2026, 1, 1, 10, 0, 2);

    final CaptureQualityGateResult result = service.evaluateQuality(
      SpeakCaptureMetrics(
        rawAudioLevels: const <double>[0.005, 0.006, 0.99, 1.0, 0.02, 0.03],
        speechLevels: const <double>[0.99, 1.0],
        startedAt: start,
        endedAt: end,
        firstSpeechAt: start.add(const Duration(milliseconds: 500)),
        pauseDurationsMs: const <int>[220, 500],
        transcript: 'hola',
      ),
    );

    expect(result.flags, isNot(contains('speech_low_volume')));
    expect(result.flags, contains('speech_clipping_detected'));
    expect(result.status, 'quality_invalid');
  });

  test('flags empty and short capture', () {
    const SpeakCaptureService service = SpeakCaptureService();
    final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
    final DateTime end = DateTime(2026, 1, 1, 10, 0, 0, 700);

    final CaptureQualityGateResult result = service.evaluateQuality(
      SpeakCaptureMetrics(
        rawAudioLevels: const <double>[0.01, 0.02],
        speechLevels: const <double>[],
        startedAt: start,
        endedAt: end,
        firstSpeechAt: null,
        pauseDurationsMs: const <int>[],
        transcript: '',
      ),
    );

    expect(result.status, 'quality_invalid');
    expect(result.flags, contains('no_speech_detected'));
    expect(result.flags, contains('speech_too_short'));
  });

  test('flags noisy audio without turning it into speech risk', () {
    const SpeakCaptureService service = SpeakCaptureService();
    final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
    final DateTime end = DateTime(2026, 1, 1, 10, 0, 3);

    final CaptureQualityGateResult result = service.evaluateQuality(
      SpeakCaptureMetrics(
        rawAudioLevels: const <double>[0.25, 0.24, 0.28, 0.29, 0.27, 0.3, 0.31, 0.28],
        speechLevels: const <double>[0.29, 0.3, 0.31],
        startedAt: start,
        endedAt: end,
        firstSpeechAt: start.add(const Duration(milliseconds: 900)),
        pauseDurationsMs: const <int>[],
        transcript: 'hola',
      ),
    );

    expect(result.status, 'quality_noisy');
    expect(result.flags, contains('speech_too_noisy'));
    expect(result.noiseFloorDbfs, greaterThan(-35));
  });

  test('flags no speech in otherwise quiet audio', () {
    const SpeakCaptureService service = SpeakCaptureService();
    final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
    final DateTime end = DateTime(2026, 1, 1, 10, 0, 3);

    final CaptureQualityGateResult result = service.evaluateQuality(
      SpeakCaptureMetrics(
        rawAudioLevels: const <double>[0.004, 0.005, 0.004, 0.006, 0.005, 0.004],
        speechLevels: const <double>[],
        startedAt: start,
        endedAt: end,
        firstSpeechAt: null,
        pauseDurationsMs: const <int>[],
        transcript: '',
      ),
    );

    expect(result.status, 'quality_no_speech_detected');
    expect(result.flags, contains('no_speech_detected'));
    expect(result.flags, isNot(contains('speech_too_noisy')));
  });
}
