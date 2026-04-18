part of 'speech_test_bloc.dart';

sealed class SpeechTestEvent extends Equatable {
  const SpeechTestEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class SpeechFlowInitialized extends SpeechTestEvent {
  const SpeechFlowInitialized(this.localeTag);

  final String localeTag;

  @override
  List<Object?> get props => <Object?>[localeTag];
}

class SpeechFlowStarted extends SpeechTestEvent {
  const SpeechFlowStarted();
}

class SpeechRecordPressed extends SpeechTestEvent {
  const SpeechRecordPressed();
}

class SpeechRetryPressed extends SpeechTestEvent {
  const SpeechRetryPressed();
}

class SpeechPromptSkipped extends SpeechTestEvent {
  const SpeechPromptSkipped();
}

class SpeechContinueRequested extends SpeechTestEvent {
  const SpeechContinueRequested();
}

class _SpeechAudioLevelUpdated extends SpeechTestEvent {
  const _SpeechAudioLevelUpdated(this.level);

  final double level;

  @override
  List<Object?> get props => <Object?>[level];
}

class _SpeechTranscriptUpdated extends SpeechTestEvent {
  const _SpeechTranscriptUpdated(this.transcript);

  final String transcript;

  @override
  List<Object?> get props => <Object?>[transcript];
}
