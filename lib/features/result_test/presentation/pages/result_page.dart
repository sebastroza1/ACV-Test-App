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
    this.faceSkipped = false,
    this.armSkipped = false,
    this.speechSkipped = false,
  });

  final SpeechAssessment speechAssessment;
  final FaceAssessment faceAssessment;
  final ArmAssessment armAssessment;
  final bool faceSkipped;
  final bool armSkipped;
  final bool speechSkipped;

  @override
  List<Object?> get props => <Object?>[speechAssessment, faceAssessment, armAssessment, faceSkipped, armSkipped, speechSkipped];
}

class ResultPage extends StatefulWidget {
  const ResultPage({required this.payload, super.key});

  static const String routeName = '/result';

  final ResultRoutePayload payload;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  bool _saved = false;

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
            if (_saved) return;
            _saved = true;
            await getIt<FastVisualPreferences>().recordCompleteFastResult(
              moduleRecords: _moduleRecordsFor(),
              finalScore: _overallVisualScore(),
              category: _overallCategoryKey(),
            );
            final CardioNotificationService notifications =
                getIt<CardioNotificationService>();
            await notifications.showFastCompleted();
            if (_overallCategoryKey() != 'result_high') return;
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
                    category: _overallCategoryLabel(l10n),
                    status: _overallVisualStatus(),
                    l10n: l10n,
                  ),
                  const SizedBox(height: 16),
                  _ModuleResultsSection(
                    faceAssessment: widget.payload.faceAssessment,
                    speechAssessment: widget.payload.speechAssessment,
                    armAssessment: widget.payload.armAssessment,
                    faceSkipped: widget.payload.faceSkipped,
                    armSkipped: widget.payload.armSkipped,
                    speechSkipped: widget.payload.speechSkipped,
                    l10n: l10n,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.t('result_recommendation'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.t(_recommendationKey())),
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

  Map<FastModule, FastHistoryRecord> _moduleRecordsFor() {
    return <FastModule, FastHistoryRecord>{
      FastModule.face: FastHistoryRecord(
        module: FastModule.face,
        score: widget.payload.faceSkipped ? 0 : widget.payload.faceAssessment.score,
        createdAt: DateTime.now(),
        visualStatus: widget.payload.faceSkipped ? FastVisualStatus.none : getIt<FastVisualPreferences>().statusForScore(widget.payload.faceAssessment.score),
        internalScore: widget.payload.faceSkipped ? null : widget.payload.faceAssessment.score,
        riskScore: widget.payload.faceSkipped ? 0 : widget.payload.faceAssessment.score,
        qualityStatus: widget.payload.faceSkipped ? 'skipped' : 'completed',
        skipped: widget.payload.faceSkipped,
      ),
      FastModule.arm: FastHistoryRecord(
        module: FastModule.arm,
        score: widget.payload.armSkipped ? 0 : widget.payload.armAssessment.score,
        createdAt: DateTime.now(),
        visualStatus: widget.payload.armSkipped ? FastVisualStatus.none : getIt<FastVisualPreferences>().statusForScore(widget.payload.armAssessment.score),
        internalScore: widget.payload.armSkipped ? null : widget.payload.armAssessment.score,
        riskScore: widget.payload.armSkipped ? 0 : widget.payload.armAssessment.score,
        qualityStatus: widget.payload.armSkipped ? 'skipped' : 'completed',
        skipped: widget.payload.armSkipped,
      ),
      FastModule.speech: FastHistoryRecord(
        module: FastModule.speech,
        score: widget.payload.speechSkipped ? 0 : widget.payload.speechAssessment.fastRiskScore,
        createdAt: DateTime.now(),
        visualStatus: widget.payload.speechSkipped ? FastVisualStatus.none : _visualStatusForSpeech(widget.payload.speechAssessment),
        internalScore: widget.payload.speechSkipped ? null : widget.payload.speechAssessment.score,
        riskScore: widget.payload.speechSkipped ? 0 : widget.payload.speechAssessment.fastRiskScore,
        qualityStatus: widget.payload.speechSkipped ? 'skipped' : widget.payload.speechAssessment.qualityStatus,
        skipped: widget.payload.speechSkipped,
      ),
    };
  }

  FastVisualStatus _visualStatusForSpeech(SpeechAssessment assessment) {
    if (assessment.speakRiskLabel == 'speak_risk_marked') return FastVisualStatus.highRisk;
    if (assessment.speakRiskLabel == 'speak_risk_moderate' || assessment.speakRiskLabel == 'speak_risk_mild') {
      return FastVisualStatus.suspicion;
    }
    return getIt<FastVisualPreferences>().statusForScore(assessment.fastRiskScore);
  }
  bool _hasCompletedModule() => !widget.payload.faceSkipped ||
      !widget.payload.armSkipped ||
      (!widget.payload.speechSkipped && widget.payload.speechAssessment.hasValidAudio);

  double _overallVisualScore() {
    final List<double> scores = <double>[
      if (!widget.payload.faceSkipped) widget.payload.faceAssessment.score,
      if (!widget.payload.armSkipped) widget.payload.armAssessment.score,
      if (!widget.payload.speechSkipped && widget.payload.speechAssessment.hasValidAudio) widget.payload.speechAssessment.fastRiskScore,
    ];
    if (scores.isEmpty) return 0;
    return scores.reduce((double a, double b) => a > b ? a : b).clamp(0, 100).toDouble();
  }

  String _overallCategoryKey() {
    final double score = _overallVisualScore();
    if (score >= 70) return 'result_high';
    if (score >= 40) return 'result_medium';
    return 'result_low';
  }

  FastVisualStatus _overallVisualStatus() {
    if (!_hasCompletedModule()) return FastVisualStatus.none;
    return getIt<FastVisualPreferences>().statusForScore(_overallVisualScore());
  }

  String _overallCategoryLabel(AppLocalizations l10n) {
    if (!_hasCompletedModule()) return l10n.t('home_status_pending');
    return l10n.t(_overallCategoryKey());
  }

  String _recommendationKey() => switch (_overallCategoryKey()) {
        'result_high' => 'recommendation_high',
        'result_medium' => 'recommendation_medium',
        _ => 'recommendation_low',
      };
}

class _OverallResultCard extends StatelessWidget {
  const _OverallResultCard({required this.category, required this.status, required this.l10n});
  final String category;
  final FastVisualStatus status;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      FastVisualStatus.none => Colors.grey,
      FastVisualStatus.healthy => const Color(0xFF238636),
      FastVisualStatus.suspicion => const Color(0xFFE09F00),
      FastVisualStatus.highRisk => const Color(0xFFD32F2F),
    };
    return Card(
      elevation: 0,
      color: color.withValues(alpha: 0.09),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: color.withValues(alpha: 0.4))),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Text(l10n.t('result_overall_status'), style: Theme.of(context).textTheme.titleMedium),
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
    required this.faceSkipped,
    required this.armSkipped,
    required this.speechSkipped,
  });

  final FaceAssessment faceAssessment;
  final SpeechAssessment speechAssessment;
  final ArmAssessment armAssessment;
  final AppLocalizations l10n;
  final bool faceSkipped;
  final bool armSkipped;
  final bool speechSkipped;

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
            _FastModuleVisualRow(
              label: 'Face',
              status: _statusFor(faceAssessment.score, skipped: faceSkipped),
              l10n: l10n,
            ),
            _FastModuleVisualRow(
              label: 'Arm',
              status: _statusFor(armAssessment.score, skipped: armSkipped),
              l10n: l10n,
            ),
            _FastModuleVisualRow(
              label: 'Speech',
              status: _statusFor(
                speechAssessment.fastRiskScore,
                skipped: speechSkipped || !speechAssessment.hasValidAudio,
              ),
              l10n: l10n,
            ),
          ],
        ),
      ),
    );
  }

  FastVisualStatus _statusFor(double score, {required bool skipped}) {
    if (skipped) return FastVisualStatus.none;
    final double value = score.clamp(0, 100).toDouble();
    if (value >= 70) return FastVisualStatus.highRisk;
    if (value >= 40) return FastVisualStatus.suspicion;
    return FastVisualStatus.healthy;
  }
}

class _FastModuleVisualRow extends StatelessWidget {
  const _FastModuleVisualRow({required this.label, required this.status, required this.l10n});

  final String label;
  final FastVisualStatus status;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      FastVisualStatus.none => Colors.grey,
      FastVisualStatus.healthy => const Color(0xFF238636),
      FastVisualStatus.suspicion => const Color(0xFFE09F00),
      FastVisualStatus.highRisk => const Color(0xFFD32F2F),
    };
    final String statusLabel = switch (status) {
      FastVisualStatus.none => l10n.t('home_status_pending'),
      FastVisualStatus.healthy => l10n.t('home_status_healthy'),
      FastVisualStatus.suspicion => l10n.t('home_status_suspicion'),
      FastVisualStatus.highRisk => l10n.t('home_status_high'),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.circle, size: 14, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
          Text(statusLabel, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
