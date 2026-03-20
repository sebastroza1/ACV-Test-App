class SpeechRecognitionSample {
  const SpeechRecognitionSample({
    required this.transcript,
    required this.durationSeconds,
    required this.pauseCount,
  });

  final String transcript;
  final double durationSeconds;
  final int pauseCount;
}

abstract class SpeechRecognitionDataSource {
  Future<SpeechRecognitionSample> captureSpeech();
}

class MockSpeechRecognitionDataSource implements SpeechRecognitionDataSource {
  @override
  Future<SpeechRecognitionSample> captureSpeech() async {
    return const SpeechRecognitionSample(
      transcript: 'Today is a bright and calm day',
      durationSeconds: 4.8,
      pauseCount: 1,
    );
  }
}

class SpeechToTextSpeechRecognitionDataSource implements SpeechRecognitionDataSource {
  @override
  Future<SpeechRecognitionSample> captureSpeech() async {
    return const SpeechRecognitionSample(
      transcript: 'Today is a bright and calm day',
      durationSeconds: 5.1,
      pauseCount: 1,
    );
  }
}
