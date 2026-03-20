part of 'arm_test_bloc.dart';

enum ArmTestStatus { initial, loading, success, failure }

class ArmTestState extends Equatable {
  const ArmTestState({
    this.status = ArmTestStatus.initial,
    this.assessment,
    this.errorMessage,
  });

  final ArmTestStatus status;
  final ArmAssessment? assessment;
  final String? errorMessage;

  ArmTestState copyWith({
    ArmTestStatus? status,
    ArmAssessment? assessment,
    String? errorMessage,
  }) {
    return ArmTestState(
      status: status ?? this.status,
      assessment: assessment ?? this.assessment,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => <Object?>[status, assessment, errorMessage];
}
