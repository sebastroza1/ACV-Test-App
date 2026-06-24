import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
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
import '../../domain/services/speak_prompt_factory.dart';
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
    this._promptFactory,
  ) : super(const SpeechTestState()) {
    on<SpeechFlowInitialized>(_onInitialized);
    on<SpeechFlowStarted>(_onStarted);
    on<SpeechRecordPressed>(_onRecordPressed);
    on<SpeechRetryPressed>(_onRetryPressed);
    on<SpeechPromptSkipped>(_onPromptSkipped);
    on<SpeechContinueRequested>(_onContinue);
    on<_SpeechAudioLevelUpdated>(_onAudioLevelUpdated);
    on<_SpeechTranscriptUpdated>(_onTranscriptUpdated);
  }

  final RunSpeechTestUseCase _runSpeechTestUseCase;
  final UserProfileRepository _userProfileRepository;
  final PersonalAnswerValidationService _personalValidationService;
  final SpeakScoringService _speakScoringService;
  final SpeakPromptFactory _promptFactory;

  StreamSubscription<double>? _audioLevelSubscription;
  StreamSubscription<String>? _transcriptSubscription;

  Future<void> _onInitialized(SpeechFlowInitialized event, Emitter<SpeechTestState> emit) async {
    final UserProfile? profile = await _userProfileRepository.getProfile();
    final List<SpeakPrompt> prompts = _promptFactory.build(profile: profile, localeTag: event.localeTag);
    emit(
      state.copyWith(
        profile: profile,
        prompts: prompts,
        status: SpeechUiStatus.idle,
        clearError: true,
        localeTag: event.localeTag,
        currentAudioLevel: 0,
        liveTranscript: '',
      ),
    );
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
    final bool isRetry = state.retryUsedPromptIds.contains(prompt.id);

    emit(
      state.copyWith(
        status: SpeechUiStatus.recording,
        clearError: true,
        currentAudioLevel: 0,
        liveTranscript: '',
      ),
    );

    await _audioLevelSubscription?.cancel();
    await _transcriptSubscription?.cancel();

    _audioLevelSubscription = _runSpeechTestUseCase.audioLevel.listen(
      (double level) => add(_SpeechAudioLevelUpdated(level)),
    );
    _transcriptSubscription = _runSpeechTestUseCase.liveTranscript.listen(
      (String transcript) => add(_SpeechTranscriptUpdated(transcript)),
    );

    final AppResult<SpeakAttempt> result = await _runSpeechTestUseCase(
      prompt: prompt,
      wasRetried: isRetry,
      localeTag: state.localeTag,
    );

    await _audioLevelSubscription?.cancel();
    await _transcriptSubscription?.cancel();
    _audioLevelSubscription = null;
    _transcriptSubscription = null;

    emit(state.copyWith(status: SpeechUiStatus.processing, currentAudioLevel: 0));
    await Future<void>.delayed(const Duration(milliseconds: 180));

    if (result is Success<SpeakAttempt>) {
      final SpeakAttempt attempt = result.data;
      final SpeakEvaluation evaluation = _evaluate(prompt: prompt, attempt: attempt);
      final List<SpeakAttempt> attempts = <SpeakAttempt>[...state.attempts, attempt];
      final List<SpeakEvaluation> evaluations = <SpeakEvaluation>[...state.evaluations, evaluation];
      await _advanceWithResult(
        emit,
        attempts,
        evaluations,
        answeredPrompt: prompt,
        latestEvaluation: evaluation,
      );
      return;
    }

    if (!isRetry && prompt.allowRetry) {
      emit(
        state.copyWith(
          status: SpeechUiStatus.error,
          errorMessage: 'speak_retry_hint',
          retryUsedPromptIds: <String>{...state.retryUsedPromptIds, prompt.id},
          currentAudioLevel: 0,
          liveTranscript: '',
        ),
      );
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
    await _advanceWithResult(
      emit,
      state.attempts,
      <SpeakEvaluation>[...state.evaluations, evaluation],
      answeredPrompt: prompt,
      latestEvaluation: evaluation,
    );
  }

  void _onRetryPressed(SpeechRetryPressed event, Emitter<SpeechTestState> emit) {
    final SpeakPrompt? prompt = state.currentPrompt;
    if (prompt == null) {
      return;
    }

    emit(
      state.copyWith(
        status: SpeechUiStatus.asking,
        retryUsedPromptIds: <String>{...state.retryUsedPromptIds, prompt.id},
        clearError: true,
        currentAudioLevel: 0,
        liveTranscript: '',
      ),
    );
  }

  Future<void> _onPromptSkipped(SpeechPromptSkipped event, Emitter<SpeechTestState> emit) async {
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
    await _advanceWithResult(
      emit,
      state.attempts,
      <SpeakEvaluation>[...state.evaluations, evaluation],
      answeredPrompt: prompt,
      latestEvaluation: evaluation,
    );
  }

  void _onContinue(SpeechContinueRequested event, Emitter<SpeechTestState> emit) {
    if (state.status != SpeechUiStatus.success) {
      return;
    }
    emit(state.copyWith(status: SpeechUiStatus.asking, currentAudioLevel: 0, liveTranscript: ''));
  }

  void _onAudioLevelUpdated(_SpeechAudioLevelUpdated event, Emitter<SpeechTestState> emit) {
    if (state.status != SpeechUiStatus.recording) {
      return;
    }

    final double next = event.level.clamp(0, 1).toDouble();
    final double prev = state.currentAudioLevel;
    const double attack = 0.52;
    const double release = 0.18;
    final double smoothed = next >= prev ? (prev + ((next - prev) * attack)) : (prev + ((next - prev) * release));

    emit(state.copyWith(currentAudioLevel: smoothed.clamp(0, 1).toDouble()));
  }

  void _onTranscriptUpdated(_SpeechTranscriptUpdated event, Emitter<SpeechTestState> emit) {
    if (state.status != SpeechUiStatus.recording) {
      return;
    }

    emit(state.copyWith(liveTranscript: event.transcript));
  }

  Future<void> _advanceWithResult(
    Emitter<SpeechTestState> emit,
    List<SpeakAttempt> attempts,
    List<SpeakEvaluation> evaluations, {
    required SpeakPrompt answeredPrompt,
    required SpeakEvaluation latestEvaluation,
  }) async {
    final int nextIndex = state.currentIndex + 1;
    if (nextIndex >= state.prompts.length) {
      final SpeakResult speakResult = _speakScoringService.buildResult(
        evaluations: evaluations,
        prompts: state.prompts,
        attempts: attempts,
        localeTag: state.localeTag,
      );

      emit(
        state.copyWith(
          attempts: attempts,
          evaluations: evaluations,
          currentIndex: nextIndex,
          status: SpeechUiStatus.completed,
          assessment: _toSpeechAssessment(speakResult, attempts),
          currentAudioLevel: 0,
          liveTranscript: '',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        attempts: attempts,
        evaluations: evaluations,
        currentIndex: nextIndex,
        status: SpeechUiStatus.success,
        currentAudioLevel: 0,
        liveTranscript: '',
        lastEvaluatedPromptId: answeredPrompt.id,
        lastResponseMatched: latestEvaluation.responseMatched,
      ),
    );
  }

  SpeakEvaluation _evaluate({
    required SpeakPrompt prompt,
    required SpeakAttempt attempt,
  }) {
    final String transcript = attempt.transcript.trim();
    final double similarity = _personalValidationService.similarity(prompt.expectedAnswer, transcript);
    final bool hasResponse = transcript.isNotEmpty;

    final double wordsAccuracy = _wordsAccuracy(prompt.expectedAnswer, transcript);
    final List<String> flags = <String>[];

    if (wordsAccuracy < 0.6 && prompt.type == SpeakPromptType.phrase) {
      flags.add('low_phrase_accuracy');
    }
    if (attempt.onsetLatencyMs > 5000) {
      flags.add('delayed_response_high');
    } else if (attempt.onsetLatencyMs >= 2000) {
      flags.add('delayed_response_moderate');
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

    final double fluencyPenalty = ((attempt.pauseRatio * 0.7) + (attempt.onsetLatencyMs > 5000 ? 0.3 : 0.12)).clamp(0, 1).toDouble();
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
    final int pauseCount = attempts.fold<int>(0, (int p, SpeakAttempt e) => p + e.pauseCount);
    final double wpm = attempts.isEmpty
        ? 0
        : attempts.fold<double>(0, (double p, SpeakAttempt e) => p + e.speechRateWpm) / attempts.length;
    final List<double> articulationRates = attempts.map((SpeakAttempt e) => e.articulationRateWpm).whereType<double>().toList();
    final double? articulationRateWpm = articulationRates.isEmpty
        ? null
        : articulationRates.fold<double>(0, (double p, double e) => p + e) / articulationRates.length;
    final int firstSpeechFrame = attempts.isEmpty ? -1 : attempts.map((SpeakAttempt e) => e.firstSpeechFrame).reduce((int a, int b) => a < b ? a : b);
    final int lastSpeechFrame = attempts.isEmpty ? -1 : attempts.map((SpeakAttempt e) => e.lastSpeechFrame).reduce((int a, int b) => a > b ? a : b);
    final int speechWindowDurationMs = attempts.fold<int>(0, (int p, SpeakAttempt e) => p + e.speechWindowDurationMs);
    final int voicedDurationMs = attempts.fold<int>(0, (int p, SpeakAttempt e) => p + e.speechDurationMs);
    final int totalDurationMs = attempts.fold<int>(0, (int p, SpeakAttempt e) => p + e.totalDurationMs);
    final double phraseErrorRate = 1 - (100 - result.score.phraseRepetitionScore) / 100;

    return SpeechAssessment(
      wordsPerMinute: wpm,
      pauseCount: pauseCount,
      errorRate: phraseErrorRate.clamp(0, 1).toDouble(),
      score: result.score.finalScore,
      transcript: transcripts.join(' | '),
      speakRiskLabel: result.riskLabel,
      speakSummaryKey: result.summary,
      flags: result.flags,
      evaluations: result.evaluations,
      phraseRepetitionScore: result.score.phraseRepetitionScore,
      personalResponseScore: result.score.personalResponseScore,
      fluencyScore: result.score.fluencyScore,
      intelligibilityScore: result.score.intelligibilityScore,
      onsetLatencyMs: result.model.onsetLatencyMs,
      meanPauseMs: result.model.meanPauseMs,
      maxPauseMs: result.model.maxPauseMs,
      pauseRatio: result.model.pauseRatio,
      wordsAccuracy: result.model.wordsAccuracy,
      normalizedEditSimilarity: result.model.normalizedEditSimilarity,
      recognitionConfidence: result.model.recognitionConfidence,
      qualityStatus: result.model.qualityStatus.name,
      qualityFlags: result.model.qualityFlags,
      localeTag: result.model.localeTag,
      articulationRateWpm: articulationRateWpm,
      firstSpeechFrame: firstSpeechFrame,
      lastSpeechFrame: lastSpeechFrame,
      speechWindowDurationMs: speechWindowDurationMs,
      voicedDurationMs: voicedDurationMs,
      totalDurationMs: totalDurationMs,
    );
  }

  double _wordsAccuracy(String expected, String transcript) {
    final List<String> expectedWords = expected.toLowerCase().split(RegExp(r'\s+')).where((String w) => w.isNotEmpty).toList();
    final List<String> actualWords = transcript.toLowerCase().split(RegExp(r'\s+')).where((String w) => w.isNotEmpty).toList();
    if (expectedWords.isEmpty) return 0;
    final int matches = expectedWords.where(actualWords.contains).length;
    return (matches / expectedWords.length).clamp(0, 1).toDouble();
  }

  Future<void> cleanupForExit() async {
    await _runSpeechTestUseCase.cancelActiveCapture();
    if (_audioLevelSubscription != null || _transcriptSubscription != null) {
      // resources were active
      debugPrint('stream_cancelled module=speech');
    }
    await _audioLevelSubscription?.cancel();
    await _transcriptSubscription?.cancel();
    _audioLevelSubscription = null;
    _transcriptSubscription = null;
    debugPrint('mic_cancelled module=speech');
  }

  @override
  Future<void> close() async {
    await cleanupForExit();
    return super.close();
  }
}
