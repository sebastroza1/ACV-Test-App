import 'package:equatable/equatable.dart';

enum SpeakQualityStatus { ok, noisy, invalid, noSpeechDetected, unknown }

enum SpeakFinalBand { invalid, low, mild, moderate, marked }

class SpeakResultModel extends Equatable {
  const SpeakResultModel({
    required this.qualityStatus,
    required this.qualityFlags,
    required this.speechFlags,
    required this.onsetLatencyMs,
    required this.pauseCount,
    required this.meanPauseMs,
    required this.maxPauseMs,
    required this.pauseRatio,
    required this.wordsAccuracy,
    required this.normalizedEditSimilarity,
    required this.recognitionConfidence,
    required this.finalBand,
    required this.accuracyPercent,
    required this.speechRiskPercent,
    required this.noiseFloorDbfs,
    required this.finalScore,
    required this.summaryKey,
    required this.localeTag,
    required this.speechRate,
    required this.articulationRate,
    required this.phraseScore,
    required this.personalScore,
    required this.fluencyScore,
    required this.qualityScore,
  });

  final SpeakQualityStatus qualityStatus;
  final List<String> qualityFlags;
  final List<String> speechFlags;
  final int onsetLatencyMs;
  final int pauseCount;
  final double meanPauseMs;
  final int maxPauseMs;
  final double pauseRatio;
  final double wordsAccuracy;
  final double normalizedEditSimilarity;
  final double? recognitionConfidence;
  final SpeakFinalBand finalBand;
  final double accuracyPercent;
  final double speechRiskPercent;
  final double noiseFloorDbfs;
  final double finalScore;
  final String summaryKey;
  final String localeTag;
  final double speechRate;
  final double? articulationRate;
  final double phraseScore;
  final double personalScore;
  final double fluencyScore;
  final double qualityScore;

  @override
  List<Object?> get props => <Object?>[
        qualityStatus,
        qualityFlags,
        speechFlags,
        onsetLatencyMs,
        pauseCount,
        meanPauseMs,
        maxPauseMs,
        pauseRatio,
        wordsAccuracy,
        normalizedEditSimilarity,
        recognitionConfidence,
        finalBand,
        accuracyPercent,
        speechRiskPercent,
        noiseFloorDbfs,
        finalScore,
        summaryKey,
        localeTag,
        speechRate,
        articulationRate,
        phraseScore,
        personalScore,
        fluencyScore,
        qualityScore,
      ];
}
