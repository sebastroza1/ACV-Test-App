import 'package:equatable/equatable.dart';

enum FaceGestureType { neutral, smile, angry }

enum FacePredictionLabel { normal, palsy, inconclusive }

enum FaceRiskSeverity { none, mild, moderate, high }

class FaceCaptureProgress extends Equatable {
  const FaceCaptureProgress({
    required this.captured,
    required this.analyzed,
    required this.target,
    required this.message,
  });

  final int captured;
  final int analyzed;
  final int target;
  final String message;

  @override
  List<Object?> get props => <Object?>[captured, analyzed, target, message];
}

class FaceDetectionStatus extends Equatable {
  const FaceDetectionStatus({
    required this.faceDetected,
    required this.withinGuide,
    this.isStable = false,
    this.hint = 'centra tu rostro en la guía',
  });

  final bool faceDetected;
  final bool withinGuide;
  final bool isStable;
  final String hint;

  @override
  List<Object?> get props => <Object?>[faceDetected, withinGuide, isStable, hint];
}

class FaceCaptureRequest extends Equatable {
  const FaceCaptureRequest({
    required this.gestureType,
    this.imageCount = 10,
    this.captureIntervalMs = 220,
    this.maxAttempts = 80,
    this.minValidFrames = 10,
  });

  final FaceGestureType gestureType;
  final int imageCount;
  final int captureIntervalMs;
  final int maxAttempts;
  final int minValidFrames;

  @override
  List<Object?> get props => <Object?>[gestureType, imageCount, captureIntervalMs, maxAttempts, minValidFrames];
}

class FaceImageAnalysis extends Equatable {
  const FaceImageAnalysis({
    required this.imageIndex,
    required this.gestureType,
    required this.faceDetected,
    required this.landmarksAvailable,
    required this.predictedLabel,
    required this.confidence,
    required this.droopScore,
    required this.thresholdUsed,
  });

  final int imageIndex;
  final FaceGestureType gestureType;
  final bool faceDetected;
  final bool landmarksAvailable;
  final FacePredictionLabel predictedLabel;
  final double confidence;
  final double droopScore;
  final double thresholdUsed;

  bool get isConclusive => predictedLabel != FacePredictionLabel.inconclusive;

  @override
  List<Object?> get props => <Object?>[
        imageIndex,
        gestureType,
        faceDetected,
        landmarksAvailable,
        predictedLabel,
        confidence,
        droopScore,
        thresholdUsed,
      ];
}

class FaceSeriesAnalysis extends Equatable {
  const FaceSeriesAnalysis({
    required this.gestureType,
    required this.totalImages,
    required this.validAnalyses,
    required this.inconclusiveCount,
    required this.individualResults,
    required this.averageConfidence,
    required this.averageDroopScore,
    required this.finalSeriesLabel,
    required this.facialDroopDetected,
    required this.severity,
  });

  final FaceGestureType gestureType;
  final int totalImages;
  final int validAnalyses;
  final int inconclusiveCount;
  final List<FaceImageAnalysis> individualResults;
  final double averageConfidence;
  final double averageDroopScore;
  final FacePredictionLabel finalSeriesLabel;
  final bool facialDroopDetected;
  final FaceRiskSeverity severity;

  @override
  List<Object?> get props => <Object?>[
        gestureType,
        totalImages,
        validAnalyses,
        inconclusiveCount,
        individualResults,
        averageConfidence,
        averageDroopScore,
        finalSeriesLabel,
        facialDroopDetected,
        severity,
      ];
}

class FaceTestResult extends Equatable {
  const FaceTestResult({
    required this.neutralSeriesResult,
    required this.smileSeriesResult,
    required this.angrySeriesResult,
    required this.globalAverageScore,
    required this.globalAverageConfidence,
    required this.finalFaceLabel,
    required this.facialDroopDetected,
    required this.summaryMessage,
    required this.severity,
    required this.mostCompromisedGesture,
  });

  final FaceSeriesAnalysis neutralSeriesResult;
  final FaceSeriesAnalysis smileSeriesResult;
  final FaceSeriesAnalysis angrySeriesResult;
  final double globalAverageScore;
  final double globalAverageConfidence;
  final FacePredictionLabel finalFaceLabel;
  final bool facialDroopDetected;
  final String summaryMessage;
  final FaceRiskSeverity severity;
  final FaceGestureType mostCompromisedGesture;

  @override
  List<Object?> get props => <Object?>[
        neutralSeriesResult,
        smileSeriesResult,
        angrySeriesResult,
        globalAverageScore,
        globalAverageConfidence,
        finalFaceLabel,
        facialDroopDetected,
        summaryMessage,
        severity,
        mostCompromisedGesture,
      ];
}

class FaceAssessment extends Equatable {
  const FaceAssessment({
    required this.predictedLabel,
    required this.confidence,
    required this.score,
    required this.controlledFailure,
    this.result,
  });

  final String predictedLabel;
  final double confidence;
  final double score;
  final bool controlledFailure;
  final FaceTestResult? result;

  @override
  List<Object?> get props => <Object?>[predictedLabel, confidence, score, controlledFailure, result];
}
