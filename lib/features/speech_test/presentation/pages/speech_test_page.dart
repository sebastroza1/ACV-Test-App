import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/locale/locale_cubit.dart';
import '../../../arm_test/presentation/models/arm_route_payload.dart';
import '../../../arm_test/presentation/pages/arm_test_page.dart';
import '../../../face_test/domain/entities/face_assessment.dart';
import '../../domain/entities/speech_assessment.dart';
import '../bloc/speech_test_bloc.dart';
import '../widgets/listening_mic_indicator.dart';

class SpeechRoutePayload {
  const SpeechRoutePayload({this.faceAssessment});

  final FaceAssessment? faceAssessment;
}

class SpeechTestPage extends StatefulWidget {
  const SpeechTestPage({required this.payload, super.key});

  static const String routeName = '/speech';

  final SpeechRoutePayload payload;

  @override
  State<SpeechTestPage> createState() => _SpeechTestPageState();
}

class _SpeechTestPageState extends State<SpeechTestPage> {
  @override
  void initState() {
    super.initState();
    final String localeTag = context.read<LocaleCubit>().localeTag;
    context.read<SpeechTestBloc>().add(SpeechFlowInitialized(localeTag));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('speak_title'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: BlocBuilder<SpeechTestBloc, SpeechTestState>(
            builder: (BuildContext context, SpeechTestState state) {
              if (state.status == SpeechUiStatus.idle) {
                return _IntroView(
                  onStart: () => context.read<SpeechTestBloc>().add(const SpeechFlowStarted()),
                  onSkip: () => _continueToArm(context, _emptyAssessment()),
                );
              }

              if (state.status == SpeechUiStatus.completed && state.assessment != null) {
                return _ResultView(
                  assessment: state.assessment!,
                  onContinue: () => _continueToArm(context, state.assessment!),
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
    );
  }

  SpeechAssessment _emptyAssessment() => const SpeechAssessment(
        wordsPerMinute: 0,
        pauseCount: 0,
        errorRate: 1,
        score: 0,
        transcript: '',
      );

  void _continueToArm(BuildContext context, SpeechAssessment assessment) {
    Navigator.of(context).pushNamed(
      ArmTestPage.routeName,
      arguments: ArmRoutePayload(
        speechAssessment: assessment,
        faceAssessment: widget.payload.faceAssessment ??
            const FaceAssessment(
              predictedLabel: 'inconclusive',
              confidence: 0,
              score: 0,
              controlledFailure: true,
            ),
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
    final prompt = state.currentPrompt;
    if (prompt == null) {
      return Center(child: Text(l10n.t('generic_error')));
    }

    String statusText = l10n.t('speak_status_press');
    if (state.status == SpeechUiStatus.recording) {
      statusText = l10n.t('speak_status_recording');
    } else if (state.status == SpeechUiStatus.processing) {
      statusText = l10n.t('speak_status_processing');
    } else if (state.status == SpeechUiStatus.success) {
      statusText = l10n.t('speak_status_done');
    } else if (state.status == SpeechUiStatus.error) {
      statusText = l10n.t(state.errorMessage ?? 'speak_retry_hint');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LinearProgressIndicator(value: (state.currentIndex + 1) / state.prompts.length),
        const SizedBox(height: 12),
        Text(
          l10n.t('speak_progress_counter').replaceFirst('{current}', '${state.currentIndex + 1}').replaceFirst('{total}', '${state.prompts.length}'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 18),
        Text(l10n.t(prompt.questionPromptKey), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(l10n.t(prompt.visibleText), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 10),
        ListeningMicIndicator(status: state.status, audioLevel: state.currentAudioLevel),
        const SizedBox(height: 8),
        Text(
          statusText,
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: state.status == SpeechUiStatus.processing || state.status == SpeechUiStatus.recording
                ? null
                : onRecord,
            child: Text(l10n.t('speak_record_button')),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: state.retryUsedPromptIds.contains(prompt.id) ? null : onRetry,
            child: Text(l10n.t('module_retry')),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: TextButton(onPressed: onSkip, child: Text(l10n.t('speak_skip'))),
        ),
      ],
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({required this.assessment, required this.onContinue});

  final SpeechAssessment assessment;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(l10n.t('speak_result_title'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Text('${l10n.t('speak_result_score')}: ${assessment.score.toStringAsFixed(0)}', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text('${l10n.t('speak_result_level')}: ${l10n.t(assessment.speakRiskLabel)}'),
        const SizedBox(height: 8),
        Text(l10n.t(assessment.speakSummaryKey)),
        const SizedBox(height: 8),
        Text(l10n.t('speak_result_disclaimer')),
        const SizedBox(height: 16),
        _MetricRow(label: l10n.t('speak_phrase_block'), value: assessment.phraseRepetitionScore.toStringAsFixed(0)),
        _MetricRow(label: l10n.t('speak_personal_block'), value: assessment.personalResponseScore.toStringAsFixed(0)),
        _MetricRow(label: l10n.t('speak_fluency_block'), value: assessment.fluencyScore.toStringAsFixed(0)),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: FilledButton.tonal(onPressed: onContinue, child: Text(l10n.t('module_continue'))),
        ),
      ],
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[Text(label), Text(value)],
      ),
    );
  }
}
