import '../../../../core/utils/result.dart';
import '../entities/speech_test_result.dart';

abstract class SpeechRepository {
  Future<Result<SpeechTestResult>> runTest();
}
