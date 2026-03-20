import '../../../../core/errors/app_result.dart';
import '../entities/speech_assessment.dart';
import '../repositories/speech_test_repository.dart';

class RunSpeechTestUseCase {
  const RunSpeechTestUseCase(this.repository);

  final SpeechTestRepository repository;

  Future<AppResult<SpeechAssessment>> call({required String expectedPhrase}) {
    return repository.runSpeechAssessment(expectedPhrase: expectedPhrase);
  }
}
