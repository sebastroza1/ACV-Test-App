import 'package:equatable/equatable.dart';

enum FaceGestureType { neutral, smile, angry }

class FaceCaptureRequest extends Equatable {
  const FaceCaptureRequest({
    required this.gestureType,
    this.imagesToCapture = 10,
    this.captureDelayMs = 280,
  });

  final FaceGestureType gestureType;
  final int imagesToCapture;
  final int captureDelayMs;

  @override
  List<Object?> get props => <Object?>[gestureType, imagesToCapture, captureDelayMs];
}

class FaceDetectionStatus extends Equatable {
  const FaceDetectionStatus({
    required this.faceDetected,
    required this.faceInsideGuide,
    this.faceCount = 0,
  });

  final bool faceDetected;
  final bool faceInsideGuide;
  final int faceCount;

  bool get canCapture => faceDetected && faceInsideGuide;

  @override
  List<Object?> get props => <Object?>[faceDetected, faceInsideGuide, faceCount];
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
  final String predictedLabel;
  final double confidence;
  final double droopScore;
  final double thresholdUsed;

  bool get isInconclusive => predictedLabel == 'inconclusive';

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
    required this.thresholdUsed,
  });

  final FaceGestureType gestureType;
  final int totalImages;
  final int validAnalyses;
  final int inconclusiveCount;
  final List<FaceImageAnalysis> individualResults;
  final double averageConfidence;
  final double averageDroopScore;
  final String finalSeriesLabel;
  final bool facialDroopDetected;
  final double thresholdUsed;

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
        thresholdUsed,
      ];
}

class FaceTestResult extends Equatable {
  const FaceTestResult({
    this.neutralSeriesResult,
    this.smileSeriesResult,
    this.angrySeriesResult,
    required this.globalAverageScore,
    required this.globalAverageConfidence,
    required this.finalFaceLabel,
    required this.facialDroopDetected,
    required this.summaryMessage,
  });

  final FaceSeriesAnalysis? neutralSeriesResult;
  final FaceSeriesAnalysis? smileSeriesResult;
  final FaceSeriesAnalysis? angrySeriesResult;
  final double globalAverageScore;
  final double globalAverageConfidence;
  final String finalFaceLabel;
  final bool facialDroopDetected;
  final String summaryMessage;

  bool get isCompleted =>
      neutralSeriesResult != null && smileSeriesResult != null && angrySeriesResult != null;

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
      ];
}
