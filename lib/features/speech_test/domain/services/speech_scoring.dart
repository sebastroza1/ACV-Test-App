import 'dart:developer' as developer;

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

    final Set<String> qualityFlagSet = scopedAttempts.expand((SpeakAttempt e) => e.qualityFlags).toSet();
    if (scopedAttempts.isEmpty ||
        (scopedEvaluations.isNotEmpty && scopedEvaluations.every((SpeakEvaluation e) => !e.hasResponse))) {
      qualityFlagSet.add('speech_empty');
    }
    final List<String> qualityFlags = qualityFlagSet.toList()..sort();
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

    final double robustSpeechRateWpm = _median(scopedAttempts.map((SpeakAttempt e) => e.speechRateWpm));
    final double robustPauseRatio = _trimmedMean(scopedAttempts.map((SpeakAttempt e) => e.pauseRatio), trimRatio: 0.2);
    final double robustMeanPauseMs = _trimmedMean(scopedAttempts.map((SpeakAttempt e) => e.meanPauseMs), trimRatio: 0.2);
    final int robustOnsetLatencyMs = _medianInt(scopedAttempts.map((SpeakAttempt e) => e.onsetLatencyMs));

    final int adjustedOnsetLatencyMs = (robustOnsetLatencyMs - 1500).clamp(0, 10000).toInt();
    final double speechRateScore = _speechRateScore(robustSpeechRateWpm);
    final double pauseScore = _pauseScore(robustPauseRatio, robustMeanPauseMs);
    final double latencyScore = _latencyScore(adjustedOnsetLatencyMs);
    final double meanPauseScore = (1 - (robustMeanPauseMs / 2200)).clamp(0, 1).toDouble();
    final double rawFluencyScore =
        ((speechRateScore * 0.3) + (pauseScore * 0.4) + (latencyScore * 0.2) + (meanPauseScore * 0.1)).clamp(0, 1).toDouble();
    final bool severeFluencyCase = _isSevereFluency(
      pauseRatio: robustPauseRatio,
      meanPauseMs: robustMeanPauseMs,
      adjustedOnsetLatencyMs: adjustedOnsetLatencyMs,
      speechRateWpm: robustSpeechRateWpm,
      qualityFlags: qualityFlags,
    );
    final double fluencyScore = severeFluencyCase ? rawFluencyScore : rawFluencyScore.clamp(0.5, 1).toDouble();
    final double fluencyPenaltyApplied = (1 - fluencyScore).clamp(0, 1).toDouble();

    final double energyScore = (rmsEnergy / 0.35).clamp(0, 1).toDouble();
    final double stabilityScore = (1 - silenceRatio).clamp(0, 1).toDouble();
    final double speechQuality = ((energyScore * 0.5) + (stabilityScore * 0.3) + (confidence.clamp(0, 1) * 0.2)).clamp(0, 1).toDouble();

    // Speech score is a quality/performance score: higher means better speech.
    // FAST visual risk must invert this value at the recording boundary.
    final double finalScore = (100 * ((0.4 * phraseScore) + (0.2 * personalScore) + (0.4 * fluencyScore))).clamp(0, 100).toDouble();

    _logFluencyDebug(
      rawSpeechRateWpm: speechRateWpm,
      rawPauseCount: pauseCount,
      rawMeanPauseMs: meanPauseMs,
      rawSilenceRatio: silenceRatio,
      adjustedFluencyScore: fluencyScore,
      fluencyPenaltyApplied: fluencyPenaltyApplied,
    );

    final List<String> enrichedFlags = <String>{
      ...speechFlags,
      if (fluencyScore <= 0.79) 'fluency_observation',
      if (fluencyScore < 0.5) 'fluency_alert',
      if (maxPauseMs > 1000) 'long_pause_detected',
      if (onsetLatencyMs >= 2000 && onsetLatencyMs <= 5000) 'delayed_response_moderate',
      if (onsetLatencyMs > 5000) 'delayed_response_high',
      if (wordsAccuracy >= 0.5 && wordsAccuracy < 0.8) 'words_accuracy_observation',
      if (wordsAccuracy < 0.5) 'words_accuracy_alert',
      if (editSimilarity >= 0.75 && editSimilarity < 0.9) 'similarity_observation',
      if (editSimilarity < 0.75) 'similarity_alert',
      if (scopedAttempts.any((SpeakAttempt e) => e.speechDurationMs < 800)) 'low_speech',
      if (silenceRatio > 0.6) 'high_silence',
      if (speechRateWpm < 60) 'slow_speech',
      if (rmsEnergy < 0.08) 'low_energy',
      if (speechRateWpm > 240) 'fast_speech',
    }.toList()
      ..sort();

    final SpeakFinalBand finalBand = _bandWithClinicalGuard(
      score: finalScore,
      phraseScore: phraseScore,
      personalScore: personalScore,
      fluencyScore: fluencyScore,
      qualityStatus: _qualityStatus(qualityFlags),
      flags: enrichedFlags,
    );
    final String summaryKey = _summary(finalBand, qualityFlags);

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
      finalBand: finalBand,
      finalScore: finalScore,
      summaryKey: summaryKey,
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
    if (onsetLatencyMs <= 2500) return 1;
    if (onsetLatencyMs >= 9000) return 0;
    return (1 - ((onsetLatencyMs - 2500) / 6500)).clamp(0, 1).toDouble();
  }

  SpeakQualityStatus _qualityStatus(List<String> flags) {
    if (flags.isEmpty) return SpeakQualityStatus.ok;
    if (flags.contains('speech_empty') ||
        flags.contains('speech_too_short') ||
        flags.contains('speech_too_noisy') ||
        flags.contains('speech_low_volume') ||
        flags.contains('speech_clipping_detected')) {
      return SpeakQualityStatus.failed;
    }
    return SpeakQualityStatus.unknown;
  }

  SpeakFinalBand _band(double score) {
    if (score >= 75) return SpeakFinalBand.low;
    if (score >= 50) return SpeakFinalBand.mild;
    if (score >= 25) return SpeakFinalBand.moderate;
    return SpeakFinalBand.marked;
  }

  SpeakFinalBand _bandWithClinicalGuard({
    required double score,
    required double phraseScore,
    required double personalScore,
    required double fluencyScore,
    required SpeakQualityStatus qualityStatus,
    required List<String> flags,
  }) {
    if (qualityStatus == SpeakQualityStatus.failed) return SpeakFinalBand.low;
    if (flags.any((String flag) => flag.endsWith('_alert')) || score < 50) return SpeakFinalBand.marked;
    if (flags.any((String flag) => flag.endsWith('_observation')) || fluencyScore <= 0.79 || score < 80) return SpeakFinalBand.mild;
    final SpeakFinalBand baseBand = _band(score);
    if (phraseScore >= 0.9 && personalScore >= 0.9 && baseBand == SpeakFinalBand.marked) {
      return SpeakFinalBand.moderate;
    }
    return baseBand;
  }

  String _summary(SpeakFinalBand band, List<String> qualityFlags) {
    if (_qualityStatus(qualityFlags) == SpeakQualityStatus.failed) return 'speak_summary_quality_retry';
    return switch (band) {
      SpeakFinalBand.low => 'speak_summary_low',
      SpeakFinalBand.mild => 'speak_summary_mild',
      SpeakFinalBand.moderate => 'speak_summary_moderate',
      SpeakFinalBand.marked => 'speak_summary_marked',
    };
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

  double _median(Iterable<double> values) {
    final List<double> sorted = values.toList()..sort();
    if (sorted.isEmpty) return 0;
    final int mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) / 2;
  }

  int _medianInt(Iterable<int> values) {
    final List<int> sorted = values.toList()..sort();
    if (sorted.isEmpty) return 0;
    final int mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return ((sorted[mid - 1] + sorted[mid]) / 2).round();
  }

  double _trimmedMean(Iterable<double> values, {double trimRatio = 0.1}) {
    final List<double> sorted = values.toList()..sort();
    if (sorted.isEmpty) return 0;
    if (sorted.length < 3) return _avgOrZero(sorted);
    final int trimCount = (sorted.length * trimRatio).floor();
    final int start = trimCount.clamp(0, sorted.length - 1).toInt();
    final int end = (sorted.length - trimCount).clamp(start + 1, sorted.length).toInt();
    return _avgOrZero(sorted.sublist(start, end));
  }

  double _pauseScore(double pauseRatio, double meanPauseMs) {
    if (pauseRatio <= 0.18 && meanPauseMs <= 350) {
      return 1;
    }
    final double ratioPenalty = ((pauseRatio - 0.18) / 0.52).clamp(0, 1).toDouble();
    final double pausePenalty = ((meanPauseMs - 350) / 1850).clamp(0, 1).toDouble();
    return (1 - ((ratioPenalty * 0.6) + (pausePenalty * 0.4))).clamp(0, 1).toDouble();
  }

  bool _isSevereFluency({
    required double pauseRatio,
    required double meanPauseMs,
    required int adjustedOnsetLatencyMs,
    required double speechRateWpm,
    required List<String> qualityFlags,
  }) {
    if (qualityFlags.contains('speech_empty') || qualityFlags.contains('speech_too_short')) {
      return true;
    }
    return pauseRatio > 0.7 || meanPauseMs > 2200 || adjustedOnsetLatencyMs > 9000 || speechRateWpm < 35;
  }

  void _logFluencyDebug({
    required double rawSpeechRateWpm,
    required int rawPauseCount,
    required double rawMeanPauseMs,
    required double rawSilenceRatio,
    required double adjustedFluencyScore,
    required double fluencyPenaltyApplied,
  }) {
    developer.log(
      'fluency_raw_metrics speech_rate=$rawSpeechRateWpm pause_count=$rawPauseCount avg_pause_duration=$rawMeanPauseMs total_silence_ratio=$rawSilenceRatio',
      name: 'SpeechScoring',
    );
    developer.log('fluency_adjusted_score=$adjustedFluencyScore', name: 'SpeechScoring');
    developer.log('fluency_penalty_applied=$fluencyPenaltyApplied', name: 'SpeechScoring');
  }
}
