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

    final List<SpeakEvaluation> phraseEvaluations = scopedEvaluations
        .where((SpeakEvaluation e) => promptTypeById[e.promptId] == SpeakPromptType.phrase)
        .toList();
    final List<SpeakEvaluation> personalEvaluations = scopedEvaluations
        .where((SpeakEvaluation e) => promptTypeById[e.promptId] == SpeakPromptType.personalQuestion)
        .toList();

    final double phraseWordsAccuracy = _avgOrZero(phraseEvaluations.map((SpeakEvaluation e) => e.wordsAccuracy));
    final double phraseSimilarity = _avgOrZero(phraseEvaluations.map((SpeakEvaluation e) => e.transcriptSimilarity));
    final double wordsAccuracy = phraseEvaluations.isEmpty ? _avgOrZero(scopedEvaluations.map((SpeakEvaluation e) => e.wordsAccuracy)) : phraseWordsAccuracy;
    final double editSimilarity = phraseEvaluations.isEmpty ? _avgOrZero(scopedEvaluations.map((SpeakEvaluation e) => e.transcriptSimilarity)) : phraseSimilarity;

    final double confidence = _avgOrZero(scopedAttempts.map((SpeakAttempt a) => a.recognitionConfidence ?? 0));
    final int onsetLatencyMs = scopedAttempts.isEmpty
        ? 0
        : (scopedAttempts.map((SpeakAttempt e) => e.onsetLatencyMs).reduce((int a, int b) => a + b) ~/ scopedAttempts.length);
    final int pauseCount = scopedAttempts.fold<int>(0, (int p, SpeakAttempt e) => p + e.pauseCount);
    final double meanPauseMs = _avgOrZero(scopedAttempts.map((SpeakAttempt e) => e.meanPauseMs));
    final int maxPauseMs = scopedAttempts.isEmpty ? 0 : scopedAttempts.map((SpeakAttempt e) => e.maxPauseMs).reduce((int a, int b) => a > b ? a : b);
    final double pauseRatio = _avgOrZero(scopedAttempts.map((SpeakAttempt e) => e.pauseRatio));
    final double speechRateWpm = _avgOrZero(scopedAttempts.map((SpeakAttempt e) => e.speechRateWpm));
    final double? articulationRate = _avgNullable(scopedAttempts.map((SpeakAttempt e) => e.articulationRateWpm));
    final double rmsEnergy = _avgOrZero(scopedAttempts.map((SpeakAttempt e) => e.rmsEnergy));
    final double silenceRatio = _avgOrZero(scopedAttempts.map((SpeakAttempt e) => e.silenceRatio));

    final double phraseScore = phraseEvaluations.isEmpty
        ? 1
        : ((phraseSimilarity * 0.6) + (phraseWordsAccuracy * 0.4)).clamp(0, 1).toDouble();

    final double personalScore = personalEvaluations.isEmpty
        ? 1
        : _avgOrZero(personalEvaluations.map((SpeakEvaluation e) => e.responseMatched ? 1.0 : 0.0)).clamp(0, 1).toDouble();

    final double speechRateScore = _speechRateScore(speechRateWpm);
    final double pauseScore = (1 - pauseRatio).clamp(0, 1).toDouble();
    final double latencyScore = _latencyScore(onsetLatencyMs);
    final double meanPauseScore = (1 - (meanPauseMs / 1200)).clamp(0, 1).toDouble();
    final double fluencyScore = ((speechRateScore * 0.35) + (pauseScore * 0.35) + (latencyScore * 0.2) + (meanPauseScore * 0.1)).clamp(0, 1).toDouble();

    final double energyScore = (rmsEnergy / 0.35).clamp(0, 1).toDouble();
    final double stabilityScore = (1 - silenceRatio).clamp(0, 1).toDouble();
    final double speechQuality = ((energyScore * 0.5) + (stabilityScore * 0.3) + (confidence.clamp(0, 1) * 0.2)).clamp(0, 1).toDouble();

    final double finalScore = (100 * ((0.45 * phraseScore) + (0.35 * personalScore) + (0.20 * fluencyScore))).clamp(0, 100).toDouble();

    final List<String> enrichedFlags = <String>{
      ...speechFlags,
      if (scopedAttempts.any((SpeakAttempt e) => e.speechDurationMs < 800)) 'low_speech',
      if (silenceRatio > 0.6) 'high_silence',
      if (speechRateWpm < 60) 'slow_speech',
      if (rmsEnergy < 0.08) 'low_energy',
      if (speechRateWpm > 240) 'fast_speech',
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
      speechRate: speechRateWpm,
      articulationRate: articulationRate,
      phraseScore: phraseScore,
      personalScore: personalScore,
      fluencyScore: fluencyScore,
      qualityScore: speechQuality,
    );
  }

  double _speechRateScore(double speechRateWpm) {
    if (speechRateWpm >= 60 && speechRateWpm <= 240) {
      return 1;
    }
    if (speechRateWpm < 60) {
      return (speechRateWpm / 60).clamp(0, 1).toDouble();
    }
    final double overflow = speechRateWpm - 240;
    return (1 - (overflow / 120)).clamp(0, 1).toDouble();
  }

  double _latencyScore(int onsetLatencyMs) {
    if (onsetLatencyMs <= 2000) return 1;
    if (onsetLatencyMs >= 7000) return 0;
    return (1 - ((onsetLatencyMs - 2000) / 5000)).clamp(0, 1).toDouble();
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
    if (score >= 75) return SpeakFinalBand.low;
    if (score >= 50) return SpeakFinalBand.mild;
    if (score >= 25) return SpeakFinalBand.moderate;
    return SpeakFinalBand.marked;
  }

  String _summary(double score, List<String> qualityFlags) {
    if (qualityFlags.contains('speech_empty')) return 'speak_summary_quality_retry';
    if (score >= 75) return 'speak_summary_low';
    if (score >= 50) return 'speak_summary_mild';
    if (score >= 25) return 'speak_summary_moderate';
    return 'speak_summary_marked';
  }

  double _avgOrZero(Iterable<double> values) {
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
