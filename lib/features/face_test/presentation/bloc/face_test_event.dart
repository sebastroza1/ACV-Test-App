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

class CaptureNeutralSeriesRequested extends FaceTestEvent {
  const CaptureNeutralSeriesRequested();
}

class CaptureSmileSeriesRequested extends FaceTestEvent {
  const CaptureSmileSeriesRequested();
}

class CaptureAngrySeriesRequested extends FaceTestEvent {
  const CaptureAngrySeriesRequested();
}

class CaptureProgressUpdated extends FaceTestEvent {
  const CaptureProgressUpdated({required this.captured, required this.total});

  final int captured;
  final int total;

  @override
  List<Object?> get props => <Object?>[captured, total];
}

class ResetFaceTest extends FaceTestEvent {
  const ResetFaceTest();
}
