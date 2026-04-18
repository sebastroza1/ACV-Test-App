part of 'speech_test_bloc.dart';

enum SpeechUiStatus { idle, asking, recording, processing, success, error, completed }

class SpeechTestState extends Equatable {
  const SpeechTestState({
    this.status = SpeechUiStatus.idle,
    this.prompts = const <SpeakPrompt>[],
    this.attempts = const <SpeakAttempt>[],
    this.evaluations = const <SpeakEvaluation>[],
    this.retryUsedPromptIds = const <String>{},
    this.currentIndex = 0,
    this.errorMessage,
    this.assessment,
    this.profile,
    this.localeTag = 'es-CL',
    this.currentAudioLevel = 0,
    this.liveTranscript = '',
    this.lastEvaluatedPromptId,
    this.lastResponseMatched,
  });

  final SpeechUiStatus status;
  final List<SpeakPrompt> prompts;
  final List<SpeakAttempt> attempts;
  final List<SpeakEvaluation> evaluations;
  final Set<String> retryUsedPromptIds;
  final int currentIndex;
  final String? errorMessage;
  final SpeechAssessment? assessment;
  final UserProfile? profile;
  final String localeTag;
  final double currentAudioLevel;
  final String liveTranscript;
  final String? lastEvaluatedPromptId;
  final bool? lastResponseMatched;

  SpeakPrompt? get currentPrompt => currentIndex >= prompts.length ? null : prompts[currentIndex];

  double get progress => prompts.isEmpty ? 0 : (currentIndex / prompts.length).clamp(0, 1);

  SpeechTestState copyWith({
    SpeechUiStatus? status,
    List<SpeakPrompt>? prompts,
    List<SpeakAttempt>? attempts,
    List<SpeakEvaluation>? evaluations,
    Set<String>? retryUsedPromptIds,
    int? currentIndex,
    String? errorMessage,
    bool clearError = false,
    SpeechAssessment? assessment,
    UserProfile? profile,
    String? localeTag,
    double? currentAudioLevel,
    String? liveTranscript,
    String? lastEvaluatedPromptId,
    bool? lastResponseMatched,
  }) {
    return SpeechTestState(
      status: status ?? this.status,
      prompts: prompts ?? this.prompts,
      attempts: attempts ?? this.attempts,
      evaluations: evaluations ?? this.evaluations,
      retryUsedPromptIds: retryUsedPromptIds ?? this.retryUsedPromptIds,
      currentIndex: currentIndex ?? this.currentIndex,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      assessment: assessment ?? this.assessment,
      profile: profile ?? this.profile,
      localeTag: localeTag ?? this.localeTag,
      currentAudioLevel: currentAudioLevel ?? this.currentAudioLevel,
      liveTranscript: liveTranscript ?? this.liveTranscript,
      lastEvaluatedPromptId: lastEvaluatedPromptId ?? this.lastEvaluatedPromptId,
      lastResponseMatched: lastResponseMatched ?? this.lastResponseMatched,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        status,
        prompts,
        attempts,
        evaluations,
        retryUsedPromptIds,
        currentIndex,
        errorMessage,
        assessment,
        profile,
        localeTag,
        currentAudioLevel,
        liveTranscript,
        lastEvaluatedPromptId,
        lastResponseMatched,
      ];
}
