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
    this.recognitionConfidence,
    this.qualityStatus = "quality_unknown",
    this.qualityFlags = const <String>[],
    this.localeTag = "es-CL",
    this.articulationRateWpm,
    this.firstSpeechFrame = -1,
    this.lastSpeechFrame = -1,
    this.speechWindowDurationMs = 0,
    this.voicedDurationMs = 0,
    this.totalDurationMs = 0,
  });

  final double wordsPerMinute;
  final int pauseCount;
  final double errorRate;

  /// Speech quality/performance score from 0 to 100; higher means better speech.
  /// FAST risk consumers must use `100 - score` instead of this value.
  final double score;
  final String transcript;

  /// FAST risk score from 0 to 100; higher means higher FAST suspicion.
  /// Throws for inconclusive audio so invalid Speech cannot be treated as healthy risk 0.
  double get fastRiskScore {
    if (!hasValidAudio) {
      throw StateError('speech_result_inconclusive');
    }
    return (100 - score).clamp(0, 100).toDouble();
  }

  bool get hasValidAudio {
    if (qualityStatus == 'failed' || speakRiskLabel == 'speak_risk_inconclusive') {
      return false;
    }
    const Set<String> blockingAudioFlags = <String>{
      'speech_empty',
      'speech_unstable_capture',
    };
    return !qualityFlags.any(blockingAudioFlags.contains);
  }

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
  final double? recognitionConfidence;
  final String qualityStatus;
  final List<String> qualityFlags;
  final String localeTag;
  final double? articulationRateWpm;
  final int firstSpeechFrame;
  final int lastSpeechFrame;
  final int speechWindowDurationMs;
  final int voicedDurationMs;
  final int totalDurationMs;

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
        recognitionConfidence,
        qualityStatus,
        qualityFlags,
        localeTag,
        articulationRateWpm,
        firstSpeechFrame,
        lastSpeechFrame,
        speechWindowDurationMs,
        voicedDurationMs,
        totalDurationMs,
      ];
}
