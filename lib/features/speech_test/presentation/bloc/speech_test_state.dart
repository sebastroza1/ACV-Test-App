part of 'speech_test_bloc.dart';

enum SpeechTestStatus { initial, loading, success, failure }

class SpeechTestState extends Equatable {
  const SpeechTestState({
    this.status = SpeechTestStatus.initial,
    this.assessment,
    this.errorMessage,
  });

  final SpeechTestStatus status;
  final SpeechAssessment? assessment;
  final String? errorMessage;

  SpeechTestState copyWith({
    SpeechTestStatus? status,
    SpeechAssessment? assessment,
    String? errorMessage,
  }) {
    return SpeechTestState(
      status: status ?? this.status,
      assessment: assessment ?? this.assessment,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => <Object?>[status, assessment, errorMessage];
}
