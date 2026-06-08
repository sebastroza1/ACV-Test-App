part of 'arm_test_bloc.dart';

sealed class ArmTestEvent extends Equatable {
  const ArmTestEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class ArmModuleStarted extends ArmTestEvent {
  const ArmModuleStarted([this.localeTag = 'es-CL']);

  final String localeTag;

  @override
  List<Object?> get props => <Object?>[localeTag];
}

class ArmFirstSideSelected extends ArmTestEvent {
  const ArmFirstSideSelected(this.side);
  final ArmSide side;

  @override
  List<Object?> get props => <Object?>[side];
}

class ArmStartSidePressed extends ArmTestEvent {
  const ArmStartSidePressed();
}

class ArmNoMobilityPressed extends ArmTestEvent {
  const ArmNoMobilityPressed();
}

class ArmSkipSidePressed extends ArmTestEvent {
  const ArmSkipSidePressed();
}

class ArmSkipModulePressed extends ArmTestEvent {
  const ArmSkipModulePressed();
}

class ArmSkipExercisePressed extends ArmTestEvent {
  const ArmSkipExercisePressed();
}

class ArmContinuePressed extends ArmTestEvent {
  const ArmContinuePressed();
}
