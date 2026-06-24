import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/presentation/home_screen.dart';
import '../../../../core/utils/fast_test_session_manager.dart';
import '../../../../core/utils/fast_visual_preferences.dart';
import '../../../../core/locale/locale_cubit.dart';
import '../../../arm_test/domain/entities/arm_assessment.dart';
import '../../../result_test/presentation/pages/result_page.dart';
import '../../../face_test/domain/entities/face_assessment.dart';
import '../../domain/entities/speak_prompt.dart';
import '../../domain/entities/speech_assessment.dart';
import '../bloc/speech_test_bloc.dart';
import '../widgets/phrase_highlight_view.dart';
import '../widgets/recording_visualizer.dart';
import '../widgets/speak_action_header.dart';
import '../widgets/speak_record_button.dart';

@visibleForTesting
bool isInconclusiveSpeechResult(SpeechAssessment assessment) {
  return assessment.qualityStatus == 'failed' ||
      assessment.speakRiskLabel == 'speak_risk_inconclusive' ||
      !assessment.hasValidAudio;
}

String speechResultPrimaryActionKey(SpeechAssessment assessment) {
  return isInconclusiveSpeechResult(assessment) ? 'speak_result_retry_button' : 'module_continue';
}

@visibleForTesting
bool shouldRecordSpeechVisualState(
  SpeechAssessment assessment, {
  required bool recordVisualState,
}) {
  return recordVisualState && assessment.hasValidAudio;
}

@visibleForTesting
SpeechAssessment inconclusiveSpeechAssessment() => const SpeechAssessment(
      wordsPerMinute: 0,
      pauseCount: 0,
      errorRate: 1,
      score: 0,
      transcript: '',
      speakRiskLabel: 'speak_risk_inconclusive',
      speakSummaryKey: 'speak_summary_quality_retry',
      qualityFlags: <String>['speech_empty'],
    );

class SpeechRoutePayload {
  const SpeechRoutePayload({
    this.faceAssessment,
    this.armAssessment,
    this.mode = FastFlowMode.complete,
    this.faceSkipped = false,
    this.armSkipped = false,
  });

  final FaceAssessment? faceAssessment;
  final ArmAssessment? armAssessment;
  final FastFlowMode mode;
  final bool faceSkipped;
  final bool armSkipped;
}

class SpeechTestPage extends StatefulWidget {
  const SpeechTestPage({required this.payload, super.key});

  static const String routeName = '/speech';

  final SpeechRoutePayload payload;

  @override
  State<SpeechTestPage> createState() => _SpeechTestPageState();
}

class _SpeechTestPageState extends State<SpeechTestPage> {
  final AudioPlayer _uiSfxPlayer = AudioPlayer(playerId: 'speak_ui_sfx');
  final Uint8List _successTone = _buildToneWavBytes(frequencies: <double>[880], durationMs: 130);
  final Uint8List _failureTone = _buildToneWavBytes(frequencies: <double>[620, 440], durationMs: 190);
  Timer? _autoAdvanceTimer;
  String? _lastHandledSuccessPromptId;
  bool _isHandlingBack = false;

  @override
  void initState() {
    super.initState();
    _uiSfxPlayer.setReleaseMode(ReleaseMode.stop);
    final String localeTag = context.read<LocaleCubit>().localeTag;
    context.read<SpeechTestBloc>().add(SpeechFlowInitialized(localeTag));
  }

  @override
  void dispose() {
    _autoAdvanceTimer?.cancel();
    _uiSfxPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop || _isHandlingBack) return;
        _isHandlingBack = true;
        await _handleBackNavigation();
      },
      child: Scaffold(
      appBar: AppBar(title: Text(l10n.t('speak_title'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: BlocConsumer<SpeechTestBloc, SpeechTestState>(
            listenWhen: (SpeechTestState previous, SpeechTestState current) {
              return previous.status != current.status || previous.lastEvaluatedPromptId != current.lastEvaluatedPromptId;
            },
            listener: (BuildContext context, SpeechTestState state) {
              _handleSuccessUiEffects(state);
            },
            builder: (BuildContext context, SpeechTestState state) {
              if (state.status == SpeechUiStatus.idle) {
                return _IntroView(
                  onStart: () => context.read<SpeechTestBloc>().add(const SpeechFlowStarted()),
                  onSkip: () => _finishSpeech(context, _emptyAssessment(), recordVisualState: false),
                );
              }

              if (state.status == SpeechUiStatus.completed && state.assessment != null) {
                return _ResultView(
                  assessment: state.assessment!,
                  onContinue: () => _finishSpeech(context, state.assessment!),
                  onRetry: () {
                    context.read<SpeechTestBloc>()
                      ..add(SpeechFlowInitialized(state.localeTag))
                      ..add(const SpeechFlowStarted());
                  },
                );
              }

              return _PromptView(
                state: state,
                onRecord: () => context.read<SpeechTestBloc>().add(const SpeechRecordPressed()),
                onRetry: () => context.read<SpeechTestBloc>().add(const SpeechRetryPressed()),
                onSkip: () => context.read<SpeechTestBloc>().add(const SpeechPromptSkipped()),
                l10n: l10n,
              );
            },
          ),
        ),
      ),
      ),
    );
  }

  Future<void> _handleBackNavigation() async {
    debugPrint('back_navigation_detected module=speech');
    debugPrint('module_reset_start module=speech');
    if (widget.payload.mode == FastFlowMode.complete) {
      final bool exit = await _confirmExitFastFlow();
      if (!exit) {
        _isHandlingBack = false;
        return;
      }
    }
    getIt<FastTestSessionManager>().invalidateSession(module: 'speech');
    await context.read<SpeechTestBloc>().cleanupForExit();
    _autoAdvanceTimer?.cancel();
    _lastHandledSuccessPromptId = null;
    if (!mounted) return;
    debugPrint('module_reset_done module=speech');
    if (widget.payload.mode == FastFlowMode.complete) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        HomeScreen.routeName,
        (Route<dynamic> route) => false,
      );
      return;
    }
    Navigator.of(context).pop();
  }

  Future<bool> _confirmExitFastFlow() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('¿Deseas salir de la prueba?'),
        content: const Text('Se perderá el progreso actual.'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Salir')),
        ],
      ),
    );
    return confirmed ?? false;
  }

  void _handleSuccessUiEffects(SpeechTestState state) {
    if (state.status != SpeechUiStatus.success) {
      return;
    }

    final String? promptId = state.lastEvaluatedPromptId;
    final bool? matched = state.lastResponseMatched;
    if (promptId == null || matched == null || promptId == _lastHandledSuccessPromptId) {
      return;
    }

    SpeakPrompt? prompt;
    for (final SpeakPrompt candidate in state.prompts) {
      if (candidate.id == promptId) {
        prompt = candidate;
        break;
      }
    }
    if (prompt == null) {
      return;
    }

    _lastHandledSuccessPromptId = promptId;

    final bool isPersonalPrompt = prompt.type == SpeakPromptType.personalQuestion;
    if (isPersonalPrompt) {
      _playResultSound(matched);
    }

    final Duration wait = isPersonalPrompt ? const Duration(seconds: 1) : const Duration(milliseconds: 260);

    _autoAdvanceTimer?.cancel();
    _autoAdvanceTimer = Timer(wait, () {
      if (!mounted) {
        return;
      }
      context.read<SpeechTestBloc>().add(const SpeechContinueRequested());
    });
  }

  Future<void> _playResultSound(bool matched) async {
    try {
      await _uiSfxPlayer.stop();
      final Uint8List payload = matched ? _successTone : _failureTone;
      await _uiSfxPlayer.play(BytesSource(payload), volume: 0.7);
    } catch (error) {
      debugPrint('Speak SFX playback failed: $error');
    }
  }

  static Uint8List _buildToneWavBytes({
    required List<double> frequencies,
    required int durationMs,
  }) {
    const int sampleRate = 44100;
    const int channels = 1;
    const int bytesPerSample = 2;

    final int totalSamples = (sampleRate * (durationMs / 1000)).round();
    final int dataSize = totalSamples * channels * bytesPerSample;
    final ByteData wav = ByteData(44 + dataSize);

    void putString(int offset, String value) {
      for (int i = 0; i < value.length; i++) {
        wav.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    putString(0, 'RIFF');
    wav.setUint32(4, 36 + dataSize, Endian.little);
    putString(8, 'WAVE');
    putString(12, 'fmt ');
    wav.setUint32(16, 16, Endian.little);
    wav.setUint16(20, 1, Endian.little);
    wav.setUint16(22, channels, Endian.little);
    wav.setUint32(24, sampleRate, Endian.little);
    wav.setUint32(28, sampleRate * channels * bytesPerSample, Endian.little);
    wav.setUint16(32, channels * bytesPerSample, Endian.little);
    wav.setUint16(34, 16, Endian.little);
    putString(36, 'data');
    wav.setUint32(40, dataSize, Endian.little);

    final int splitPoint = frequencies.length > 1 ? (totalSamples / frequencies.length).floor() : totalSamples;
    for (int i = 0; i < totalSamples; i++) {
      final double t = i / sampleRate;
      final int band = frequencies.length == 1 ? 0 : (i ~/ splitPoint).clamp(0, frequencies.length - 1);
      final double freq = frequencies[band];
      final double attack = (i / (sampleRate * 0.012)).clamp(0, 1);
      final double release = ((totalSamples - i) / (sampleRate * 0.04)).clamp(0, 1);
      final double envelope = math.min(attack, release);
      final double sample = math.sin(2 * math.pi * freq * t) * envelope * 0.28;
      wav.setInt16(44 + (i * 2), (sample * 32767).round(), Endian.little);
    }

    return wav.buffer.asUint8List();
  }

  SpeechAssessment _emptyAssessment() => inconclusiveSpeechAssessment();

  FastVisualStatus _visualStatusForSpeech(SpeechAssessment assessment) {
    if (assessment.speakRiskLabel == 'speak_risk_marked') return FastVisualStatus.highRisk;
    if (assessment.speakRiskLabel == 'speak_risk_moderate' || assessment.speakRiskLabel == 'speak_risk_mild') {
      return FastVisualStatus.suspicion;
    }
    return getIt<FastVisualPreferences>().statusForScore(assessment.fastRiskScore);
  }

  Future<void> _finishSpeech(BuildContext context, SpeechAssessment assessment, {bool recordVisualState = true}) async {
    if (widget.payload.mode == FastFlowMode.standalone && shouldRecordSpeechVisualState(assessment, recordVisualState: recordVisualState)) {
      await getIt<FastVisualPreferences>().recordScore(
        FastModule.speech,
        assessment.fastRiskScore,
        visualStatus: _visualStatusForSpeech(assessment),
        internalScore: assessment.score,
        riskScore: assessment.fastRiskScore,
        qualityStatus: assessment.qualityStatus,
        metadataJson: <String, dynamic>{
          'wordsPerMinute': assessment.wordsPerMinute,
          'pauseCount': assessment.pauseCount,
          'errorRate': assessment.errorRate,
          'qualityStatus': assessment.qualityStatus,
          'speakRiskLabel': assessment.speakRiskLabel,
        },
      );
    }
    if (!mounted) return;
    if (widget.payload.mode == FastFlowMode.standalone) {
      Navigator.of(context).pop();
      return;
    }
    if (!assessment.hasValidAudio && recordVisualState) {
      context.read<SpeechTestBloc>()
        ..add(SpeechFlowInitialized(context.read<LocaleCubit>().localeTag))
        ..add(const SpeechFlowStarted());
      return;
    }
    final FaceAssessment? face = widget.payload.faceAssessment;
    final ArmAssessment? arm = widget.payload.armAssessment;
    if (face == null || arm == null) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushNamed(
      ResultPage.routeName,
      arguments: ResultRoutePayload(
        speechAssessment: assessment,
        faceAssessment: face,
        armAssessment: arm,
        faceSkipped: widget.payload.faceSkipped,
        armSkipped: widget.payload.armSkipped,
        speechSkipped: !recordVisualState,
      ),
    );
  }
}

class _IntroView extends StatelessWidget {
  const _IntroView({required this.onStart, required this.onSkip});

  final VoidCallback onStart;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(l10n.t('speak_intro_title'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Text(l10n.t('speak_intro_subtitle'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        Text(l10n.t('speak_disclaimer')),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: FilledButton(onPressed: onStart, child: Text(l10n.t('speak_start'))),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(onPressed: onSkip, child: Text(l10n.t('speak_skip'))),
        ),
      ],
    );
  }
}

class _PromptView extends StatelessWidget {
  const _PromptView({
    required this.state,
    required this.onRecord,
    required this.onRetry,
    required this.onSkip,
    required this.l10n,
  });

  final SpeechTestState state;
  final VoidCallback onRecord;
  final VoidCallback onRetry;
  final VoidCallback onSkip;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final SpeakPrompt? prompt = state.currentPrompt;
    if (prompt == null) {
      return Center(child: Text(l10n.t('generic_error')));
    }

    final bool isPhrasePrompt = prompt.type == SpeakPromptType.phrase;
    final bool isRecording = state.status == SpeechUiStatus.recording;
    final bool isProcessing = state.status == SpeechUiStatus.processing;
    final bool isError = state.status == SpeechUiStatus.error;
    final bool isSuccess = state.status == SpeechUiStatus.success;

    final _PersonalPromptResult? personalResult = _buildPersonalResult();

    String? statusText;
    if (isRecording) {
      statusText = l10n.t('speak_status_recording');
    } else if (isProcessing) {
      statusText = l10n.t('speak_status_processing');
    } else if (isError) {
      statusText = l10n.t(state.errorMessage ?? 'speak_retry_hint');
    } else if (isSuccess && isPhrasePrompt) {
      statusText = l10n.t('speak_status_done');
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SpeakActionHeader(
                  progressText: l10n
                      .t('speak_progress_counter')
                      .replaceFirst('{current}', '${state.currentIndex + 1}')
                      .replaceFirst('{total}', '${state.prompts.length}'),
                  progressValue: (state.currentIndex + 1) / state.prompts.length,
                  onSkip: onSkip,
                  skipText: l10n.t('speak_skip'),
                ),
                const SizedBox(height: 22),
                Text(
                  l10n.t(prompt.questionPromptKey),
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                if (isPhrasePrompt)
                  PhraseHighlightView(
                    targetText: l10n.t(prompt.visibleText),
                    spokenText: state.liveTranscript,
                  )
                else
                  Text(
                    l10n.t(prompt.visibleText),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 28),
                Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: isRecording
                        ? RecordingVisualizer(
                            key: const ValueKey<String>('recording_visualizer'),
                            level: state.currentAudioLevel,
                          )
                        : isProcessing
                            ? const SizedBox(
                                key: ValueKey<String>('processing_indicator'),
                                height: 188,
                                child: Center(child: CircularProgressIndicator()),
                              )
                            : isSuccess
                                ? Icon(
                                    Icons.check_circle_rounded,
                                    key: const ValueKey<String>('success_icon'),
                                    size: 76,
                                    color: Theme.of(context).colorScheme.primary,
                                  )
                                : SpeakRecordButton(
                                    key: const ValueKey<String>('record_button'),
                                    onTap: onRecord,
                                  ),
                  ),
                ),
                const SizedBox(height: 14),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: statusText == null
                      ? const SizedBox.shrink()
                      : Text(
                          statusText,
                          style: Theme.of(context).textTheme.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                ),
                const SizedBox(height: 20),
                if (isSuccess && personalResult != null)
                  _PersonalResultCard(result: personalResult)
                else if (isError)
                  Center(
                    child: OutlinedButton.icon(
                      onPressed: state.retryUsedPromptIds.contains(prompt.id) ? null : onRetry,
                      icon: const Icon(Icons.replay_rounded),
                      label: Text(l10n.t('module_retry')),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  _PersonalPromptResult? _buildPersonalResult() {
    if (state.status != SpeechUiStatus.success) {
      return null;
    }
    final String? promptId = state.lastEvaluatedPromptId;
    final bool? matched = state.lastResponseMatched;
    if (promptId == null || matched == null) {
      return null;
    }

    SpeakPrompt? evaluatedPrompt;
    for (final SpeakPrompt candidate in state.prompts) {
      if (candidate.id == promptId) {
        evaluatedPrompt = candidate;
        break;
      }
    }

    if (evaluatedPrompt == null || evaluatedPrompt.type == SpeakPromptType.phrase) {
      return null;
    }

    return _PersonalPromptResult(
      label: l10n.t(evaluatedPrompt.questionPromptKey),
      expected: l10n.t(evaluatedPrompt.visibleText),
      isCorrect: matched,
    );
  }
}

class _PersonalPromptResult {
  const _PersonalPromptResult({required this.label, required this.expected, required this.isCorrect});

  final String label;
  final String expected;
  final bool isCorrect;
}

class _PersonalResultCard extends StatelessWidget {
  const _PersonalResultCard({required this.result});

  final _PersonalPromptResult result;

  @override
  Widget build(BuildContext context) {
    final Color successColor = const Color(0xFF58CC02);
    final Color errorColor = Theme.of(context).colorScheme.error;
    final Color statusColor = result.isCorrect ? successColor : errorColor;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: statusColor.withValues(alpha: 0.1),
        border: Border.all(color: statusColor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(result.label, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            result.expected,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context).t(result.isCorrect ? 'speak_answer_correct' : 'speak_answer_incorrect'),
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: statusColor,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({required this.assessment, required this.onContinue, required this.onRetry});

  final SpeechAssessment assessment;
  final VoidCallback onContinue;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final _ResultBandPresentation band = _bandPresentation(context, l10n, assessment.speakRiskLabel);
    final bool isInconclusive = isInconclusiveSpeechResult(assessment);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
        Text(l10n.t('speak_result_title'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        _ResultBandCard(band: band),
        const SizedBox(height: 14),
        Text(
          '${l10n.t('speak_result_score')}: ${isInconclusive ? l10n.t('speak_result_score_unavailable') : assessment.score.toStringAsFixed(0)}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text('${l10n.t('speak_result_level')}: ${l10n.t(assessment.speakRiskLabel)}', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(l10n.t(assessment.speakSummaryKey), style: Theme.of(context).textTheme.bodyLarge),
        if (assessment.qualityStatus == 'degraded') ...<Widget>[
          const SizedBox(height: 8),
          Text(l10n.t('speak_quality_degraded_note'), style: Theme.of(context).textTheme.bodyMedium),
        ],
        if (!isInconclusive && (assessment.flags.contains('fluency_observation') || assessment.fluencyScore <= 79)) ...<Widget>[
          const SizedBox(height: 8),
          Text(l10n.t('speak_fluency_observation_note'), style: Theme.of(context).textTheme.bodyMedium),
        ],
        const SizedBox(height: 8),
        Text(
          l10n.t('speak_result_disclaimer'),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Text(l10n.t('speak_result_subscores_title'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        Opacity(
          opacity: isInconclusive ? 0.55 : 1,
          child: Container(
            width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.8)),
          ),
            child: Column(
              children: <Widget>[
                _MetricRow(label: l10n.t('speak_phrase_block'), value: assessment.phraseRepetitionScore.toStringAsFixed(0)),
                _MetricRow(label: l10n.t('speak_personal_block'), value: assessment.personalResponseScore.toStringAsFixed(0)),
                _MetricRow(label: l10n.t('speak_fluency_block'), value: assessment.fluencyScore.toStringAsFixed(0), isLast: true),
              ],
            ),
          ),
        ),
        if (kDebugMode) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            'debug quality=${assessment.qualityStatus} valid=${assessment.hasValidAudio} inconclusive=${isInconclusiveSpeechResult(assessment)} flags=${assessment.qualityFlags.join(',')} onset=${assessment.onsetLatencyMs}ms pauses=${assessment.pauseCount} meanPause=${assessment.meanPauseMs.toStringAsFixed(0)} maxPause=${assessment.maxPauseMs} pauseRatio=${assessment.pauseRatio.toStringAsFixed(2)} speechRate=${assessment.wordsPerMinute.toStringAsFixed(0)} articulation=${assessment.articulationRateWpm?.toStringAsFixed(0) ?? "na"} firstFrame=${assessment.firstSpeechFrame} lastFrame=${assessment.lastSpeechFrame} speechWindowMs=${assessment.speechWindowDurationMs} voicedMs=${assessment.voicedDurationMs} totalMs=${assessment.totalDurationMs}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton.tonal(
            onPressed: isInconclusive ? onRetry : onContinue,
            child: Text(l10n.t(speechResultPrimaryActionKey(assessment))),
          ),
        ),
        ],
      ),
    );
  }

  _ResultBandPresentation _bandPresentation(BuildContext context, AppLocalizations l10n, String riskKey) {
    if (riskKey == 'speak_risk_inconclusive') {
      return _ResultBandPresentation(
        color: const Color(0xFFB26A00),
        icon: Icons.replay_rounded,
        title: l10n.t('speak_risk_inconclusive'),
        subtitle: l10n.t('speak_summary_quality_retry'),
      );
    }
    if (riskKey == 'speak_risk_marked') {
      return _ResultBandPresentation(
        color: Theme.of(context).colorScheme.error,
        icon: Icons.warning_rounded,
        title: l10n.t('speak_result_band_marked_title'),
        subtitle: l10n.t('speak_result_band_marked_subtitle'),
      );
    }
    if (riskKey == 'speak_risk_mild') {
      return _ResultBandPresentation(
        color: const Color(0xFFB26A00),
        icon: Icons.visibility_rounded,
        title: l10n.t('speak_result_band_mild_title'),
        subtitle: l10n.t('speak_result_band_mild_subtitle'),
      );
    }
    if (riskKey == 'speak_risk_moderate') {
      return _ResultBandPresentation(
        color: const Color(0xFFB26A00),
        icon: Icons.visibility_rounded,
        title: l10n.t('speak_result_band_moderate_title'),
        subtitle: l10n.t('speak_result_band_moderate_subtitle'),
      );
    }

    return _ResultBandPresentation(
      color: const Color(0xFF2E7D32),
      icon: Icons.check_circle_rounded,
      title: l10n.t('speak_result_band_low_title'),
      subtitle: l10n.t('speak_result_band_low_subtitle'),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value, this.isLast = false});

  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
              const SizedBox(width: 12),
              Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
          if (!isLast) ...<Widget>[
            const SizedBox(height: 10),
            Divider(height: 1, color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.7)),
          ],
        ],
      ),
    );
  }
}

class _ResultBandPresentation {
  const _ResultBandPresentation({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
}

class _ResultBandCard extends StatelessWidget {
  const _ResultBandCard({required this.band});

  final _ResultBandPresentation band;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: band.color.withValues(alpha: 0.12),
        border: Border.all(color: band.color.withValues(alpha: 0.45), width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(band.icon, color: band.color, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  band.title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: band.color,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  band.subtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
