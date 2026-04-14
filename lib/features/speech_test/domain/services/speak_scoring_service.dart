import '../entities/speak_evaluation.dart';
import '../entities/speak_prompt.dart';
import '../entities/speak_result.dart';
import '../entities/speak_score.dart';

class SpeakScoringService {
  const SpeakScoringService();

  SpeakResult buildResult({
    required List<SpeakEvaluation> evaluations,
    required List<SpeakPrompt> prompts,
  }) {
    final Iterable<SpeakEvaluation> phraseEvaluations = evaluations.where(
      (SpeakEvaluation e) => prompts.firstWhere((SpeakPrompt p) => p.id == e.promptId).type == SpeakPromptType.phrase,
    );
    final Iterable<SpeakEvaluation> personalEvaluations = evaluations.where(
      (SpeakEvaluation e) => prompts.firstWhere((SpeakPrompt p) => p.id == e.promptId).type == SpeakPromptType.personalQuestion,
    );

    final double phraseAccuracy = _avg(phraseEvaluations.map((SpeakEvaluation e) => e.wordsAccuracy));
    final double personalMismatch = _avg(personalEvaluations.map((SpeakEvaluation e) => e.responseMatched ? 0.0 : 1.0));
    final double fluencyPenalty = _avg(evaluations.map((SpeakEvaluation e) => e.fluencyPenalty));
    final double intelligibilityPenalty = _avg(evaluations.map((SpeakEvaluation e) => e.intelligibilityPenalty));

    final double phraseScore = (1 - phraseAccuracy).clamp(0, 1).toDouble() * 100;
    final double personalScore = personalMismatch * 100;
    final double fluencyScore = fluencyPenalty.clamp(0, 1).toDouble() * 100;
    final double intelligibilityScore = intelligibilityPenalty.clamp(0, 1).toDouble() * 100;

    double phraseWeight = phraseEvaluations.isEmpty ? 0 : 0.5;
    double personalWeight = personalEvaluations.isEmpty ? 0 : 0.35;
    double fluencyWeight = 0.15;
    if (phraseWeight + personalWeight == 0) {
      fluencyWeight = 1;
    } else {
      final double total = phraseWeight + personalWeight + fluencyWeight;
      phraseWeight /= total;
      personalWeight /= total;
      fluencyWeight /= total;
    }

    final double finalScore = ((phraseScore * phraseWeight) +
            (personalScore * personalWeight) +
            (fluencyScore * fluencyWeight) +
            (intelligibilityScore * 0.1))
        .clamp(0, 100)
        .toDouble();

    final List<String> flags = evaluations.expand((SpeakEvaluation e) => e.flags).toSet().toList()..sort();

    return SpeakResult(
      score: SpeakScore(
        phraseRepetitionScore: phraseScore,
        personalResponseScore: personalScore,
        fluencyScore: fluencyScore,
        intelligibilityScore: intelligibilityScore,
        finalScore: finalScore,
      ),
      riskLabel: _riskLabel(finalScore),
      summary: _summary(finalScore),
      evaluations: evaluations,
      flags: flags,
    );
  }

  double _avg(Iterable<double> values) {
    if (values.isEmpty) return 0;
    final List<double> list = values.toList();
    return list.reduce((double a, double b) => a + b) / list.length;
  }

  String _riskLabel(double score) {
    if (score >= 75) return 'speak_risk_marked';
    if (score >= 50) return 'speak_risk_moderate';
    if (score >= 25) return 'speak_risk_mild';
    return 'speak_risk_low';
  }

  String _summary(double score) {
    if (score >= 75) return 'speak_summary_marked';
    if (score >= 50) return 'speak_summary_moderate';
    if (score >= 25) return 'speak_summary_mild';
    return 'speak_summary_low';
  }
}
