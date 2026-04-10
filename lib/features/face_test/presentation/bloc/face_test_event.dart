part of 'face_test_bloc.dart';

sealed class FaceTestEvent extends Equatable {
  const FaceTestEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class InitializeFaceTest extends FaceTestEvent {
  const InitializeFaceTest();
}

class FaceDetectedInPreviewChanged extends FaceTestEvent {
  const FaceDetectedInPreviewChanged(this.status);

  final FaceDetectionStatus status;

  @override
  List<Object?> get props => <Object?>[status];
}

class FaceCaptureProgressChanged extends FaceTestEvent {
  const FaceCaptureProgressChanged(this.progress);

  final FaceCaptureProgress progress;

  @override
  List<Object?> get props => <Object?>[progress];
}

class CaptureNeutralSeriesRequested extends FaceTestEvent {
  const CaptureNeutralSeriesRequested();
}

class CaptureSmileSeriesRequested extends FaceTestEvent {
  const CaptureSmileSeriesRequested();
}

class CaptureAngrySeriesRequested extends FaceTestEvent {
  const CaptureAngrySeriesRequested();
}

class CaptureCurrentStepRequested extends FaceTestEvent {
  const CaptureCurrentStepRequested();
}

class ToggleCameraRequested extends FaceTestEvent {
  const ToggleCameraRequested();
}

class ResetFaceTest extends FaceTestEvent {
  const ResetFaceTest();
}
