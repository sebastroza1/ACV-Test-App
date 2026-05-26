import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/utils/fast_test_session_manager.dart';
import '../../../arm_test/domain/entities/arm_assessment.dart';
import '../../../face_test/domain/entities/face_assessment.dart';
import '../../../speech_test/domain/entities/speech_assessment.dart';
import '../bloc/result_test_bloc.dart';
import '../../../cardiovascular/domain/entities/cardio_models.dart';
import '../../../cardiovascular/domain/repositories/cardio_repository.dart';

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
      appBar: AppBar(title: Text(l10n.t('result_title'))),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: BlocBuilder<ResultTestBloc, ResultTestState>(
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
                  _ArmResultSection(armAssessment: payload.armAssessment, l10n: l10n),
                  const SizedBox(height: 16),
                  Text(
                    l10n.t('result_recommendation'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.t(state.assessment!.recommendationKey)),
                  const SizedBox(height: 16),
                  FutureBuilder<CardioMeasurement?>(
                    future: getIt<CardioRepository>().getLatestTodayMeasurement(),
                    builder: (BuildContext context, AsyncSnapshot<CardioMeasurement?> snapshot) {
                      final CardioMeasurement? m = snapshot.data;

                      final String bloodPressureText =
                          m?.averageSystolic != null && m?.averageDiastolic != null
                              ? '${m!.averageSystolic}/${m.averageDiastolic} mmHg'
                              : 'no registrada';

                      final String heartRateText = m?.averageHeartRate != null
                          ? '${m!.averageHeartRate} lpm'
                          : 'no registrado';

                      final String dateText = m?.createdAt != null
                          ? m!.createdAt.toLocal().toString()
                          : '-';

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text('Registro cardiovascular'),
                              Text('Presión arterial: $bloodPressureText'),
                              Text('Pulso: $heartRateText'),
                              Text('Estado cardiovascular: ${_cardioStatusText(m?.cardiovascularStatus)}'),
                              Text('Fecha y hora: $dateText'),
                              const SizedBox(height: 8),
                              const Text(
                                'El registro cardiovascular es complementario y no reemplaza la evaluación FAST.',
                              ),
                            ],
                          ),
                        ),
                      );
                    },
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

class _ArmResultSection extends StatelessWidget {
  const _ArmResultSection({required this.armAssessment, required this.l10n});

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
            Text(l10n.t('result_arm_title'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _MetricRow(
              label: l10n.t('result_arm_suspicion_percentage'),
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


String _cardioStatusText(CardiovascularStatus? status) {
  switch (status) {
    case CardiovascularStatus.normal:
      return 'normal';
    case CardiovascularStatus.suspicion:
      return 'sospecha';
    case CardiovascularStatus.highRisk:
      return 'riesgo máximo';
    case CardiovascularStatus.notRecorded:
    case null:
      return 'no registrado';
  }
}
