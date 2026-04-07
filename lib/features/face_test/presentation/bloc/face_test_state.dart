part of 'face_test_bloc.dart';

enum FaceLiveAnalysisStatus {
  initializingCamera,
  searchingFace,
  faceDetected,
  faceOutOfGuide,
  faceUnstable,
  readyToAnalyze,
  analyzing,
  scoreAvailable,
  analysisError,
}

sealed class FaceTestState extends Equatable {
  const FaceTestState({
    this.cameraController,
    this.detectionStatus = const FaceDetectionStatus(faceDetected: false, withinGuide: false),
    this.completedSeries = const <FaceGestureType, FaceSeriesAnalysis>{},
    this.finalResult,
    this.latestSeries,
    this.captureProgress = const FaceCaptureProgress(captured: 0, analyzed: 0, target: 10, message: ''),
    this.analysisStatus = FaceLiveAnalysisStatus.initializingCamera,
    this.latestScore,
    this.latestInterpretation,
    this.errorMessage,
  });

  final CameraController? cameraController;
  final FaceDetectionStatus detectionStatus;
  final Map<FaceGestureType, FaceSeriesAnalysis> completedSeries;
  final FaceTestResult? finalResult;
  final FaceSeriesAnalysis? latestSeries;
  final FaceCaptureProgress captureProgress;
  final FaceLiveAnalysisStatus analysisStatus;
  final double? latestScore;
  final FacePredictionLabel? latestInterpretation;
  final String? errorMessage;

  @override
  List<Object?> get props => <Object?>[
        cameraController,
        detectionStatus,
        completedSeries,
        finalResult,
        latestSeries,
        captureProgress,
        analysisStatus,
        latestScore,
        latestInterpretation,
        errorMessage,
      ];
}

class FaceInitial extends FaceTestState {
  const FaceInitial();
}

class FaceLoading extends FaceTestState {
  const FaceLoading();
}

class FaceCameraReady extends FaceTestState {
  const FaceCameraReady({
    required super.cameraController,
    required super.detectionStatus,
    required super.completedSeries,
    required super.finalResult,
    required super.latestSeries,
    required super.captureProgress,
    required super.analysisStatus,
    super.latestScore,
    super.latestInterpretation,
    super.errorMessage,
  });
}

class FaceSeriesCompleted extends FaceTestState {
  const FaceSeriesCompleted({
    required super.latestSeries,
    required super.completedSeries,
    required super.finalResult,
    required super.cameraController,
    required super.detectionStatus,
    required super.captureProgress,
    required super.analysisStatus,
    required super.latestScore,
    required super.latestInterpretation,
  });
}

class FaceError extends FaceTestState {
  const FaceError(this.message);

  final String message;

  @override
  List<Object?> get props => <Object?>[message];
}
