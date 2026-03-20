import '../../../../core/errors/app_result.dart';
import '../entities/speech_assessment.dart';

abstract class SpeechTestRepository {
  Future<AppResult<SpeechAssessment>> runSpeechAssessment({required String expectedPhrase});
}
