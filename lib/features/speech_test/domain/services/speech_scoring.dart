import '../entities/speak_attempt.dart';
import '../entities/speak_evaluation.dart';
import '../entities/speak_prompt.dart';
import '../entities/speak_result_model.dart';

class SpeechScoring {
  const SpeechScoring();

  SpeakResultModel build({
    required List<SpeakEvaluation> evaluations,
    required List<SpeakAttempt> attempts,
    required List<SpeakPrompt> prompts,
    required String localeTag,
  }) {
    final Set<String> validPromptIds = prompts.map((SpeakPrompt p) => p.id).toSet();
    final List<SpeakEvaluation> scopedEvaluations = evaluations.where((SpeakEvaluation e) => validPromptIds.contains(e.promptId)).toList();
    final List<SpeakAttempt> scopedAttempts = attempts.where((SpeakAttempt e) => validPromptIds.contains(e.promptId)).toList();

    final List<String> qualityFlags = scopedAttempts.expand((SpeakAttempt e) => e.qualityFlags).toSet().toList()..sort();
    final List<String> speechFlags = scopedEvaluations.expand((SpeakEvaluation e) => e.flags).toSet().toList()..sort();

    final double wordsAccuracy = _avg(scopedEvaluations.map((SpeakEvaluation e) => e.wordsAccuracy));
    final double editSimilarity = _avg(scopedEvaluations.map((SpeakEvaluation e) => e.transcriptSimilarity));
    final double confidence = _avg(scopedAttempts.map((SpeakAttempt a) => a.recognitionConfidence ?? 0));

    final int onsetLatencyMs = scopedAttempts.isEmpty ? 0 : (scopedAttempts.map((SpeakAttempt e) => e.onsetLatencyMs).reduce((int a, int b) => a + b) ~/ scopedAttempts.length);
    final int pauseCount = scopedAttempts.fold<int>(0, (int p, SpeakAttempt e) => p + e.pauseCount);
    final double meanPauseMs = scopedAttempts.isEmpty ? 0 : _avg(scopedAttempts.map((SpeakAttempt e) => e.meanPauseMs));
    final int maxPauseMs = scopedAttempts.isEmpty ? 0 : scopedAttempts.map((SpeakAttempt e) => e.maxPauseMs).reduce((int a, int b) => a > b ? a : b);
    final double pauseRatio = _avg(scopedAttempts.map((SpeakAttempt e) => e.pauseRatio));
    final double speechRate = _avg(scopedAttempts.map((SpeakAttempt e) => e.speechRateWpm));
    final double? articulationRate = _avgNullable(scopedAttempts.map((SpeakAttempt e) => e.articulationRateWpm));

    final double latencyPenalty = onsetLatencyMs > 5000 ? 1 : (onsetLatencyMs >= 2000 ? 0.5 : 0.1);
    final double pausePenalty = (pauseRatio * 0.6) + ((maxPauseMs >= 1000 ? 0.25 : 0.05));
    final double confidencePenalty = confidence < 0.4 ? 0.2 : 0.05;
    final double qualityPenalty = qualityFlags.contains('speech_empty') || qualityFlags.contains('speech_too_short') ? 0.35 : (qualityFlags.isNotEmpty ? 0.15 : 0);

    final double qualityScore = (1 - qualityPenalty).clamp(0, 1).toDouble();
    final double finalScore = (100 * (
      (wordsAccuracy * 0.28) +
      (editSimilarity * 0.26) +
      ((1 - latencyPenalty).clamp(0, 1) * 0.16) +
      ((1 - pausePenalty).clamp(0, 1) * 0.15) +
      (qualityScore * 0.1) +
      ((1 - confidencePenalty).clamp(0, 1) * 0.05)
    )).clamp(0, 100).toDouble();

    return SpeakResultModel(
      qualityStatus: _qualityStatus(qualityFlags),
      qualityFlags: qualityFlags,
      speechFlags: speechFlags,
      onsetLatencyMs: onsetLatencyMs,
      pauseCount: pauseCount,
      meanPauseMs: meanPauseMs,
      maxPauseMs: maxPauseMs,
      pauseRatio: pauseRatio,
      wordsAccuracy: wordsAccuracy,
      normalizedEditSimilarity: editSimilarity,
      recognitionConfidence: scopedAttempts.isEmpty ? null : confidence,
      finalBand: _band(finalScore),
      finalScore: finalScore,
      summaryKey: _summary(finalScore, qualityFlags),
      localeTag: localeTag,
      speechRate: speechRate,
      articulationRate: articulationRate,
    );
  }

  SpeakQualityStatus _qualityStatus(List<String> flags) {
    if (flags.isEmpty) return SpeakQualityStatus.ok;
    if (flags.contains('speech_empty') || flags.contains('speech_too_short')) {
      return SpeakQualityStatus.failed;
    }
    if (flags.contains('speech_too_noisy') || flags.contains('speech_low_volume') || flags.contains('speech_clipping_detected')) {
      return SpeakQualityStatus.degraded;
    }
    return SpeakQualityStatus.unknown;
  }

  SpeakFinalBand _band(double score) {
    if (score >= 75) return SpeakFinalBand.marked;
    if (score >= 50) return SpeakFinalBand.moderate;
    if (score >= 25) return SpeakFinalBand.mild;
    return SpeakFinalBand.low;
  }

  String _summary(double score, List<String> qualityFlags) {
    if (qualityFlags.contains('speech_empty')) return 'speak_summary_quality_retry';
    if (score >= 75) return 'speak_summary_marked';
    if (score >= 50) return 'speak_summary_moderate';
    if (score >= 25) return 'speak_summary_mild';
    return 'speak_summary_low';
  }

  double _avg(Iterable<double> values) {
    final List<double> list = values.toList();
    if (list.isEmpty) return 0;
    return list.reduce((double a, double b) => a + b) / list.length;
  }

  double? _avgNullable(Iterable<double?> values) {
    final List<double> list = values.whereType<double>().toList();
    if (list.isEmpty) return null;
    return list.reduce((double a, double b) => a + b) / list.length;
  }
}
