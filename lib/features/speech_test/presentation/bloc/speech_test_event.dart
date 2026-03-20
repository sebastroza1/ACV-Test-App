part of 'speech_test_bloc.dart';

sealed class SpeechTestEvent extends Equatable {
  const SpeechTestEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class SpeechTestStarted extends SpeechTestEvent {
  const SpeechTestStarted(this.expectedPhrase);

  final String expectedPhrase;

  @override
  List<Object?> get props => <Object?>[expectedPhrase];
}

class SpeechTestRetried extends SpeechTestEvent {
  const SpeechTestRetried();
}
