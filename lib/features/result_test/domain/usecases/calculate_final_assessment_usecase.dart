import '../entities/final_assessment.dart';
import '../entities/fast_test_input.dart';
import '../services/score_engine.dart';

class CalculateFinalAssessmentUseCase {
  const CalculateFinalAssessmentUseCase(this._scoreEngine);

  final ScoreEngine _scoreEngine;

  FinalAssessment call(FastTestInput input) => _scoreEngine.calculate(input);
}
