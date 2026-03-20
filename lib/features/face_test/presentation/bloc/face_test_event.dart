part of 'face_test_bloc.dart';

sealed class FaceTestEvent extends Equatable {
  const FaceTestEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class FaceTestStarted extends FaceTestEvent {
  const FaceTestStarted();
}

class FaceTestRetried extends FaceTestEvent {
  const FaceTestRetried();
}
