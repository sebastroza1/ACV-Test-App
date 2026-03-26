import 'package:equatable/equatable.dart';

import 'face_test_entities.dart';

class FaceAssessment extends Equatable {
  const FaceAssessment({
    required this.predictedLabel,
    required this.confidence,
    required this.score,
    required this.controlledFailure,
    this.faceTestResult,
  });

  final String predictedLabel;
  final double confidence;
  final double score;
  final bool controlledFailure;
  final FaceTestResult? faceTestResult;

  @override
  List<Object?> get props =>
      <Object?>[predictedLabel, confidence, score, controlledFailure, faceTestResult];
}
