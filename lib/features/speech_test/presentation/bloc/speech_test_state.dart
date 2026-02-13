part of 'speech_test_bloc.dart';

enum SpeechStatus { initial, loading, loaded, error }

class SpeechTestState extends Equatable {
  final SpeechStatus status;
  final SpeechTestResult? result;
  final String message;

  const SpeechTestState({required this.status, this.result, this.message = ''});
  const SpeechTestState.initial() : this(status: SpeechStatus.initial);

  SpeechTestState copyWith({SpeechStatus? status, SpeechTestResult? result, String? message}) {
    return SpeechTestState(status: status ?? this.status, result: result ?? this.result, message: message ?? this.message);
  }

  @override
  List<Object?> get props => [status, result, message];
}
