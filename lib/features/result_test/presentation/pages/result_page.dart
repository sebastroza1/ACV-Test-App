import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/presentation/home_screen.dart';
import '../../../../core/utils/fast_test_session_manager.dart';
import '../../../../core/utils/fast_visual_preferences.dart';
import '../../../alert_tests/presentation/automatic_alert_launcher.dart';
import '../../../arm_test/domain/entities/arm_assessment.dart';
import '../../../alert_tests/domain/alert_test_models.dart';
import '../../../cardiovascular/domain/entities/cardio_models.dart';
import '../../../cardiovascular/domain/repositories/cardio_repository.dart';
import '../../../cardiovascular/data/services/cardio_notification_service.dart';
import '../../../face_test/domain/entities/face_assessment.dart';
import '../../../speech_test/domain/entities/speech_assessment.dart';
import '../../../user_profile/domain/entities/user_profile.dart';
import '../../../user_profile/domain/repositories/user_profile_repository.dart';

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
  bool _alertHandled = false;
  CardioMeasurement? _latestCardio;
  UserProfile? _profile;
  String? _alertStatusMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _saveFastResultOnce());
  }

  Future<void> _saveFastResultOnce() async {
    if (_saved) return;
    _saved = true;
    _latestCardio = _loadLatestCardio();
    _profile = await getIt<UserProfileRepository>().getProfile();
    final String sessionId = 'fast_${getIt<FastTestSessionManager>().sessionVersion}_${DateTime.now().microsecondsSinceEpoch}';
    final int alertCount = _fastAlertCount();
    final List<String> alteredModules = _alteredModules();
    final List<String> omittedModules = _omittedModules();
    await getIt<FastVisualPreferences>().recordCompleteFastResult(
      moduleRecords: _moduleRecordsFor(sessionId),
      finalScore: _overallVisualScore(),
      category: _overallCategoryKey(),
      fastAlertCount: alertCount,
      alteredModules: alteredModules,
      alertAction: _initialAlertAction(alertCount),
      hasCardioContext: _latestCardio != null,
      omittedModules: omittedModules,
      sessionId: sessionId,
    );
    final CardioNotificationService notifications = getIt<CardioNotificationService>();
    await notifications.showFastCompleted();
    if (!mounted) return;
    setState(() {});
    await _handleFastAlertPolicy(alertCount);
  }

  CardioMeasurement? _loadLatestCardio() {
    final List<CardioMeasurement> history = getIt<CardioRepository>().loadHistory(limit: 1);
    return history.isEmpty ? null : history.first;
  }

  String _initialAlertAction(int alertCount) {
    if (alertCount == 0) return 'not_sent_no_fast_alerts';
    if (alertCount == 3) return 'automatic_fast_alert';
    return 'prompt_required';
  }

  Future<void> _handleFastAlertPolicy(int alertCount) async {
    if (_alertHandled) return;
    _alertHandled = true;
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (alertCount == 0) {
      await _recordAlertAction('not_sent_no_fast_alerts');
      _setAlertStatus('No se detectaron módulos FAST alterados. No se enviará alerta.');
      return;
    }
    if (alertCount >= 3) {
      await getIt<CardioNotificationService>().showFastHighResult();
      final bool launched = await _launchFastAlert(l10n, automatic: true);
      await _recordAlertAction(launched ? 'automatic_fast_alert' : 'failed_no_emergency_contact');
      _setAlertStatus(
        launched
            ? 'Se inició el flujo de alerta automática porque los 3 módulos FAST están alterados.'
            : 'No se pudo iniciar la alerta automática: falta un contacto de emergencia válido.',
      );
      return;
    }

    final bool? shouldSend = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(alertCount == 1 ? 'Módulo FAST alterado' : 'Múltiples módulos FAST alterados'),
        content: Text(
          alertCount == 1
              ? 'Se detectó 1 módulo FAST alterado. ¿Deseas enviar una alerta a tu contacto de emergencia?'
              : 'Se detectaron 2 módulos FAST alterados. Se recomienda contactar a un familiar o servicio de emergencia. ¿Deseas enviar una alerta?',
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('No enviar')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Enviar alerta')),
        ],
      ),
    );
    if (!mounted) return;
    if (shouldSend ?? false) {
      final bool launched = await _launchFastAlert(l10n, automatic: false);
      await _recordAlertAction(launched ? 'prompt_sent' : 'failed_no_emergency_contact');
      _setAlertStatus(
        launched
            ? 'Se inició el flujo de alerta solicitado por el usuario.'
            : 'No se pudo iniciar la alerta: falta un contacto de emergencia válido.',
      );
    } else {
      await _recordAlertAction('prompt_declined');
      _setAlertStatus('El usuario decidió no enviar alerta en esta sesión.');
    }
  }

  Future<void> _recordAlertAction(String alertAction) {
    return getIt<FastVisualPreferences>().updateLatestFinalAlertAction(
      finalScore: _overallVisualScore(),
      category: _overallCategoryKey(),
      alertAction: alertAction,
    );
  }

  Future<bool> _launchFastAlert(AppLocalizations l10n, {required bool automatic}) {
    return AutomaticAlertLauncher.show(
      context,
      reason: automatic ? l10n.t('alert_reason_high_fast') : 'Alerta FAST solicitada por el usuario',
      alertKind: AlertKind.fast,
      createdAt: DateTime.now(),
      fastAlertCount: _fastAlertCount(),
      faceStatus: _moduleAlertSummary(FastModule.face),
      armStatus: _moduleAlertSummary(FastModule.arm),
      speechStatus: _moduleAlertSummary(FastModule.speech),
      omittedModules: _omittedModules(),
      bloodPressureSummary: _bloodPressureSummary(),
      heartRateSummary: _heartRateSummary(),
      profileContext: _profileContext(),
    );
  }

  void _setAlertStatus(String message) {
    if (!mounted) return;
    setState(() => _alertStatusMessage = message);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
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
              _FastAlertPolicyCard(
                alertCount: _fastAlertCount(),
                alteredModules: _alteredModules(),
                omittedModules: _omittedModules(),
                statusMessage: _alertStatusMessage,
                cardioSummary: _cardioContextSummary(),
                profileContext: _profileContext(),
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

  Map<FastModule, FastHistoryRecord> _moduleRecordsFor(String sessionId) {
    return <FastModule, FastHistoryRecord>{
      FastModule.face: FastHistoryRecord(
        module: FastModule.face,
        score: widget.payload.faceSkipped ? 0 : widget.payload.faceAssessment.score,
        createdAt: DateTime.now(),
        sessionId: sessionId,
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
        sessionId: sessionId,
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
        sessionId: sessionId,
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

  int _fastAlertCount() => _alteredModules().length;

  List<String> _alteredModules() {
    final List<String> modules = <String>[];
    if (!widget.payload.faceSkipped && _isAlteredStatus(getIt<FastVisualPreferences>().statusForScore(widget.payload.faceAssessment.score))) {
      modules.add('Face');
    }
    if (!widget.payload.armSkipped && _isAlteredStatus(getIt<FastVisualPreferences>().statusForScore(widget.payload.armAssessment.score))) {
      modules.add('Arm');
    }
    if (!_isSpeechSkippedOrNoData && _isAlteredStatus(_visualStatusForSpeech(widget.payload.speechAssessment))) {
      modules.add('Speech');
    }
    return modules;
  }

  bool _isAlteredStatus(FastVisualStatus status) => status == FastVisualStatus.suspicion || status == FastVisualStatus.highRisk;

  List<String> _omittedModules() {
    return <String>[
      if (widget.payload.faceSkipped) 'Face',
      if (widget.payload.armSkipped) 'Arm',
      if (_isSpeechSkippedOrNoData) 'Speech',
    ];
  }

  String _moduleAlertSummary(FastModule module) {
    final ({bool skipped, double score, FastVisualStatus status}) data = switch (module) {
      FastModule.face => (
          skipped: widget.payload.faceSkipped,
          score: widget.payload.faceAssessment.score,
          status: widget.payload.faceSkipped
              ? FastVisualStatus.none
              : getIt<FastVisualPreferences>().statusForScore(widget.payload.faceAssessment.score),
        ),
      FastModule.arm => (
          skipped: widget.payload.armSkipped,
          score: widget.payload.armAssessment.score,
          status: widget.payload.armSkipped
              ? FastVisualStatus.none
              : getIt<FastVisualPreferences>().statusForScore(widget.payload.armAssessment.score),
        ),
      FastModule.speech => (
          skipped: _isSpeechSkippedOrNoData,
          score: _speechVisualScore,
          status: _isSpeechSkippedOrNoData ? FastVisualStatus.none : _visualStatusForSpeech(widget.payload.speechAssessment),
        ),
    };
    if (data.skipped) return 'Omitido/inconcluso';
    return '${_statusText(data.status)} (${data.score.toStringAsFixed(0)}/100)';
  }

  String _statusText(FastVisualStatus status) => switch (status) {
        FastVisualStatus.none => 'Sin datos',
        FastVisualStatus.healthy => 'Normal',
        FastVisualStatus.suspicion => 'Sospecha',
        FastVisualStatus.highRisk => 'Alto riesgo',
      };

  String? _bloodPressureSummary() {
    final CardioMeasurement? measurement = _latestCardio;
    if (measurement?.averageSystolic == null || measurement?.averageDiastolic == null) return null;
    return '${measurement!.averageSystolic}/${measurement.averageDiastolic} mmHg (${measurement.bloodPressureCategory.name})';
  }

  String? _heartRateSummary() {
    final CardioMeasurement? measurement = _latestCardio;
    if (measurement?.averageHeartRate == null) return null;
    return '${measurement!.averageHeartRate} bpm (${measurement.heartRateCategory.name})';
  }

  String _cardioContextSummary() {
    final String bp = _bloodPressureSummary() ?? 'Presión arterial no registrada';
    final String hr = _heartRateSummary() ?? 'Pulso no registrado';
    return '$bp · $hr';
  }

  List<String> _profileContext() {
    final UserProfile? profile = _profile;
    if (profile == null) return const <String>[];
    return <String>[
      if (profile.hasHypertension) 'Antecedente de hipertensión relevante; no normaliza presión alta.',
      if (profile.hasPreviousStroke) 'Antecedente de ACV/AIT: aumentar vigilancia ante cualquier módulo FAST alterado.',
      if (profile.hasHeartDisease) 'Antecedente cardiovascular: considerar evaluación médica si hay síntomas o pulso irregular.',
      if (profile.physicalActivityLevel == PhysicalActivityLevel.high) 'Actividad física alta: interpretar pulso bajo leve con cautela, sin descartar síntomas.',
    ];
  }
}

class _FastAlertPolicyCard extends StatelessWidget {
  const _FastAlertPolicyCard({
    required this.alertCount,
    required this.alteredModules,
    required this.omittedModules,
    required this.statusMessage,
    required this.cardioSummary,
    required this.profileContext,
  });

  final int alertCount;
  final List<String> alteredModules;
  final List<String> omittedModules;
  final String? statusMessage;
  final String cardioSummary;
  final List<String> profileContext;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (alertCount) {
      0 => const Color(0xFF238636),
      1 => const Color(0xFFE09F00),
      2 => Colors.deepOrange,
      _ => const Color(0xFFD32F2F),
    };
    return Card(
      elevation: 0,
      color: color.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: color.withValues(alpha: 0.35))),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Text('Criterio de alerta FAST', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('Módulos FAST alterados: $alertCount/3', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
          Text('Alterados: ${alteredModules.isEmpty ? 'Ninguno' : alteredModules.join(', ')}'),
          Text('Omitidos/inconclusos: ${omittedModules.isEmpty ? 'Ninguno' : omittedModules.join(', ')}'),
          const SizedBox(height: 8),
          Text('Contexto cardiovascular complementario: $cardioSummary'),
          if (profileContext.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            ...profileContext.map((String item) => Text('• $item')),
          ],
          if (statusMessage != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(statusMessage!, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ]),
      ),
    );
  }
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
