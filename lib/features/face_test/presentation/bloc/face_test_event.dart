part of 'face_test_bloc.dart';

sealed class FaceTestEvent extends Equatable {
  const FaceTestEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

class InitializeFaceTest extends FaceTestEvent {
  const InitializeFaceTest();
}

class HybridFaceStateChanged extends FaceTestEvent {
  const HybridFaceStateChanged(this.liveState);

  final HybridFaceLiveState liveState;

  @override
  List<Object?> get props => <Object?>[liveState];
}

class ToggleCameraRequested extends FaceTestEvent {
  const ToggleCameraRequested();
}

class RetryFaceMeasurement extends FaceTestEvent {
  const RetryFaceMeasurement();
}

class ResetFaceTest extends FaceTestEvent {
  const ResetFaceTest();
}
