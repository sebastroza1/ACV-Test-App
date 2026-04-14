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
        recognitionConfidence,
      ];
}
