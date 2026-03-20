import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../domain/entities/speech_assessment.dart';
import '../../domain/repositories/speech_test_repository.dart';
import '../datasources/speech_recognition_data_source.dart';

class SpeechTestRepositoryImpl implements SpeechTestRepository {
  const SpeechTestRepositoryImpl(this.dataSource);

  final SpeechRecognitionDataSource dataSource;

  @override
  Future<AppResult<SpeechAssessment>> runSpeechAssessment({required String expectedPhrase}) async {
    final SpeechRecognitionSample sample = await dataSource.captureSpeech();
    if (sample.transcript.trim().isEmpty) {
      return const Failure<SpeechAssessment>(
        AppError(message: 'No speech captured', code: 'speech_empty'),
      );
    }

    final List<String> expectedWords = expectedPhrase.toLowerCase().replaceAll('.', '').split(' ');
    final List<String> actualWords = sample.transcript.toLowerCase().replaceAll('.', '').split(' ');
    final int totalExpected = expectedWords.length;
    final int matches = expectedWords.where(actualWords.contains).length;
    final double errorRate = totalExpected == 0 ? 1 : 1 - (matches / totalExpected);
    final double wpm = actualWords.length / (sample.durationSeconds / 60);
    final double score = (100 - (errorRate * 60) - (sample.pauseCount * 8) - (wpm < 80 ? 15 : 0))
        .clamp(0, 100)
        .toDouble();

    return Success<SpeechAssessment>(
      SpeechAssessment(
        wordsPerMinute: wpm,
        pauseCount: sample.pauseCount,
        errorRate: errorRate,
        score: score,
        transcript: sample.transcript,
      ),
    );
  }
}
