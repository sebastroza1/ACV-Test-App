import '../../../../core/utils/result.dart';
import '../entities/speech_test_result.dart';
import '../repositories/speech_repository.dart';

class RunSpeechTestUseCase {
  final SpeechRepository repository;
  RunSpeechTestUseCase(this.repository);

  Future<Result<SpeechTestResult>> call() => repository.runTest();
}
