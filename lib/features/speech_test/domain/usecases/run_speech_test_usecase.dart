import '../../../../core/errors/app_result.dart';
import '../entities/speak_attempt.dart';
import '../entities/speak_prompt.dart';
import '../repositories/speech_test_repository.dart';

class RunSpeechTestUseCase {
  const RunSpeechTestUseCase(this.repository);

  final SpeechTestRepository repository;

  Stream<double> get audioLevel => repository.audioLevel;
  Stream<String> get liveTranscript => repository.liveTranscript;

  Future<AppResult<SpeakAttempt>> call({
    required SpeakPrompt prompt,
    required bool wasRetried,
    required String localeTag,
  }) {
    return repository.captureAttempt(prompt: prompt, wasRetried: wasRetried, localeTag: localeTag);
  }

  Future<void> cancelActiveCapture() => repository.cancelActiveCapture();
}
