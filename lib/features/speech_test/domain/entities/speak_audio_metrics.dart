import 'package:equatable/equatable.dart';

class SpeakAudioMetrics extends Equatable {
  const SpeakAudioMetrics({
    required this.frameMs,
    required this.totalDurationMs,
    required this.voicedDurationMs,
    required this.firstSpeechFrame,
    required this.lastSpeechFrame,
    required this.speechWindowDurationMs,
    required this.onsetLatencyMs,
    required this.pauseCount,
    required this.longPauseCount,
    required this.meanPauseMs,
    required this.maxPauseMs,
    required this.pauseRatio,
    required this.averageLevel,
    required this.averageLevelDbfs,
    required this.noiseFloorDbfs,
    required this.clippingRatio,
    required this.speechRateWpm,
    required this.articulationRateWpm,
  });

  final int frameMs;
  final int totalDurationMs;
  final int voicedDurationMs;
  final int firstSpeechFrame;
  final int lastSpeechFrame;
  final int speechWindowDurationMs;
  final int onsetLatencyMs;
  final int pauseCount;
  final int longPauseCount;
  final double meanPauseMs;
  final int maxPauseMs;
  final double pauseRatio;
  final double averageLevel;
  final double averageLevelDbfs;
  final double noiseFloorDbfs;
  final double clippingRatio;
  final double speechRateWpm;
  final double articulationRateWpm;

  @override
  List<Object?> get props => <Object?>[
        frameMs,
        totalDurationMs,
        voicedDurationMs,
        firstSpeechFrame,
        lastSpeechFrame,
        speechWindowDurationMs,
        onsetLatencyMs,
        pauseCount,
        longPauseCount,
        meanPauseMs,
        maxPauseMs,
        pauseRatio,
        averageLevel,
        averageLevelDbfs,
        noiseFloorDbfs,
        clippingRatio,
        speechRateWpm,
        articulationRateWpm,
      ];
}
