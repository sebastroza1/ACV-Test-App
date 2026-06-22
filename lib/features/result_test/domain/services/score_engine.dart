import '../../../../core/utils/app_config.dart';
import '../entities/final_assessment.dart';
import '../entities/fast_test_input.dart';

class ScoreEngine {
  const ScoreEngine(this._config);

  final ScoreConfig _config;

  FinalAssessment calculate(FastTestInput input) {
    if (!input.speech.hasValidClinicalSpeechResult) {
      final double scoreWithoutSpeech = ((input.face.score * _config.faceWeight) +
              (input.arm.score * _config.armWeight))
          .clamp(0, 100)
          .toDouble();
      return FinalAssessment(
        finalScore: scoreWithoutSpeech,
        category: 'result_speech_invalid',
        recommendationKey: 'recommendation_speech_invalid',
      );
    }

    final double score = ((input.speech.score * _config.speechWeight) +
            (input.face.score * _config.faceWeight) +
            (input.arm.score * _config.armWeight))
        .clamp(0, 100)
        .toDouble();

    if (score >= _config.highThreshold) {
      return FinalAssessment(
        finalScore: score,
        category: 'result_high',
        recommendationKey: 'recommendation_high',
      );
    }
    if (score >= _config.mediumThreshold) {
      return FinalAssessment(
        finalScore: score,
        category: 'result_medium',
        recommendationKey: 'recommendation_medium',
      );
    }
    return FinalAssessment(
      finalScore: score,
      category: 'result_low',
      recommendationKey: 'recommendation_low',
    );
  }
}
