part of 'face_test_bloc.dart';

sealed class FaceTestState extends Equatable {
  const FaceTestState({
    this.cameraController,
    this.detectionStatus = const FaceDetectionStatus(faceDetected: false, withinGuide: false),
    this.completedSeries = const <FaceGestureType, FaceSeriesAnalysis>{},
    this.finalResult,
    this.latestSeries,
  });

  final CameraController? cameraController;
  final FaceDetectionStatus detectionStatus;
  final Map<FaceGestureType, FaceSeriesAnalysis> completedSeries;
  final FaceTestResult? finalResult;
  final FaceSeriesAnalysis? latestSeries;

  @override
  List<Object?> get props => <Object?>[
        cameraController,
        detectionStatus,
        completedSeries,
        finalResult,
        latestSeries,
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
  });
}

class FaceWaitingForFace extends FaceTestState {
  const FaceWaitingForFace({
    required super.cameraController,
    required super.detectionStatus,
    required super.completedSeries,
    required super.finalResult,
    required super.latestSeries,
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
      ];
}

class FaceSeriesCompleted extends FaceTestState {
  const FaceSeriesCompleted({
    required super.latestSeries,
    required super.completedSeries,
    required super.finalResult,
    required super.cameraController,
    required super.detectionStatus,
  });
}

class FaceError extends FaceTestState {
  const FaceError(this.message);

  final String message;

  @override
  List<Object?> get props => <Object?>[message];
}
