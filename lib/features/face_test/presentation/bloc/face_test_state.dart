part of 'face_test_bloc.dart';

class FaceStateData extends Equatable {
  const FaceStateData({
    this.cameraController,
    this.detectionStatus = const FaceDetectionStatus(faceDetected: false, faceInsideGuide: false),
    this.captureProgress = 0,
    this.currentGesture,
    this.lastCompletedSeries,
    this.seriesResults = const <FaceGestureType, FaceSeriesAnalysis>{},
    this.finalResult,
    this.assessment,
  });

  final Object? cameraController;
  final FaceDetectionStatus detectionStatus;
  final double captureProgress;
  final FaceGestureType? currentGesture;
  final FaceSeriesAnalysis? lastCompletedSeries;
  final Map<FaceGestureType, FaceSeriesAnalysis> seriesResults;
  final FaceTestResult? finalResult;
  final FaceAssessment? assessment;

  FaceStateData copyWith({
    Object? cameraController,
    FaceDetectionStatus? detectionStatus,
    double? captureProgress,
    FaceGestureType? currentGesture,
    FaceSeriesAnalysis? lastCompletedSeries,
    Map<FaceGestureType, FaceSeriesAnalysis>? seriesResults,
    FaceTestResult? finalResult,
    FaceAssessment? assessment,
  }) {
    return FaceStateData(
      cameraController: cameraController ?? this.cameraController,
      detectionStatus: detectionStatus ?? this.detectionStatus,
      captureProgress: captureProgress ?? this.captureProgress,
      currentGesture: currentGesture ?? this.currentGesture,
      lastCompletedSeries: lastCompletedSeries ?? this.lastCompletedSeries,
      seriesResults: seriesResults ?? this.seriesResults,
      finalResult: finalResult ?? this.finalResult,
      assessment: assessment ?? this.assessment,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        cameraController,
        detectionStatus,
        captureProgress,
        currentGesture,
        lastCompletedSeries,
        seriesResults,
        finalResult,
        assessment,
      ];
}

sealed class FaceTestState extends Equatable {
  const FaceTestState({this.data = const FaceStateData()});

  final FaceStateData data;

  @override
  List<Object?> get props => <Object?>[data];
}

class FaceInitial extends FaceTestState {
  const FaceInitial() : super();
}

class FaceLoading extends FaceTestState {
  const FaceLoading({super.data});
}

class FaceCameraReady extends FaceTestState {
  const FaceCameraReady({FaceStateData data = const FaceStateData()}) : super(data: data);
}

class FaceWaitingForFace extends FaceTestState {
  const FaceWaitingForFace({required super.data});
}

class FaceReadyToCapture extends FaceTestState {
  const FaceReadyToCapture({required super.data});
}

class FaceCapturingSeries extends FaceTestState {
  const FaceCapturingSeries({required super.data});
}

class FaceSeriesCompleted extends FaceTestState {
  const FaceSeriesCompleted({required super.data});
}

class FaceAllSeriesCompleted extends FaceTestState {
  const FaceAllSeriesCompleted({required super.data});
}

class FaceError extends FaceTestState {
  const FaceError(this.message, {FaceStateData data = const FaceStateData()}) : super(data: data);

  final String message;

  @override
  List<Object?> get props => <Object?>[message, data];
}
