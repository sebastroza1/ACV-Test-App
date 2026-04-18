import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';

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
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: BlocConsumer<SpeechTestBloc, SpeechTestState>(
            listener: (BuildContext context, SpeechTestState state) {
              if (state.status == SpeechUiStatus.error) {
                HapticFeedback.lightImpact();
              }
            },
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
    required this.onSkip,
    required this.l10n,
  });

  final SpeechTestState state;
  final VoidCallback onRecord;
  final VoidCallback onSkip;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final prompt = state.currentPrompt;
    if (prompt == null) {
      return Center(child: Text(l10n.t('generic_error')));
    }

    final bool isRecording = state.status == SpeechUiStatus.recording;
    final bool isProcessing = state.status == SpeechUiStatus.processing;
    final bool isSuccess = state.status == SpeechUiStatus.success;
    final bool isError = state.status == SpeechUiStatus.error;
    final bool isAsking = state.status == SpeechUiStatus.asking;
    final bool canTapMic = isAsking;
    final String liveText = state.liveTranscript;
    final List<String> targetWords = prompt.expectedAnswer.split(RegExp(r'\s+')).where((String word) => word.isNotEmpty).toList();
    final Set<String> spokenWords = liveText
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .split(RegExp(r'\s+'))
        .where((String word) => word.isNotEmpty)
        .toSet();

    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
            ),
            Expanded(
              child: Text(
                l10n.t('speak_title'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(onPressed: onSkip, child: Text(l10n.t('speak_skip'))),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(value: (state.currentIndex + 1) / state.prompts.length, minHeight: 12),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            l10n.t('speak_progress_counter')
                .replaceFirst('{current}', '${state.currentIndex + 1}')
                .replaceFirst('{total}', '${state.prompts.length}'),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Repeat the phrase clearly',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          prompt.expectedAnswer,
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: targetWords.map((String word) {
            final bool isMatched = spokenWords.contains(word.toLowerCase().replaceAll(RegExp(r'[^\w]'), ''));
            return AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isMatched ? Colors.green.withValues(alpha: 0.16) : Colors.grey.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isMatched ? Colors.green : Colors.grey.withValues(alpha: 0.35),
                  width: 1.5,
                ),
              ),
              child: Text(
                word,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: isMatched ? Colors.green.shade700 : Colors.grey.shade700,
                  fontWeight: FontWeight.w700,
                ),
              ),
            );
          }).toList(),
        ),
        const Spacer(),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: isRecording || isProcessing
              ? ListeningMicIndicator(
                  key: const ValueKey<String>('visualizer'),
                  status: state.status,
                  audioLevel: state.currentAudioLevel,
                  size: 260,
                )
              : GestureDetector(
                  key: const ValueKey<String>('mic'),
                  onTap: canTapMic ? onRecord : null,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.mic_rounded, color: Colors.white, size: 48),
                  ),
                ),
        ),
        const SizedBox(height: 18),
        if (isRecording)
          Text(l10n.t('speak_status_recording'), style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
        if (isProcessing)
          Text(l10n.t('speak_status_processing'), style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
        if (isSuccess)
          Text(l10n.t('speak_status_done'), style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
        if (isError) ...<Widget>[
          Text(l10n.t(state.errorMessage ?? 'speak_retry_hint'), style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRecord,
            icon: const Icon(Icons.replay_rounded),
            label: Text(l10n.t('module_retry')),
          ),
        ],
        const SizedBox(height: 16),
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
