import '../entities/speak_attempt.dart';
import '../entities/speak_evaluation.dart';
import '../entities/speak_prompt.dart';
import '../entities/speak_result.dart';
import '../entities/speak_result_model.dart';
import '../entities/speak_score.dart';
import 'speech_scoring.dart';

class SpeakScoringService {
  const SpeakScoringService({SpeechScoring? speechScoring}) : _speechScoring = speechScoring ?? const SpeechScoring();

  final SpeechScoring _speechScoring;

  SpeakResult buildResult({
    required List<SpeakEvaluation> evaluations,
    required List<SpeakPrompt> prompts,
    required List<SpeakAttempt> attempts,
    required String localeTag,
  }) {
    final SpeakResultModel model = _speechScoring.build(
      evaluations: evaluations,
      attempts: attempts,
      prompts: prompts,
      localeTag: localeTag,
    );

    final double phraseScore = (1 - _avg(evaluations.map((SpeakEvaluation e) => e.wordsAccuracy))).clamp(0, 1).toDouble() * 100;
    final double personalScore = _avg(evaluations.map((SpeakEvaluation e) => e.responseMatched ? 0 : 1)) * 100;
    final double fluencyScore = (model.pauseRatio * 100).clamp(0, 100).toDouble();
    final double intelligibilityScore = (1 - (model.recognitionConfidence ?? 0.6)).clamp(0, 1).toDouble() * 100;

    final String riskLabel = switch (model.finalBand) {
      SpeakFinalBand.marked => 'speak_risk_marked',
      SpeakFinalBand.moderate => 'speak_risk_moderate',
      SpeakFinalBand.mild => 'speak_risk_mild',
      SpeakFinalBand.low => 'speak_risk_low',
    };

    final List<String> flags = <String>{...model.qualityFlags, ...model.speechFlags}.toList()..sort();

    return SpeakResult(
      score: SpeakScore(
        phraseRepetitionScore: phraseScore,
        personalResponseScore: personalScore,
        fluencyScore: fluencyScore,
        intelligibilityScore: intelligibilityScore,
        finalScore: model.finalScore,
      ),
      riskLabel: riskLabel,
      summary: model.summaryKey,
      evaluations: evaluations,
      flags: flags,
      model: model,
    );
  }

  double _avg(Iterable<double> values) {
    final List<double> list = values.toList();
    if (list.isEmpty) return 0;
    return list.reduce((double a, double b) => a + b) / list.length;
  }
}
