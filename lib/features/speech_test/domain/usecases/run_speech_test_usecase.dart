import '../../../../core/errors/app_result.dart';
import '../entities/speak_attempt.dart';
import '../entities/speak_prompt.dart';
import '../repositories/speech_test_repository.dart';

class RunSpeechTestUseCase {
  const RunSpeechTestUseCase(this.repository);

  final SpeechTestRepository repository;

  Future<AppResult<SpeakAttempt>> call({
    required SpeakPrompt prompt,
    required bool wasRetried,
    required String localeCode,
  }) {
    return repository.captureAttempt(prompt: prompt, wasRetried: wasRetried, localeCode: localeCode);
  }
}
