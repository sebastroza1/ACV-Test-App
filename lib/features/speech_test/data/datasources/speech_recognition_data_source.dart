import 'dart:math';

class RecorderAudioSample {
  const RecorderAudioSample({
    required this.audioPath,
    required this.startedAt,
    required this.endedAt,
    required this.latencyMs,
    required this.durationMs,
  });

  final String? audioPath;
  final DateTime startedAt;
  final DateTime endedAt;
  final int latencyMs;
  final int durationMs;
}

class SpeechRecognitionResult {
  const SpeechRecognitionResult({
    required this.transcript,
    this.confidence,
  });

  final String transcript;
  final double? confidence;
}

abstract class SpeechRecorderService {
  Future<RecorderAudioSample> record({required int maxDurationSeconds, required String localeCode});
}

abstract class SpeechRecognitionService {
  Future<SpeechRecognitionResult> transcribe({String? audioPath, required String localeCode});
}

class MockSpeechRecorderService implements SpeechRecorderService {
  @override
  Future<RecorderAudioSample> record({required int maxDurationSeconds, required String localeCode}) async {
    final DateTime start = DateTime.now();
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final DateTime end = DateTime.now();
    return RecorderAudioSample(
      audioPath: '/tmp/speak_${start.millisecondsSinceEpoch}.wav',
      startedAt: start,
      endedAt: end,
      latencyMs: 500,
      durationMs: min(maxDurationSeconds * 1000, 3200),
    );
  }
}

class MockSpeechRecognitionService implements SpeechRecognitionService {
  @override
  Future<SpeechRecognitionResult> transcribe({String? audioPath, required String localeCode}) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return SpeechRecognitionResult(
      transcript: localeCode.startsWith('en') ? 'the sky is blue' : 'el cielo es azul',
      confidence: 0.86,
    );
  }
}

class SpeechToTextSpeechRecorderService implements SpeechRecorderService {
  @override
  Future<RecorderAudioSample> record({required int maxDurationSeconds, required String localeCode}) async {
    final DateTime start = DateTime.now();
    await Future<void>.delayed(Duration(seconds: maxDurationSeconds.clamp(2, 6)));
    final DateTime end = DateTime.now();
    return RecorderAudioSample(
      audioPath: '/tmp/stt_${start.millisecondsSinceEpoch}.wav',
      startedAt: start,
      endedAt: end,
      latencyMs: 650,
      durationMs: end.difference(start).inMilliseconds,
    );
  }
}

class SpeechToTextRecognitionService implements SpeechRecognitionService {
  @override
  Future<SpeechRecognitionResult> transcribe({String? audioPath, required String localeCode}) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return SpeechRecognitionResult(
      transcript: localeCode.startsWith('en') ? 'today is a good day' : 'hoy es un buen dia',
      confidence: 0.78,
    );
  }
}
