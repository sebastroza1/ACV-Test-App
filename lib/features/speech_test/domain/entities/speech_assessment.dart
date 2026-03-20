import 'package:equatable/equatable.dart';

class SpeechAssessment extends Equatable {
  const SpeechAssessment({
    required this.wordsPerMinute,
    required this.pauseCount,
    required this.errorRate,
    required this.score,
    required this.transcript,
  });

  final double wordsPerMinute;
  final int pauseCount;
  final double errorRate;
  final double score;
  final String transcript;

  @override
  List<Object?> get props => <Object?>[
        wordsPerMinute,
        pauseCount,
        errorRate,
        score,
        transcript,
      ];
}
