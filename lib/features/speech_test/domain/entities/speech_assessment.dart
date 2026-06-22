import 'package:equatable/equatable.dart';

import 'speak_evaluation.dart';

class SpeechAssessment extends Equatable {
  const SpeechAssessment({
    required this.wordsPerMinute,
    required this.pauseCount,
    required this.errorRate,
    required this.score,
    required this.transcript,
    this.speakRiskLabel = 'speak_risk_low',
    this.speakSummaryKey = 'speak_summary_low',
    this.flags = const <String>[],
    this.evaluations = const <SpeakEvaluation>[],
    this.phraseRepetitionScore = 0,
    this.personalResponseScore = 0,
    this.fluencyScore = 0,
    this.intelligibilityScore = 0,
    this.onsetLatencyMs = 0,
    this.meanPauseMs = 0,
    this.maxPauseMs = 0,
    this.pauseRatio = 0,
    this.wordsAccuracy = 0,
    this.normalizedEditSimilarity = 0,
    this.speechRiskPercent = 0,
    this.accuracyPercent = 0,
    this.noiseFloorDbfs = -120,
    this.recognitionConfidence,
    this.qualityStatus = "quality_unknown",
    this.qualityFlags = const <String>[],
    this.localeTag = "es-CL",
  });

  final double wordsPerMinute;
  final int pauseCount;
  final double errorRate;
  final double score;
  final String transcript;
  final String speakRiskLabel;
  final String speakSummaryKey;
  final List<String> flags;
  final List<SpeakEvaluation> evaluations;
  final double phraseRepetitionScore;
  final double personalResponseScore;
  final double fluencyScore;
  final double intelligibilityScore;
  final int onsetLatencyMs;
  final double meanPauseMs;
  final int maxPauseMs;
  final double pauseRatio;
  final double wordsAccuracy;
  final double normalizedEditSimilarity;
  final double speechRiskPercent;
  final double accuracyPercent;
  final double noiseFloorDbfs;
  final double? recognitionConfidence;
  final String qualityStatus;
  final List<String> qualityFlags;
  final String localeTag;

  bool get hasValidClinicalSpeechResult {
    return qualityStatus != 'noisy' &&
        qualityStatus != 'invalid' &&
        !qualityFlags.contains('speech_too_noisy') &&
        !qualityFlags.contains('speech_too_short') &&
        !qualityFlags.contains('speech_clipping_detected');
  }

  @override
  List<Object?> get props => <Object?>[
        wordsPerMinute,
        pauseCount,
        errorRate,
        score,
        transcript,
        speakRiskLabel,
        speakSummaryKey,
        flags,
        evaluations,
        phraseRepetitionScore,
        personalResponseScore,
        fluencyScore,
        intelligibilityScore,
        onsetLatencyMs,
        meanPauseMs,
        maxPauseMs,
        pauseRatio,
        wordsAccuracy,
        normalizedEditSimilarity,
        speechRiskPercent,
        accuracyPercent,
        noiseFloorDbfs,
        recognitionConfidence,
        qualityStatus,
        qualityFlags,
        localeTag,
      ];
}
