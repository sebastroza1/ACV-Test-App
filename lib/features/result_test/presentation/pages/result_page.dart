import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/presentation/home_screen.dart';
import '../../../../core/utils/fast_test_session_manager.dart';
import '../../../../core/utils/fast_visual_preferences.dart';
import '../../../alert_tests/presentation/automatic_alert_launcher.dart';
import '../../../arm_test/domain/entities/arm_assessment.dart';
import '../../../cardiovascular/data/services/cardio_notification_service.dart';
import '../../../face_test/domain/entities/face_assessment.dart';
import '../../../speech_test/domain/entities/speech_assessment.dart';
import '../bloc/result_test_bloc.dart';

class ResultRoutePayload extends Equatable {
  const ResultRoutePayload({
    required this.speechAssessment,
    required this.faceAssessment,
    required this.armAssessment,
  });

  final SpeechAssessment speechAssessment;
  final FaceAssessment faceAssessment;
  final ArmAssessment armAssessment;

  @override
  List<Object?> get props => <Object?>[speechAssessment, faceAssessment, armAssessment];
}

class ResultPage extends StatelessWidget {
  const ResultPage({required this.payload, super.key});

  static const String routeName = '/result';

  final ResultRoutePayload payload;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFE),
      appBar: AppBar(title: Text(l10n.t('result_title'))),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: BlocConsumer<ResultTestBloc, ResultTestState>(
          listener: (BuildContext context, ResultTestState state) async {
            if (state.status != ResultTestStatus.success || state.assessment == null) {
              return;
            }
            await getIt<FastVisualPreferences>().recordFinalResult(
              finalScore: state.assessment!.finalScore,
              category: state.assessment!.category,
            );
            final CardioNotificationService notifications =
                getIt<CardioNotificationService>();
            await notifications.showFastCompleted();
            if (state.assessment!.category != 'result_high') return;
            await notifications.showFastHighResult();
            await AutomaticAlertLauncher.show(context, reason: l10n.t('alert_reason_high_fast'));
            if (context.mounted) {
              Navigator.of(context).pushNamedAndRemoveUntil(
                HomeScreen.routeName,
                (Route<dynamic> route) => false,
              );
            }
          },
          builder: (BuildContext context, ResultTestState state) {
            final bool invalidated = getIt<FastTestSessionManager>().isInvalidated;
            if (invalidated) return Center(child: Text(l10n.t('result_session_restarted')));
            if (state.status == ResultTestStatus.loading || state.assessment == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _OverallResultCard(
                    probability: state.assessment!.finalScore,
                    category: l10n.t(state.assessment!.category),
                    categoryKey: state.assessment!.category,
                    l10n: l10n,
                  ),
                  const SizedBox(height: 16),
                  _ModuleResultsSection(
                    faceAssessment: payload.faceAssessment,
                    speechAssessment: payload.speechAssessment,
                    armAssessment: payload.armAssessment,
                    l10n: l10n,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.t('result_recommendation'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.t(state.assessment!.recommendationKey)),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil(
                      HomeScreen.routeName,
                      (Route<dynamic> route) => false,
                    ),
                    icon: const Icon(Icons.home_outlined),
                    label: Text(l10n.t('common_back_home')),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OverallResultCard extends StatelessWidget {
  const _OverallResultCard({required this.probability, required this.category, required this.categoryKey, required this.l10n});
  final double probability;
  final String category;
  final String categoryKey;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (categoryKey) {
      'result_high' => const Color(0xFFD32F2F),
      'result_medium' => const Color(0xFFE09F00),
      _ => const Color(0xFF238636),
    };
    return Card(
      elevation: 0,
      color: color.withValues(alpha: 0.09),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: color.withValues(alpha: 0.4))),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Text(l10n.t('result_overall_probability'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('${probability.clamp(0, 100).toStringAsFixed(0)}%', style: Theme.of(context).textTheme.displaySmall?.copyWith(color: color, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('${l10n.t('result_overall_status')}: $category', style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 16)),
        ]),
      ),
    );
  }
}

class _ModuleResultsSection extends StatelessWidget {
  const _ModuleResultsSection({
    required this.faceAssessment,
    required this.speechAssessment,
    required this.armAssessment,
    required this.l10n,
  });

  final FaceAssessment faceAssessment;
  final SpeechAssessment speechAssessment;
  final ArmAssessment armAssessment;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.t('result_modules_title'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            _MetricRow(
              label: l10n.t('result_face_percentage'),
              value: _moduleValue(l10n, faceAssessment.score),
            ),
            _MetricRow(
              label: l10n.t('result_arm_percentage'),
              value: _moduleValue(l10n, armAssessment.score),
            ),
            _MetricRow(
              label: l10n.t('result_speech_percentage'),
              value: speechAssessment.hasValidAudio
                  ? _moduleValue(l10n, speechAssessment.fastRiskScore)
                  : l10n.t('speak_risk_inconclusive'),
            ),
          ],
        ),
      ),
    );
  }
  String _moduleValue(AppLocalizations l10n, double score) {
    final double value = score.clamp(0, 100).toDouble();
    final String label = value >= 70
        ? l10n.t('home_status_high')
        : value >= 40
            ? l10n.t('home_status_suspicion')
            : l10n.t('home_status_healthy');
    return '$label · ${value.toStringAsFixed(0)}%';
  }

}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[Text(label), Text(value)],
      ),
    );
  }
}
