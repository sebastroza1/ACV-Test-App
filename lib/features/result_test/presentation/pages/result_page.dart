import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/presentation/home_screen.dart';
import '../../../../core/utils/fast_visual_preferences.dart';
import '../../../alert_tests/presentation/automatic_alert_launcher.dart';
import '../../../arm_test/domain/entities/arm_assessment.dart';
import '../../../cardiovascular/data/services/cardio_notification_service.dart';
import '../../../face_test/domain/entities/face_assessment.dart';
import '../../../speech_test/domain/entities/speech_assessment.dart';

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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _saveFastResultOnce());
  }

  Future<void> _saveFastResultOnce() async {
    if (_saved) return;
    _saved = true;
    await getIt<FastVisualPreferences>().recordCompleteFastResult(
      moduleRecords: _moduleRecordsFor(),
      finalScore: _overallVisualScore(),
      category: _overallCategoryKey(),
    );
    final CardioNotificationService notifications = getIt<CardioNotificationService>();
    await notifications.showFastCompleted();
    if (_overallCategoryKey() != 'result_high' || !mounted) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    await notifications.showFastHighResult();
    await AutomaticAlertLauncher.show(context, reason: l10n.t('alert_reason_high_fast'));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFE),
      appBar: AppBar(title: Text(l10n.t('result_title'))),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: SingleChildScrollView(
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
                armAssessment: widget.payload.armAssessment,
                faceSkipped: widget.payload.faceSkipped,
                armSkipped: widget.payload.armSkipped,
                speechSkipped: _isSpeechSkippedOrNoData,
                speechNoData: !widget.payload.speechSkipped && !widget.payload.speechAssessment.hasValidAudio,
                speechScore: _speechVisualScore,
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
        score: _speechVisualScore,
        createdAt: DateTime.now(),
        visualStatus: _isSpeechSkippedOrNoData ? FastVisualStatus.none : _visualStatusForSpeech(widget.payload.speechAssessment),
        internalScore: _isSpeechSkippedOrNoData ? null : widget.payload.speechAssessment.score,
        riskScore: _speechVisualScore,
        qualityStatus: _isSpeechSkippedOrNoData ? 'skipped' : widget.payload.speechAssessment.qualityStatus,
        skipped: _isSpeechSkippedOrNoData,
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
  bool get _isSpeechSkippedOrNoData => widget.payload.speechSkipped || !widget.payload.speechAssessment.hasValidAudio;

  double get _speechVisualScore => _isSpeechSkippedOrNoData ? 0 : widget.payload.speechAssessment.fastRiskScore;

  bool _hasCompletedModule() => !widget.payload.faceSkipped || !widget.payload.armSkipped || !_isSpeechSkippedOrNoData;

  double _overallVisualScore() {
    final List<double> scores = <double>[
      if (!widget.payload.faceSkipped) widget.payload.faceAssessment.score,
      if (!widget.payload.armSkipped) widget.payload.armAssessment.score,
      if (!_isSpeechSkippedOrNoData) _speechVisualScore,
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
    required this.armAssessment,
    required this.l10n,
    required this.faceSkipped,
    required this.armSkipped,
    required this.speechSkipped,
    required this.speechNoData,
    required this.speechScore,
  });

  final FaceAssessment faceAssessment;
  final ArmAssessment armAssessment;
  final AppLocalizations l10n;
  final bool faceSkipped;
  final bool armSkipped;
  final bool speechSkipped;
  final bool speechNoData;
  final double speechScore;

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
              status: _statusFor(speechScore, skipped: speechSkipped),
              neutralLabelKey: speechNoData ? 'speech_status_no_data' : 'speech_status_skipped',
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
  const _FastModuleVisualRow({required this.label, required this.status, required this.l10n, this.neutralLabelKey});

  final String label;
  final FastVisualStatus status;
  final AppLocalizations l10n;
  final String? neutralLabelKey;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      FastVisualStatus.none => Colors.grey,
      FastVisualStatus.healthy => const Color(0xFF238636),
      FastVisualStatus.suspicion => const Color(0xFFE09F00),
      FastVisualStatus.highRisk => const Color(0xFFD32F2F),
    };
    final String statusLabel = switch (status) {
      FastVisualStatus.none => l10n.t(neutralLabelKey ?? 'home_status_pending'),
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
