import 'package:equatable/equatable.dart';

class FaceAssessment extends Equatable {
  const FaceAssessment({
    required this.predictedLabel,
    required this.confidence,
    required this.score,
    required this.controlledFailure,
  });

  final String predictedLabel;
  final double confidence;
  final double score;
  final bool controlledFailure;

  @override
  List<Object?> get props => <Object?>[predictedLabel, confidence, score, controlledFailure];
}
