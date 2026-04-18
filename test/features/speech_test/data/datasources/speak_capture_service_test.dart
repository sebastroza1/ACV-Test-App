import 'package:acv_test_app/features/speech_test/data/datasources/speak_capture_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('flags low volume and clipping when needed', () {
    const SpeakCaptureService service = SpeakCaptureService();
    final DateTime start = DateTime(2026, 1, 1, 10, 0, 0);
    final DateTime end = DateTime(2026, 1, 1, 10, 0, 2);

    final CaptureQualityGateResult result = service.evaluateQuality(
      SpeakCaptureMetrics(
        rawAudioLevels: const <double>[0.03, 0.04, 0.99, 1.0, 0.02, 0.03],
        speechLevels: const <double>[0.99, 1.0],
        startedAt: start,
        endedAt: end,
        firstSpeechAt: start.add(const Duration(milliseconds: 500)),
        pauseDurationsMs: const <int>[220, 500],
        transcript: 'hola',
      ),
    );

    expect(result.flags, contains('speech_low_volume'));
    expect(result.flags, contains('speech_clipping_detected'));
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

    expect(result.status, 'quality_failed');
    expect(result.flags, contains('speech_empty'));
    expect(result.flags, contains('speech_too_short'));
  });
}
