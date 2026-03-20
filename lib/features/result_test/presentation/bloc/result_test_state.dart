part of 'result_test_bloc.dart';

enum ResultTestStatus { initial, loading, success }

class ResultTestState extends Equatable {
  const ResultTestState({
    this.status = ResultTestStatus.initial,
    this.assessment,
  });

  final ResultTestStatus status;
  final FinalAssessment? assessment;

  ResultTestState copyWith({
    ResultTestStatus? status,
    FinalAssessment? assessment,
  }) {
    return ResultTestState(
      status: status ?? this.status,
      assessment: assessment ?? this.assessment,
    );
  }

  @override
  List<Object?> get props => <Object?>[status, assessment];
}
