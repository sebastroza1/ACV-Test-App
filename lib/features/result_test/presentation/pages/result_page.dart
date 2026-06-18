import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/presentation/home_screen.dart';
import '../../../../core/utils/fast_test_session_manager.dart';
import '../../../alert_tests/presentation/automatic_alert_launcher.dart';
import '../../../arm_test/domain/entities/arm_assessment.dart';
import '../../../cardiovascular/domain/entities/cardio_models.dart';
import '../../../cardiovascular/domain/repositories/cardio_repository.dart';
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

class ResultPage extends StatefulWidget {
  const ResultPage({required this.payload, super.key});

  static const String routeName = '/result';

  final ResultRoutePayload payload;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  bool _fastHistorySaved = false;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('result_title'))),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: BlocConsumer<ResultTestBloc, ResultTestState>(
          listener: (BuildContext context, ResultTestState state) async {
            if (state.status != ResultTestStatus.success || state.assessment == null) {
              return;
            }
            await _saveFastHistory(state);
            if (state.assessment?.category != 'result_high') return;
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
                  _MetricRow(
                    label: l10n.t('result_score'),
                    value: state.assessment!.finalScore.toStringAsFixed(0),
                  ),
                  _MetricRow(
                    label: l10n.t('result_category'),
                    value: l10n.t(state.assessment!.category),
                  ),
                  const SizedBox(height: 16),
                  _ModuleResultsSection(
                    faceAssessment: widget.payload.faceAssessment,
                    speechAssessment: widget.payload.speechAssessment,
                    armAssessment: widget.payload.armAssessment,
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

  Future<void> _saveFastHistory(ResultTestState state) async {
    if (_fastHistorySaved || state.assessment == null) return;
    _fastHistorySaved = true;
    final DateTime now = DateTime.now();
    final String batchId = now.microsecondsSinceEpoch.toString();
    final CardioRepository repository = getIt<CardioRepository>();
    await _saveFastModuleHistoryEntry(
      repository: repository,
      id: '${batchId}_face',
      createdAt: now,
      module: FastModuleType.face,
      percentage: widget.payload.faceAssessment.score,
      state: state,
    );
    await _saveFastModuleHistoryEntry(
      repository: repository,
      id: '${batchId}_speech',
      createdAt: now,
      module: FastModuleType.speech,
      percentage: widget.payload.speechAssessment.score,
      state: state,
    );
    await _saveFastModuleHistoryEntry(
      repository: repository,
      id: '${batchId}_arm',
      createdAt: now,
      module: FastModuleType.arm,
      percentage: widget.payload.armAssessment.score,
      state: state,
    );
  }

  Future<void> _saveFastModuleHistoryEntry({
    required CardioRepository repository,
    required String id,
    required DateTime createdAt,
    required FastModuleType module,
    required double percentage,
    required ResultTestState state,
  }) async {
    await repository.saveFastHistoryEntry(
      FastHistoryEntry(
        id: id,
        createdAt: createdAt,
        module: module,
        percentage: percentage,
        finalScore: state.assessment!.finalScore,
        category: state.assessment!.category,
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
              value: '${faceAssessment.score.toStringAsFixed(0)}%',
            ),
            _MetricRow(
              label: l10n.t('result_speech_percentage'),
              value: '${speechAssessment.score.toStringAsFixed(0)}%',
            ),
            _MetricRow(
              label: l10n.t('result_arm_percentage'),
              value: '${armAssessment.score.toStringAsFixed(0)}%',
            ),
          ],
        ),
      ),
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
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[Text(label), Text(value)],
      ),
    );
  }
}
