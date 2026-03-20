part of 'face_test_bloc.dart';

enum FaceTestStatus { initial, loading, success, failure }

class FaceTestState extends Equatable {
  const FaceTestState({
    this.status = FaceTestStatus.initial,
    this.assessment,
    this.errorMessage,
  });

  final FaceTestStatus status;
  final FaceAssessment? assessment;
  final String? errorMessage;

  FaceTestState copyWith({
    FaceTestStatus? status,
    FaceAssessment? assessment,
    String? errorMessage,
  }) {
    return FaceTestState(
      status: status ?? this.status,
      assessment: assessment ?? this.assessment,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => <Object?>[status, assessment, errorMessage];
}
