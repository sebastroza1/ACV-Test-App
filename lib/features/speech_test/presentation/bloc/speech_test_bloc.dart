import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_result.dart';
import '../../../user_profile/domain/entities/user_profile.dart';
import '../../../user_profile/domain/repositories/user_profile_repository.dart';
import '../../domain/entities/speak_attempt.dart';
import '../../domain/entities/speak_evaluation.dart';
import '../../domain/entities/speak_prompt.dart';
import '../../domain/entities/speak_result.dart';
import '../../domain/entities/speech_assessment.dart';
import '../../domain/services/personal_answer_validation_service.dart';
import '../../domain/services/speak_scoring_service.dart';
import '../../domain/usecases/run_speech_test_usecase.dart';

part 'speech_test_event.dart';
part 'speech_test_state.dart';

class SpeechTestBloc extends Bloc<SpeechTestEvent, SpeechTestState> {
  SpeechTestBloc(
    this._runSpeechTestUseCase,
    this._userProfileRepository,
    this._personalValidationService,
    this._speakScoringService,
  ) : super(const SpeechTestState()) {
    on<SpeechFlowInitialized>(_onInitialized);
    on<SpeechFlowStarted>(_onStarted);
    on<SpeechRecordPressed>(_onRecordPressed);
    on<SpeechRetryPressed>(_onRetryPressed);
    on<SpeechPromptSkipped>(_onPromptSkipped);
    on<SpeechContinueRequested>(_onContinue);
  }

  final RunSpeechTestUseCase _runSpeechTestUseCase;
  final UserProfileRepository _userProfileRepository;
  final PersonalAnswerValidationService _personalValidationService;
  final SpeakScoringService _speakScoringService;

  Future<void> _onInitialized(SpeechFlowInitialized event, Emitter<SpeechTestState> emit) async {
    final UserProfile? profile = await _userProfileRepository.getProfile();
    final List<SpeakPrompt> prompts = _buildPrompts(profile);
    emit(state.copyWith(
      profile: profile,
      prompts: prompts,
      status: SpeechUiStatus.idle,
      clearError: true,
    ));
  }

  void _onStarted(SpeechFlowStarted event, Emitter<SpeechTestState> emit) {
    if (state.prompts.isEmpty) {
      emit(state.copyWith(status: SpeechUiStatus.error, errorMessage: 'speech_error_no_prompts'));
      return;
    }
    emit(state.copyWith(status: SpeechUiStatus.asking));
  }

  Future<void> _onRecordPressed(SpeechRecordPressed event, Emitter<SpeechTestState> emit) async {
    if (state.currentPrompt == null) {
      return;
    }
    final SpeakPrompt prompt = state.currentPrompt!;
    emit(state.copyWith(status: SpeechUiStatus.recording, clearError: true));

    final bool isRetry = state.retryUsedPromptIds.contains(prompt.id);
    emit(state.copyWith(status: SpeechUiStatus.processing));

    final AppResult<SpeakAttempt> result = await _runSpeechTestUseCase(
      prompt: prompt,
      wasRetried: isRetry,
    );

    result.when(
      success: (SpeakAttempt attempt) {
        final SpeakEvaluation evaluation = _evaluate(prompt: prompt, attempt: attempt, profile: state.profile);
        final List<SpeakAttempt> attempts = <SpeakAttempt>[...state.attempts, attempt];
        final List<SpeakEvaluation> evaluations = <SpeakEvaluation>[...state.evaluations, evaluation];
        _advanceWithResult(emit, attempts, evaluations);
      },
      failure: (error) {
        if (!isRetry && prompt.allowRetry) {
          emit(state.copyWith(
            status: SpeechUiStatus.error,
            errorMessage: 'speech_retry_hint',
            retryUsedPromptIds: <String>{...state.retryUsedPromptIds, prompt.id},
          ));
          return;
        }
        final SpeakEvaluation evaluation = SpeakEvaluation(
          promptId: prompt.id,
          transcriptSimilarity: 0,
          responseMatched: false,
          fluencyPenalty: 1,
          intelligibilityPenalty: 1,
          flags: const <String>['missing_response', 'low_speech_clarity'],
          wordsAccuracy: 0,
          hasResponse: false,
        );
        _advanceWithResult(
          emit,
          state.attempts,
          <SpeakEvaluation>[...state.evaluations, evaluation],
        );
      },
    );
  }

  void _onRetryPressed(SpeechRetryPressed event, Emitter<SpeechTestState> emit) {
    final SpeakPrompt? prompt = state.currentPrompt;
    if (prompt == null) {
      return;
    }
    emit(state.copyWith(
      status: SpeechUiStatus.asking,
      retryUsedPromptIds: <String>{...state.retryUsedPromptIds, prompt.id},
      clearError: true,
    ));
  }

  void _onPromptSkipped(SpeechPromptSkipped event, Emitter<SpeechTestState> emit) {
    final SpeakPrompt? prompt = state.currentPrompt;
    if (prompt == null) {
      return;
    }
    final SpeakEvaluation evaluation = SpeakEvaluation(
      promptId: prompt.id,
      transcriptSimilarity: 0,
      responseMatched: false,
      fluencyPenalty: 1,
      intelligibilityPenalty: 1,
      flags: const <String>['missing_response'],
      wordsAccuracy: 0,
      hasResponse: false,
    );
    _advanceWithResult(emit, state.attempts, <SpeakEvaluation>[...state.evaluations, evaluation]);
  }

  void _onContinue(SpeechContinueRequested event, Emitter<SpeechTestState> emit) {
    emit(state.copyWith(status: state.status));
  }

  void _advanceWithResult(
    Emitter<SpeechTestState> emit,
    List<SpeakAttempt> attempts,
    List<SpeakEvaluation> evaluations,
  ) {
    final int nextIndex = state.currentIndex + 1;
    if (nextIndex >= state.prompts.length) {
      final SpeakResult speakResult = _speakScoringService.buildResult(
        evaluations: evaluations,
        prompts: state.prompts,
      );
      emit(state.copyWith(
        attempts: attempts,
        evaluations: evaluations,
        currentIndex: nextIndex,
        status: SpeechUiStatus.completed,
        assessment: _toSpeechAssessment(speakResult, attempts),
      ));
      return;
    }

    emit(state.copyWith(
      attempts: attempts,
      evaluations: evaluations,
      currentIndex: nextIndex,
      status: SpeechUiStatus.success,
    ));
    emit(state.copyWith(status: SpeechUiStatus.asking));
  }

  SpeakEvaluation _evaluate({
    required SpeakPrompt prompt,
    required SpeakAttempt attempt,
    required UserProfile? profile,
  }) {
    final String transcript = attempt.transcript.trim();
    final double similarity = _personalValidationService.similarity(prompt.expectedAnswer, transcript);
    final bool hasResponse = transcript.isNotEmpty;

    final double wordsAccuracy = _wordsAccuracy(prompt.expectedAnswer, transcript);
    final List<String> flags = <String>[];

    if (wordsAccuracy < 0.6 && prompt.type == SpeakPromptType.phrase) {
      flags.add('low_phrase_accuracy');
    }
    if (attempt.latencyMs > 2500) {
      flags.add('delayed_response');
    }
    if (!hasResponse) {
      flags.add('missing_response');
    }
    if ((attempt.recognitionConfidence ?? 0.5) < 0.5) {
      flags.add('low_speech_clarity');
    }

    bool matched = false;
    if (prompt.type == SpeakPromptType.personalQuestion && prompt.profileFieldKey != null) {
      matched = _personalValidationService.validateByField(
        field: prompt.profileFieldKey!,
        expected: prompt.expectedAnswer,
        recognized: transcript,
      );
      if (!matched && hasResponse) {
        flags.add('profile_answer_mismatch');
      }
    } else if (prompt.type == SpeakPromptType.phrase) {
      matched = similarity >= 0.65;
    }

    final double fluencyPenalty = attempt.latencyMs > 2500 ? 0.7 : (attempt.durationMs > 6000 ? 0.4 : 0.1);
    final double intelligibilityPenalty = 1 - (attempt.recognitionConfidence ?? 0.6);

    return SpeakEvaluation(
      promptId: prompt.id,
      transcriptSimilarity: similarity,
      responseMatched: matched,
      fluencyPenalty: fluencyPenalty.clamp(0, 1).toDouble(),
      intelligibilityPenalty: intelligibilityPenalty.clamp(0, 1).toDouble(),
      flags: flags,
      wordsAccuracy: wordsAccuracy,
      hasResponse: hasResponse,
    );
  }

  SpeechAssessment _toSpeechAssessment(SpeakResult result, List<SpeakAttempt> attempts) {
    final List<String> transcripts = attempts.map((SpeakAttempt e) => e.transcript).toList();
    final int pauseCount = attempts.where((SpeakAttempt e) => e.latencyMs > 1800).length;
    final int totalDurationMs = attempts.fold<int>(0, (int p, SpeakAttempt e) => p + e.durationMs);
    final int words = transcripts.fold<int>(0, (int p, String e) => p + e.split(RegExp(r'\s+')).where((String w) => w.isNotEmpty).length);
    final double wpm = totalDurationMs == 0 ? 0 : words / (totalDurationMs / 60000);
    final double phraseErrorRate = 1 - (100 - result.score.phraseRepetitionScore) / 100;

    return SpeechAssessment(
      wordsPerMinute: wpm,
      pauseCount: pauseCount,
      errorRate: phraseErrorRate.clamp(0, 1).toDouble(),
      score: result.score.finalScore,
      transcript: transcripts.join(' | '),
      speakRiskLabel: result.riskLabel,
      flags: result.flags,
      evaluations: result.evaluations,
      phraseRepetitionScore: result.score.phraseRepetitionScore,
      personalResponseScore: result.score.personalResponseScore,
      fluencyScore: result.score.fluencyScore,
      intelligibilityScore: result.score.intelligibilityScore,
    );
  }

  double _wordsAccuracy(String expected, String transcript) {
    final List<String> expectedWords = expected.toLowerCase().split(RegExp(r'\s+')).where((String w) => w.isNotEmpty).toList();
    final List<String> actualWords = transcript.toLowerCase().split(RegExp(r'\s+')).where((String w) => w.isNotEmpty).toList();
    if (expectedWords.isEmpty) return 0;
    final int matches = expectedWords.where(actualWords.contains).length;
    return (matches / expectedWords.length).clamp(0, 1).toDouble();
  }

  List<SpeakPrompt> _buildPrompts(UserProfile? profile) {
    final List<SpeakPrompt> prompts = <SpeakPrompt>[
      const SpeakPrompt(
        id: 'phrase_1',
        type: SpeakPromptType.phrase,
        visibleText: 'speak_phrase_visible_1',
        expectedAnswer: 'El cielo es azul',
        maxDurationSeconds: 6,
        allowRetry: true,
      ),
      const SpeakPrompt(
        id: 'phrase_2',
        type: SpeakPromptType.phrase,
        visibleText: 'speak_phrase_visible_2',
        expectedAnswer: 'Hoy es un buen día',
        maxDurationSeconds: 6,
        allowRetry: true,
      ),
    ];

    if (profile == null) {
      return prompts;
    }

    if (profile.firstName.trim().isNotEmpty) {
      prompts.add(
        SpeakPrompt(
          id: 'question_first_name',
          type: SpeakPromptType.personalQuestion,
          visibleText: 'speak_question_first_name',
          expectedAnswer: profile.firstName,
          profileFieldKey: SpeakProfileFieldKey.firstName,
          maxDurationSeconds: 6,
          allowRetry: true,
        ),
      );
    }
    if (profile.lastName.trim().isNotEmpty) {
      prompts.add(
        SpeakPrompt(
          id: 'question_last_name',
          type: SpeakPromptType.personalQuestion,
          visibleText: 'speak_question_last_name',
          expectedAnswer: profile.lastName,
          profileFieldKey: SpeakProfileFieldKey.lastName,
          maxDurationSeconds: 6,
          allowRetry: true,
        ),
      );
    }
    if (profile.age != null) {
      prompts.add(
        SpeakPrompt(
          id: 'question_age',
          type: SpeakPromptType.personalQuestion,
          visibleText: 'speak_question_age',
          expectedAnswer: '${profile.age}',
          profileFieldKey: SpeakProfileFieldKey.age,
          maxDurationSeconds: 6,
          allowRetry: true,
        ),
      );
    }

    prompts.add(
      SpeakPrompt(
        id: 'question_birth_year',
        type: SpeakPromptType.personalQuestion,
        visibleText: 'speak_question_birth_year',
        expectedAnswer: '${profile.birthDate.year}',
        profileFieldKey: SpeakProfileFieldKey.birthYear,
        maxDurationSeconds: 6,
        allowRetry: true,
      ),
    );

    return prompts;
  }
}
