part of 'face_test_bloc.dart';

enum FaceStep { neutral, smile, angry, done }

sealed class FaceTestState extends Equatable {
  const FaceTestState({
    this.cameraController,
    this.detectionStatus = const FaceDetectionStatus(faceDetected: false, withinGuide: false),
    this.completedSeries = const <FaceGestureType, FaceSeriesAnalysis>{},
    this.finalResult,
    this.latestSeries,
    this.captureProgress = const FaceCaptureProgress(captured: 0, analyzed: 0, target: 10, message: ''),
    this.modelStatusMessage = 'face_model_status_loading',
    this.currentStep = FaceStep.neutral,
    this.canFlipCamera = false,
    this.activeLensDirection = CameraLensDirection.front,
  });

  final CameraController? cameraController;
  final FaceDetectionStatus detectionStatus;
  final Map<FaceGestureType, FaceSeriesAnalysis> completedSeries;
  final FaceTestResult? finalResult;
  final FaceSeriesAnalysis? latestSeries;
  final FaceCaptureProgress captureProgress;
  final String modelStatusMessage;
  final FaceStep currentStep;
  final bool canFlipCamera;
  final CameraLensDirection activeLensDirection;

  @override
  List<Object?> get props => <Object?>[
        cameraController,
        detectionStatus,
        completedSeries,
        finalResult,
        latestSeries,
        captureProgress,
        modelStatusMessage,
        currentStep,
        canFlipCamera,
        activeLensDirection,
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
    required super.modelStatusMessage,
    required super.currentStep,
    required super.canFlipCamera,
    required super.activeLensDirection,
  });
}

class FaceWaitingForFace extends FaceTestState {
  const FaceWaitingForFace({
    required super.cameraController,
    required super.detectionStatus,
    required super.completedSeries,
    required super.finalResult,
    required super.latestSeries,
    required super.captureProgress,
    required super.modelStatusMessage,
    required super.currentStep,
    required super.canFlipCamera,
    required super.activeLensDirection,
  });
}

class FaceCapturingSeries extends FaceTestState {
  const FaceCapturingSeries({
    required this.gestureType,
    required this.captureIndex,
    required this.total,
    required super.completedSeries,
    required super.cameraController,
    required super.detectionStatus,
    required super.finalResult,
    required super.latestSeries,
    required super.captureProgress,
    required super.modelStatusMessage,
    required super.currentStep,
    required super.canFlipCamera,
    required super.activeLensDirection,
  });

  final FaceGestureType gestureType;
  final int captureIndex;
  final int total;

  @override
  List<Object?> get props => <Object?>[
        gestureType,
        captureIndex,
        total,
        completedSeries,
        cameraController,
        detectionStatus,
        finalResult,
        latestSeries,
        captureProgress,
        modelStatusMessage,
      ];
}

class FaceSeriesCompleted extends FaceTestState {
  const FaceSeriesCompleted({
    required super.latestSeries,
    required super.completedSeries,
    required super.finalResult,
    required super.cameraController,
    required super.detectionStatus,
    required super.captureProgress,
    required super.modelStatusMessage,
    required super.currentStep,
    required super.canFlipCamera,
    required super.activeLensDirection,
  });
}

class FaceError extends FaceTestState {
  const FaceError(this.message);

  final String message;

  @override
  List<Object?> get props => <Object?>[message];
}
