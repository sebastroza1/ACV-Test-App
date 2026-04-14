import '../../../../core/errors/app_result.dart';
import '../entities/speak_attempt.dart';
import '../entities/speak_prompt.dart';

abstract class SpeechTestRepository {
  Future<AppResult<SpeakAttempt>> captureAttempt({
    required SpeakPrompt prompt,
    required bool wasRetried,
    required String localeCode,
  });
}
