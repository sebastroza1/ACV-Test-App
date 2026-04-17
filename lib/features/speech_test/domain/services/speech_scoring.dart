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

    final Map<String, SpeakPromptType> promptTypeById = <String, SpeakPromptType>{
      for (final SpeakPrompt prompt in prompts) prompt.id: prompt.type,
    };
    final List<SpeakEvaluation> personalEvaluations = scopedEvaluations
        .where((SpeakEvaluation e) => promptTypeById[e.promptId] == SpeakPromptType.personalQuestion)
        .toList();

    final double wordsAccuracy = _avg(scopedEvaluations.map((SpeakEvaluation e) => e.wordsAccuracy));
    final double editSimilarity = _avg(scopedEvaluations.map((SpeakEvaluation e) => e.transcriptSimilarity));
    final double confidence = _avg(scopedAttempts.map((SpeakAttempt a) => a.recognitionConfidence ?? 0));
    final int onsetLatencyMs = scopedAttempts.isEmpty ? 0 : (scopedAttempts.map((SpeakAttempt e) => e.onsetLatencyMs).reduce((int a, int b) => a + b) ~/ scopedAttempts.length);
    final int pauseCount = scopedAttempts.fold<int>(0, (int p, SpeakAttempt e) => p + e.pauseCount);
    final double meanPauseMs = scopedAttempts.isEmpty ? 0 : _avg(scopedAttempts.map((SpeakAttempt e) => e.meanPauseMs));
    final int maxPauseMs = scopedAttempts.isEmpty ? 0 : scopedAttempts.map((SpeakAttempt e) => e.maxPauseMs).reduce((int a, int b) => a > b ? a : b);
    final double pauseRatio = _avg(scopedAttempts.map((SpeakAttempt e) => e.pauseRatio));
    final double speechRate = _avg(scopedAttempts.map((SpeakAttempt e) => e.speechRate));
    final double? articulationRate = _avgNullable(scopedAttempts.map((SpeakAttempt e) => e.articulationRateWpm));
    final double rmsEnergy = _avg(scopedAttempts.map((SpeakAttempt e) => e.rmsEnergy));
    final double silenceRatio = _avg(scopedAttempts.map((SpeakAttempt e) => e.silenceRatio));

    final double phraseScore = editSimilarity.clamp(0, 1).toDouble();
    final double personalScore = personalEvaluations.isEmpty
        ? 1
        : 1 - _avg(personalEvaluations.map((SpeakEvaluation e) => e.responseMatched ? 0 : 1));

    final double speechRateScore = _speechRateScore(speechRate);
    final double pauseScore = (1 - pauseRatio).clamp(0, 1).toDouble();
    final double speechFluency = ((speechRateScore * 0.7) + (pauseScore * 0.3)).clamp(0, 1).toDouble();

    final double energyScore = (rmsEnergy / 0.35).clamp(0, 1).toDouble();
    final double stabilityScore = (1 - silenceRatio).clamp(0, 1).toDouble();
    final double speechQuality = ((energyScore * 0.6) + (stabilityScore * 0.4)).clamp(0, 1).toDouble();

    final double finalScore = (100 * ((0.4 * phraseScore) + (0.3 * speechFluency) + (0.3 * speechQuality))).clamp(0, 100).toDouble();

    final List<String> enrichedFlags = <String>{
      ...speechFlags,
      if (scopedAttempts.any((SpeakAttempt e) => e.speechDurationMs < 800)) 'low_speech',
      if (silenceRatio > 0.6) 'high_silence',
      if (speechRate < 1.0) 'slow_speech',
      if (rmsEnergy < 0.08) 'low_energy',
      if (speechRate > 4.0) 'fast_speech',
    }.toList()
      ..sort();

    return SpeakResultModel(
      qualityStatus: _qualityStatus(qualityFlags),
      qualityFlags: qualityFlags,
      speechFlags: enrichedFlags,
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
      phraseScore: phraseScore,
      personalScore: personalScore.clamp(0, 1).toDouble(),
      fluencyScore: speechFluency,
      qualityScore: speechQuality,
    );
  }

  double _speechRateScore(double speechRate) {
    if (speechRate >= 1.0 && speechRate <= 4.0) {
      return 1;
    }
    if (speechRate < 1.0) {
      return (speechRate / 1.0).clamp(0, 1).toDouble();
    }
    final double overflow = speechRate - 4.0;
    return (1 - (overflow / 2.0)).clamp(0, 1).toDouble();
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
