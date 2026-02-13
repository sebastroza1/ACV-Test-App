part of 'speech_test_bloc.dart';

sealed class SpeechTestEvent extends Equatable {
  const SpeechTestEvent();

  @override
  List<Object?> get props => [];
}

class SpeechTestStarted extends SpeechTestEvent {
  const SpeechTestStarted();
}
