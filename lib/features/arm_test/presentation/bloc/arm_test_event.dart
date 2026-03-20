part of 'arm_test_bloc.dart';

sealed class ArmTestEvent extends Equatable {
  const ArmTestEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class ArmTestStarted extends ArmTestEvent {
  const ArmTestStarted();
}

class ArmTestRetried extends ArmTestEvent {
  const ArmTestRetried();
}
