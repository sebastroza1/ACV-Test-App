import 'package:acv_test_app/core/utils/app_config.dart';
import 'package:acv_test_app/features/arm_test/domain/entities/arm_assessment.dart';
import 'package:acv_test_app/features/face_test/domain/entities/face_assessment.dart';
import 'package:acv_test_app/features/result_test/domain/entities/fast_test_input.dart';
import 'package:acv_test_app/features/result_test/domain/services/score_engine.dart';
import 'package:acv_test_app/features/speech_test/domain/entities/speech_assessment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ScoreEngine engine = ScoreEngine(
    ScoreConfig(
      speechWeight: 0.5,
      faceWeight: 0.3,
      armWeight: 0.2,
      mediumThreshold: 40,
      highThreshold: 70,
    ),
  );

  test('does not calculate a normal FAST result with inconclusive Speech', () {
    const FastTestInput input = FastTestInput(
      speech: SpeechAssessment(
        wordsPerMinute: 0,
        pauseCount: 0,
        errorRate: 1,
        score: 0,
        transcript: '',
        qualityFlags: <String>['speech_empty'],
      ),
      face: FaceAssessment(
        predictedLabel: 'normal',
        confidence: 1,
        score: 0,
        controlledFailure: false,
      ),
      arm: ArmAssessment(
        symmetry: 1,
        startDelayMs: 0,
        stability: 1,
        score: 0,
      ),
    );

    expect(() => engine.calculate(input), throwsStateError);
  });
}
