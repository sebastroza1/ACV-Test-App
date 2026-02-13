import 'package:equatable/equatable.dart';

class SpeechTestResult extends Equatable {
  final double wordsPerMinute;
  final int pausesAboveThreshold;
  final double errorRate;
  final double score;

  const SpeechTestResult({
    required this.wordsPerMinute,
    required this.pausesAboveThreshold,
    required this.errorRate,
    required this.score,
  });

  @override
  List<Object?> get props => [wordsPerMinute, pausesAboveThreshold, errorRate, score];
}
