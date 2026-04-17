import 'package:equatable/equatable.dart';

class SpeakAttempt extends Equatable {
  const SpeakAttempt({
    required this.promptId,
    required this.audioPath,
    required this.transcript,
    required this.startedAt,
    required this.endedAt,
    required this.latencyMs,
    required this.durationMs,
    required this.wasRetried,
    required this.onsetLatencyMs,
    required this.pauseCount,
    required this.meanPauseMs,
    required this.maxPauseMs,
    required this.pauseRatio,
    required this.speechRateWpm,
    required this.qualityStatus,
    required this.qualityFlags,
    this.articulationRateWpm,
    this.recognitionConfidence,
  });

  final String promptId;
  final String? audioPath;
  final String transcript;
  final DateTime startedAt;
  final DateTime endedAt;
  final int latencyMs;
  final int durationMs;
  final bool wasRetried;
  final int onsetLatencyMs;
  final int pauseCount;
  final double meanPauseMs;
  final int maxPauseMs;
  final double pauseRatio;
  final double speechRateWpm;
  final double? articulationRateWpm;
  final String qualityStatus;
  final List<String> qualityFlags;
  final double? recognitionConfidence;

  @override
  List<Object?> get props => <Object?>[
        promptId,
        audioPath,
        transcript,
        startedAt,
        endedAt,
        latencyMs,
        durationMs,
        wasRetried,
        onsetLatencyMs,
        pauseCount,
        meanPauseMs,
        maxPauseMs,
        pauseRatio,
        speechRateWpm,
        articulationRateWpm,
        qualityStatus,
        qualityFlags,
        recognitionConfidence,
      ];
}
