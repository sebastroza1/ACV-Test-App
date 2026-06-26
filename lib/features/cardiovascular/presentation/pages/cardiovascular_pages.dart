import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:printing/printing.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/utils/fast_visual_preferences.dart';
import '../../../../core/presentation/home_screen.dart';
import '../../../../features/alert_tests/presentation/automatic_alert_launcher.dart';
import '../../../../features/alert_tests/domain/alert_test_models.dart';
import '../../../../features/face_test/presentation/pages/face_test_page.dart';
import '../../../../features/history_export/data/history_pdf_service.dart';
import '../../../../features/history_export/data/history_report_builder.dart';
import '../../../../features/history_export/domain/entities/history_report_data.dart';
import '../../domain/entities/cardio_models.dart';
import '../cubit/cardiovascular_cubit.dart';

String bpLabel(
  AppLocalizations l10n,
  BloodPressureCategory category,
) => switch (category) {
  BloodPressureCategory.notRecorded => l10n.t('cardio_bp_not_recorded'),
  BloodPressureCategory.normal => l10n.t('cardio_bp_normal'),
  BloodPressureCategory.elevated => l10n.t('cardio_bp_elevated'),
  BloodPressureCategory.stage1 => l10n.t('cardio_bp_stage1'),
  BloodPressureCategory.stage2 => l10n.t('cardio_bp_stage2'),
  BloodPressureCategory.severe => l10n.t('cardio_bp_severe'),
};

String hrLabel(
  AppLocalizations l10n,
  HeartRateCategory category,
) => switch (category) {
  HeartRateCategory.notRecorded => l10n.t('cardio_hr_not_recorded'),
  HeartRateCategory.normal => l10n.t('cardio_hr_normal'),
  HeartRateCategory.low => l10n.t('cardio_hr_low'),
  HeartRateCategory.high => l10n.t('cardio_hr_high'),
  HeartRateCategory.veryLow => l10n.t('cardio_hr_very_low'),
  HeartRateCategory.veryHigh => l10n.t('cardio_hr_very_high'),
};

String statusLabel(
  AppLocalizations l10n,
  CardiovascularStatus status,
) => switch (status) {
  CardiovascularStatus.notRecorded => l10n.t('cardio_status_no_data'),
  CardiovascularStatus.normal => l10n.t('cardio_status_normal'),
  CardiovascularStatus.suspicion => l10n.t('cardio_status_suspicion'),
  CardiovascularStatus.highRisk => l10n.t('cardio_status_high_risk'),
};

String alertLabel(AppLocalizations l10n, AlertLevel alert) => switch (alert) {
  AlertLevel.neutral => l10n.t('cardio_alert_neutral'),
  AlertLevel.green => l10n.t('cardio_alert_green'),
  AlertLevel.yellow => l10n.t('cardio_alert_yellow'),
  AlertLevel.amber => l10n.t('cardio_alert_amber'),
  AlertLevel.red => l10n.t('cardio_alert_red'),
  AlertLevel.critical => l10n.t('cardio_alert_critical'),
};

String sourceLabel(AppLocalizations l10n, String source) => switch (source) {
  'upper_arm_cuff' => l10n.t('cardio_source_upper_arm'),
  'wrist_cuff' => l10n.t('cardio_source_wrist'),
  'other' => l10n.t('cardio_source_other'),
  _ => l10n.t('cardio_unspecified'),
};

String qualityFlagLabel(
  AppLocalizations l10n,
  String qualityFlag,
) => switch (qualityFlag) {
  'two_readings' => l10n.t('cardio_quality_two'),
  'single_reading' => l10n.t('cardio_quality_single'),
  'missing_bp' => l10n.t('cardio_quality_missing_bp'),
  _ => l10n.t('cardio_quality_unspecified'),
};

String measurementDateLabel(DateTime createdAt) {
  String twoDigits(int value) => value.toString().padLeft(2, '0');
  return '${twoDigits(createdAt.day)}/${twoDigits(createdAt.month)}/${createdAt.year} · '
      '${twoDigits(createdAt.hour)}:${twoDigits(createdAt.minute)}';
}

Color alertColor(AlertLevel alertLevel) => switch (alertLevel) {
  AlertLevel.neutral => Colors.grey,
  AlertLevel.green => Colors.green,
  AlertLevel.yellow => Colors.amber,
  AlertLevel.amber => Colors.orange,
  AlertLevel.red => Colors.red,
  AlertLevel.critical => Colors.redAccent,
};

String resultMessage(AppLocalizations l10n, CardioMeasurement measurement) {
  if (measurement.cardiovascularStatus == CardiovascularStatus.notRecorded) {
    return l10n.t('cardio_result_insufficient');
  }
  if (measurement.bloodPressureCategory == BloodPressureCategory.normal &&
      measurement.heartRateCategory == HeartRateCategory.veryLow) {
    return 'Frecuencia cardíaca muy baja detectada. La presión arterial está normal, pero el pulso requiere atención.';
  }
  if (measurement.bloodPressureCategory == BloodPressureCategory.normal &&
      measurement.heartRateCategory == HeartRateCategory.veryHigh) {
    return 'Frecuencia cardíaca muy alta detectada. La presión arterial está normal, pero el pulso requiere atención.';
  }
  if (measurement.bloodPressureCategory == BloodPressureCategory.severe) {
    return l10n.t('cardio_result_severe');
  }
  if (measurement.cardiovascularStatus == CardiovascularStatus.highRisk) {
    return l10n.t('cardio_result_high_risk');
  }
  if (measurement.cardiovascularStatus == CardiovascularStatus.suspicion) {
    return l10n.t('cardio_result_suspicion');
  }
  return l10n.t('cardio_result_normal');
}

class CardiovascularHomePage extends StatelessWidget {
  const CardiovascularHomePage({super.key});
  static const String routeName = '/cardio';

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('cardio_title'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.t('cardio_disclaimer')),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.pushNamed(
                context,
                BloodPressureEntryPage.routeName,
              ),
              child: Text(l10n.t('cardio_record_measurement')),
            ),
            TextButton(
              onPressed: () => Navigator.pushNamed(
                context,
                CardiovascularHistoryPage.routeName,
              ),
              child: Text(l10n.t('cardio_view_history')),
            ),
            TextButton(
              onPressed: () => Navigator.pushNamed(
                context,
                CardiovascularSettingsPage.routeName,
              ),
              child: Text(l10n.t('cardio_reminders')),
            ),
          ],
        ),
      ),
    );
  }
}

class BloodPressureEntryPageArgs {
  const BloodPressureEntryPageArgs({this.isDailyRequired = false});

  final bool isDailyRequired;
}

class BloodPressureEntryPage extends StatefulWidget {
  const BloodPressureEntryPage({this.args = const BloodPressureEntryPageArgs(), super.key});

  final BloodPressureEntryPageArgs args;
  static const String routeName = '/cardio/entry';

  @override
  State<BloodPressureEntryPage> createState() => _BloodPressureEntryPageState();
}

class _BloodPressureEntryPageState extends State<BloodPressureEntryPage> {
  final List<TextEditingController> c = List<TextEditingController>.generate(
    7,
    (_) => TextEditingController(),
  );
  Timer? timer;
  int seconds = 60;
  bool timerDone = false;
  bool skipSecond = false;
  String source = 'upper_arm_cuff';
  String measurementContext = 'unknown';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => showReminderIfDue());
  }

  Future<void> showReminderIfDue() async {
    if (!mounted) return;
    final CardiovascularCubit cubit = context.read<CardiovascularCubit>();
    await cubit.ensureHourlyNotificationIfNeeded();
    if (!cubit.shouldShowHourlyEntryReminder()) return;
    await cubit.markEntryReminderShown();
    if (!mounted) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.t('cardio_hourly_prompt')),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    for (final TextEditingController controller in c) {
      controller.dispose();
    }
    super.dispose();
  }

  int? parseInt(int index) {
    final String value = c[index].text.trim();
    if (value.isEmpty) return null;
    if (!RegExp(r'^\d+$').hasMatch(value)) return -1;
    return int.tryParse(value);
  }

  void startTimer() {
    timer?.cancel();
    setState(() {
      seconds = 60;
      timerDone = false;
    });
    timer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (seconds == 0) {
        t.cancel();
        setState(() => timerDone = true);
      } else {
        setState(() => seconds--);
      }
    });
  }

  Future<void> handleCardiovascularAlertPolicy(CardioMeasurement measurement) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (measurement.cardiovascularStatus == CardiovascularStatus.suspicion) {
      final bool? shouldSend = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: const Text('Signos vitales alterados'),
          content: const Text(
            'La presión arterial o el pulso están fuera del rango normal. ¿Deseas enviar una alerta cardiovascular a tu contacto de emergencia?',
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('No enviar')),
            FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Enviar alerta')),
          ],
        ),
      );
      if ((shouldSend ?? false) && mounted) {
        await launchCardiovascularAlert(measurement, l10n);
      }
      return;
    }
    if (measurement.cardiovascularStatus == CardiovascularStatus.highRisk) {
      await launchCardiovascularAlert(measurement, l10n);
    }
  }

  Future<void> launchCardiovascularAlert(CardioMeasurement measurement, AppLocalizations l10n) async {
    final bool launched = await AutomaticAlertLauncher.show(
      context,
      reason: l10n.t('alert_reason_abnormal_bp'),
      alertKind: AlertKind.cardiovascular,
      createdAt: measurement.createdAt,
      bloodPressureSummary: bloodPressureSummary(measurement),
      heartRateSummary: heartRateSummary(measurement),
      cardiovascularStatusLabel: cardiovascularStatusSummary(measurement),
      bloodPressureCategoryLabel: bpLabel(l10n, measurement.bloodPressureCategory),
      heartRateCategoryLabel: hrLabel(l10n, measurement.heartRateCategory),
      primaryCardioReason: primaryCardioReason(measurement),
      cardioAgeContextSummary: ageContextSummary(measurement, l10n),
      cardioRuleSetSummary: ruleSetSummary(measurement),
      profileContext: contextWarnings(measurement, l10n),
    );
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo iniciar la alerta cardiovascular: falta un contacto de emergencia válido.')),
      );
    }
  }

  String? bloodPressureSummary(CardioMeasurement measurement) {
    final int? systolic = measurement.averageSystolic ?? measurement.systolic1;
    final int? diastolic = measurement.averageDiastolic ?? measurement.diastolic1;
    if (systolic == null || diastolic == null) return null;
    return '$systolic/$diastolic mmHg';
  }

  String? heartRateSummary(CardioMeasurement measurement) {
    final int? heartRate = measurement.averageHeartRate ?? measurement.heartRate1;
    if (heartRate == null) return null;
    return '$heartRate bpm';
  }

  String cardiovascularStatusSummary(CardioMeasurement measurement) {
    return switch (measurement.cardiovascularStatus) {
      CardiovascularStatus.suspicion => 'Sospecha',
      CardiovascularStatus.highRisk => 'Alto riesgo',
      CardiovascularStatus.normal => 'Normal',
      CardiovascularStatus.notRecorded => 'No registrado',
    };
  }

  String ageContextSummary(CardioMeasurement measurement, AppLocalizations l10n) => measurement.usedAgeContext
      ? l10n.t('cardio_context_age_used', <String, Object?>{'age': measurement.ageAtMeasurement, 'group': _ageGroupLabel(measurement.ageGroupAtMeasurement)})
      : l10n.t('cardio_context_age_missing');

  String ruleSetSummary(CardioMeasurement measurement) => 'Reglas: ${measurement.ruleSetVersion}';

  List<String> contextWarnings(CardioMeasurement measurement, AppLocalizations l10n) => <String>[
        if (measurement.clinicalRiskModifier) l10n.t('cardio_context_clinical_risk'),
        if (measurement.contextFlags.contains('previous_stroke_context')) l10n.t('cardio_context_previous_stroke_bp'),
        if (measurement.contextFlags.contains('beta_blocker_context') || measurement.contextFlags.contains('heart_medication_context'))
          l10n.t('cardio_context_medication_low_pulse'),
        if (measurement.contextFlags.contains('athlete_context')) l10n.t('cardio_context_athlete_low_pulse'),
      ];

  String _ageGroupLabel(String? ageGroup) => switch (ageGroup) {
        'infant_0_12_months' => 'lactante',
        'toddler_1_3' => '1 a 3 años',
        'preschool_3_5' => '3 a 5 años',
        'child_6_12' => '6 a 12 años',
        'adolescent_13_17' => 'adolescente',
        'adult_18_64' => 'adulto',
        'older_adult_65_plus' => 'adulto mayor',
        _ => 'edad no registrada',
      };

  String primaryCardioReason(CardioMeasurement measurement) {
    if (measurement.heartRateCategory == HeartRateCategory.veryLow) {
      return 'Frecuencia cardíaca muy baja';
    }
    if (measurement.heartRateCategory == HeartRateCategory.veryHigh) {
      return 'Frecuencia cardíaca muy alta';
    }
    if (measurement.bloodPressureCategory == BloodPressureCategory.severe) {
      return 'Presión arterial en rango de crisis';
    }
    if (measurement.bloodPressureCategory == BloodPressureCategory.stage2) {
      return 'Presión arterial alta';
    }
    if (measurement.heartRateCategory == HeartRateCategory.low) {
      return 'Frecuencia cardíaca baja';
    }
    if (measurement.heartRateCategory == HeartRateCategory.high) {
      return 'Frecuencia cardíaca alta';
    }
    if (measurement.bloodPressureCategory == BloodPressureCategory.stage1 ||
        measurement.bloodPressureCategory == BloodPressureCategory.elevated) {
      return 'Presión arterial fuera del rango normal';
    }
    return 'Signos vitales alterados';
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final CardiovascularCubit cubit = context.read<CardiovascularCubit>();
    return PopScope(
      canPop: !widget.args.isDailyRequired,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.args.isDailyRequired,
          title: Text(
            l10n.t(widget.args.isDailyRequired ? 'cardio_entry_title' : 'cardio_manual_entry'),
          ),
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
            children: <Widget>[
              TextField(
                controller: c[0],
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.t('cardio_systolic_1')),
              ),
              TextField(
                controller: c[1],
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.t('cardio_diastolic_1')),
              ),
              TextField(
                controller: c[2],
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.t('cardio_heart_rate_1')),
              ),
              Row(
                children: <Widget>[
                  FilledButton(
                    onPressed: startTimer,
                    child: Text(l10n.t('cardio_start_timer')),
                  ),
                  const SizedBox(width: 8),
                  Text(timerDone ? l10n.t('cardio_second_ready') : '$seconds'),
                ],
              ),
              CheckboxListTile(
                value: skipSecond,
                title: Text(l10n.t('cardio_skip_second')),
                onChanged: (bool? value) async {
                  if (value == true) {
                    final bool? ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        content: Text(l10n.t('cardio_single_measurement_notice')),
                        actions: <Widget>[
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: Text(l10n.t('common_cancel')),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: Text(l10n.t('common_skip')),
                          ),
                        ],
                      ),
                    );
                    if (ok != true) return;
                  }
                  setState(() => skipSecond = value ?? false);
                },
              ),
              if (!skipSecond) ...<Widget>[
                TextField(
                  enabled: timerDone,
                  controller: c[3],
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: l10n.t('cardio_systolic_2')),
                ),
                TextField(
                  enabled: timerDone,
                  controller: c[4],
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: l10n.t('cardio_diastolic_2')),
                ),
                TextField(
                  enabled: timerDone,
                  controller: c[5],
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: l10n.t('cardio_heart_rate_2')),
                ),
              ],
              DropdownButtonFormField<String>(
                value: source,
                items: <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: 'upper_arm_cuff', child: Text(l10n.t('cardio_source_upper_arm'))),
                  DropdownMenuItem(value: 'wrist_cuff', child: Text(l10n.t('cardio_source_wrist'))),
                  DropdownMenuItem(value: 'other', child: Text(l10n.t('cardio_source_other'))),
                  DropdownMenuItem(value: 'unspecified', child: Text(l10n.t('cardio_unspecified'))),
                ],
                onChanged: (String? value) => setState(() => source = value ?? 'unspecified'),
              ),
              DropdownButtonFormField<String>(
                value: measurementContext,
                decoration: InputDecoration(labelText: l10n.t('cardio_measurement_context')),
                items: <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: 'resting', child: Text(l10n.t('cardio_context_resting'))),
                  DropdownMenuItem(value: 'afterExercise', child: Text(l10n.t('cardio_context_after_exercise'))),
                  DropdownMenuItem(value: 'stressed', child: Text(l10n.t('cardio_context_stressed'))),
                  DropdownMenuItem(value: 'fever', child: Text(l10n.t('cardio_context_fever'))),
                  DropdownMenuItem(value: 'unknown', child: Text(l10n.t('cardio_context_unknown'))),
                ],
                onChanged: (String? value) => setState(() => measurementContext = value ?? 'unknown'),
              ),
              TextField(
                controller: c[6],
                decoration: InputDecoration(labelText: l10n.t('cardio_notes_optional')),
              ),
              FilledButton(
                onPressed: () async {
                  final int? s1 = parseInt(0);
                  final int? d1 = parseInt(1);
                  final int? hr1 = parseInt(2);
                  final int? s2 = parseInt(3);
                  final int? d2 = parseInt(4);
                  final int? hr2 = parseInt(5);

                  if (<int?>[s1, d1, hr1, s2, d2, hr2].contains(-1)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.t('cardio_error_range'))),
                    );
                    return;
                  }
                  if (widget.args.isDailyRequired && (s1 == null || d1 == null)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.t('cardio_error_bp_required'))),
                    );
                    return;
                  }

                  final String? error = cubit.validateEntry(
                    s1: s1,
                    d1: d1,
                    hr1: hr1,
                    s2: s2,
                    d2: d2,
                    hr2: hr2,
                    skipSecond: skipSecond,
                  );
                  if (error != null) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.t(error))));
                    return;
                  }

                  final CardioMeasurement measurement = await cubit.submit(
                    s1: s1,
                    d1: d1,
                    hr1: hr1,
                    s2: s2,
                    d2: d2,
                    hr2: hr2,
                    skipSecond: skipSecond,
                    source: source,
                    notes: c[6].text,
                    measurementContext: measurementContext,
                  );

                  if (!context.mounted) return;
                  if (widget.args.isDailyRequired) {
                    await handleCardiovascularAlertPolicy(measurement);
                    if (context.mounted) {
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        HomeScreen.routeName,
                        (Route<dynamic> route) => false,
                      );
                    }
                    return;
                  }
                  await handleCardiovascularAlertPolicy(measurement);
                  if (!context.mounted) return;
                  Navigator.pushNamed(
                    context,
                    CardiovascularResultPage.routeName,
                    arguments: measurement,
                  );
                },
                child: Text(l10n.t('cardio_save')),
              ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CardiovascularResultPage extends StatelessWidget {
  const CardiovascularResultPage({required this.measurement, super.key});
  static const String routeName = '/cardio/result';

  final CardioMeasurement measurement;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final _CardioStatusStyle style = _statusStyle(measurement.cardiovascularStatus);
    final String pressureValue = measurement.averageSystolic == null || measurement.averageDiastolic == null
        ? l10n.t('common_not_recorded')
        : '${measurement.averageSystolic}/${measurement.averageDiastolic}';
    final String heartRateValue = measurement.averageHeartRate == null ? l10n.t('common_not_recorded') : '${measurement.averageHeartRate}';
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFE),
      appBar: AppBar(title: Text(l10n.t('cardio_result_title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
          _CardioStatusHeroCard(style: style),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool twoColumns = constraints.maxWidth >= 560;
              final double tileWidth = twoColumns ? (constraints.maxWidth - 12) / 2 : constraints.maxWidth;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  SizedBox(
                    width: tileWidth,
                    child: _MeasurementTile(
                      icon: Icons.favorite_border_rounded,
                      title: 'Presión arterial',
                      value: pressureValue,
                      unit: measurement.averageSystolic == null || measurement.averageDiastolic == null ? '' : 'mmHg',
                      category: bpLabel(l10n, measurement.bloodPressureCategory),
                      color: _bpColor(measurement.bloodPressureCategory),
                    ),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _MeasurementTile(
                      icon: Icons.monitor_heart_outlined,
                      title: 'Frecuencia cardíaca',
                      value: heartRateValue,
                      unit: measurement.averageHeartRate == null ? '' : l10n.t('cardio_bpm_unit'),
                      category: hrLabel(l10n, measurement.heartRateCategory),
                      color: _hrColor(measurement.heartRateCategory),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          _InfoCard(
            title: 'Motivo principal',
            icon: Icons.info_outline_rounded,
            color: style.color,
            body: _primaryReasonText(),
          ),
          const SizedBox(height: 12),
          _InfoCard(
            title: 'Recomendación',
            icon: Icons.volunteer_activism_outlined,
            color: style.color,
            body: _recommendationText(),
            secondary: l10n.t('cardio_context_no_diagnosis'),
          ),
          const SizedBox(height: 12),
          _InfoCard(
            title: 'Contexto de edad y antecedentes',
            icon: Icons.person_search_outlined,
            color: style.color,
            body: _contextInterpretationText(l10n),
            secondary: _clinicalContextText(l10n),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => Navigator.pushNamed(context, FaceTestPage.routeName),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Realizar test FAST'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.pushNamed(context, CardiovascularHistoryPage.routeName),
            icon: const Icon(Icons.history_rounded),
            label: Text(l10n.t('cardio_view_history')),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil(
              HomeScreen.routeName,
              (Route<dynamic> route) => false,
            ),
            icon: const Icon(Icons.home_outlined),
            label: Text(l10n.t('common_back_home')),
          ),
        ]),
      ),
    );
  }

  String _ageGroupLabel(String? ageGroup) => switch (ageGroup) {
        'infant_0_12_months' => 'lactante',
        'toddler_1_3' => '1 a 3 años',
        'preschool_3_5' => '3 a 5 años',
        'child_6_12' => '6 a 12 años',
        'adolescent_13_17' => 'adolescente',
        'adult_18_64' => 'adulto',
        'older_adult_65_plus' => 'adulto mayor',
        _ => 'edad no registrada',
      };

  _CardioStatusStyle _statusStyle(CardiovascularStatus status) => switch (status) {
        CardiovascularStatus.normal => const _CardioStatusStyle(
            color: Color(0xFF238636),
            icon: Icons.favorite_rounded,
            title: 'Signos vitales normales',
            subtitle: 'La medición se encuentra dentro de rangos esperados.',
          ),
        CardiovascularStatus.suspicion => const _CardioStatusStyle(
            color: Color(0xFFE09F00),
            icon: Icons.warning_amber_rounded,
            title: 'Signos vitales en observación',
            subtitle: 'Hay valores fuera del rango normal. Se recomienda observar y repetir la medición.',
          ),
        CardiovascularStatus.highRisk => const _CardioStatusStyle(
            color: Color(0xFFD32F2F),
            icon: Icons.monitor_heart_rounded,
            title: 'Alto riesgo cardiovascular',
            subtitle: 'Se detectó una alteración importante. La alerta cardiovascular fue activada o recomendada.',
          ),
        CardiovascularStatus.notRecorded => const _CardioStatusStyle(
            color: Colors.grey,
            icon: Icons.help_outline_rounded,
            title: 'Medición incompleta',
            subtitle: 'No hay datos suficientes para clasificar esta medición.',
          ),
      };

  Color _bpColor(BloodPressureCategory category) => switch (category) {
        BloodPressureCategory.severe || BloodPressureCategory.stage2 => const Color(0xFFD32F2F),
        BloodPressureCategory.stage1 || BloodPressureCategory.elevated => const Color(0xFFE09F00),
        BloodPressureCategory.normal => const Color(0xFF238636),
        BloodPressureCategory.notRecorded => Colors.grey,
      };

  Color _hrColor(HeartRateCategory category) => switch (category) {
        HeartRateCategory.veryLow || HeartRateCategory.veryHigh => const Color(0xFFD32F2F),
        HeartRateCategory.low || HeartRateCategory.high => const Color(0xFFE09F00),
        HeartRateCategory.normal => const Color(0xFF238636),
        HeartRateCategory.notRecorded => Colors.grey,
      };

  String _primaryReasonText() {
    if (measurement.heartRateCategory == HeartRateCategory.veryLow) {
      return measurement.bloodPressureCategory == BloodPressureCategory.normal
          ? 'Frecuencia cardíaca muy baja detectada. La presión arterial está normal, pero el pulso requiere atención.'
          : 'Frecuencia cardíaca muy baja detectada.';
    }
    if (measurement.heartRateCategory == HeartRateCategory.veryHigh) {
      return measurement.bloodPressureCategory == BloodPressureCategory.normal
          ? 'Frecuencia cardíaca muy alta detectada. La presión arterial está normal, pero el pulso requiere atención.'
          : 'Frecuencia cardíaca muy alta detectada.';
    }
    if (measurement.bloodPressureCategory == BloodPressureCategory.severe) {
      return 'Presión arterial en rango severo.';
    }
    if (_hasMarkedDiastolicElevationWithNearNormalSystolic()) {
      return 'Presión diastólica muy elevada detectada. La presión sistólica está cercana a rango normal, pero la presión diastólica requiere atención.';
    }
    if (measurement.bloodPressureCategory == BloodPressureCategory.stage2) {
      return 'Presión arterial elevada detectada.';
    }
    if (measurement.bloodPressureCategory == BloodPressureCategory.stage1 ||
        measurement.bloodPressureCategory == BloodPressureCategory.elevated) {
      return 'Presión arterial fuera del rango esperado.';
    }
    if (measurement.heartRateCategory == HeartRateCategory.low) {
      return 'Frecuencia cardíaca baja detectada.';
    }
    if (measurement.heartRateCategory == HeartRateCategory.high) {
      return 'Frecuencia cardíaca alta detectada.';
    }
    return 'No se detectaron alteraciones relevantes en esta medición.';
  }

  bool _hasMarkedDiastolicElevationWithNearNormalSystolic() {
    final int? systolic = measurement.averageSystolic ?? measurement.systolic1;
    final int? diastolic = measurement.averageDiastolic ?? measurement.diastolic1;
    if (systolic == null || diastolic == null) return false;
    return systolic >= 120 && systolic <= 129 && diastolic >= 100;
  }

  String _contextInterpretationText(AppLocalizations l10n) {
    final String ageText = measurement.usedAgeContext
        ? l10n.t('cardio_context_age_used', <String, Object?>{'age': measurement.ageAtMeasurement, 'group': _ageGroupLabel(measurement.ageGroupAtMeasurement)})
        : l10n.t('cardio_context_age_missing');
    final String pressureText = measurement.usedAgeContext && (measurement.ageAtMeasurement ?? 13) < 13
        ? l10n.t('cardio_context_pediatric_notice')
        : l10n.t('cardio_context_adult_bp_notice');
    final String pulseText = _pulseRangeText(l10n);
    return '$ageText $pressureText $pulseText';
  }

  String _pulseRangeText(AppLocalizations l10n) {
    final String group = _ageGroupLabel(measurement.ageGroupAtMeasurement);
    final ({int min, int max}) range = _pulseRangeForMeasurement();
    return l10n.t('cardio_context_pulse_range', <String, Object?>{'group': group, 'min': range.min, 'max': range.max});
  }

  ({int min, int max}) _pulseRangeForMeasurement() {
    final int? age = measurement.ageAtMeasurement;
    final int? months = measurement.ageInMonthsAtMeasurement;
    if (age == null || age >= 18) return (min: 60, max: 100);
    final int effectiveMonths = months ?? age * 12;
    if (effectiveMonths <= 1) return (min: 100, max: 160);
    if (effectiveMonths <= 12) return (min: 80, max: 140);
    if (age <= 3) return (min: 80, max: 130);
    if (age <= 5) return (min: 80, max: 110);
    if (age <= 12) return (min: 70, max: 100);
    return (min: 60, max: 100);
  }

  String? _clinicalContextText(AppLocalizations l10n) {
    final List<String> items = <String>[
      if (measurement.clinicalRiskModifier) l10n.t('cardio_context_clinical_risk'),
      if (measurement.contextFlags.contains('previous_stroke_context') &&
          (measurement.bloodPressureCategory == BloodPressureCategory.stage1 ||
              measurement.bloodPressureCategory == BloodPressureCategory.stage2 ||
              measurement.bloodPressureCategory == BloodPressureCategory.severe))
        l10n.t('cardio_context_previous_stroke_bp'),
      if (measurement.contextFlags.contains('beta_blocker_context') || measurement.contextFlags.contains('heart_medication_context'))
        l10n.t('cardio_context_medication_low_pulse'),
      if (measurement.contextFlags.contains('athlete_context')) l10n.t('cardio_context_athlete_low_pulse'),
    ];
    return items.isEmpty ? null : items.join(' ');
  }

  String _recommendationText() => switch (measurement.cardiovascularStatus) {
        CardiovascularStatus.normal => 'Continúa con tu control diario.',
        CardiovascularStatus.suspicion =>
          'Reposa 5 minutos y repite la medición. Si los valores se mantienen alterados, considera avisar a tu contacto de emergencia o consultar con un profesional.',
        CardiovascularStatus.highRisk =>
          'Si hay dolor de pecho, dificultad para respirar, debilidad, dificultad para hablar, desmayo o pérdida de visión, llama a emergencias/SAMU 131.',
        CardiovascularStatus.notRecorded => 'Registra presión arterial y pulso para obtener una orientación más clara.',
      };
}

class _CardioStatusStyle {
  const _CardioStatusStyle({required this.color, required this.icon, required this.title, required this.subtitle});

  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
}

class _CardioStatusHeroCard extends StatelessWidget {
  const _CardioStatusHeroCard({required this.style});

  final _CardioStatusStyle style;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: style.color.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: style.color.withValues(alpha: 0.35)),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: <Widget>[
            Container(width: 7, decoration: BoxDecoration(color: style.color, borderRadius: const BorderRadius.horizontal(left: Radius.circular(24)))),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: style.color.withValues(alpha: 0.16),
                      child: Icon(style.icon, color: style.color, size: 32),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                        Text(style.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: style.color)),
                        const SizedBox(height: 6),
                        Text(style.subtitle, style: TextStyle(color: Colors.grey.shade800, height: 1.25)),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MeasurementTile extends StatelessWidget {
  const _MeasurementTile({required this.icon, required this.title, required this.value, required this.unit, required this.category, required this.color});

  final IconData icon;
  final String title;
  final String value;
  final String unit;
  final String category;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: color.withValues(alpha: 0.30))),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Row(children: <Widget>[
            Icon(icon, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: <Widget>[
            Text(value, style: TextStyle(fontSize: 34, height: 1, fontWeight: FontWeight.w900, color: color)),
            if (unit.isNotEmpty) ...<Widget>[
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(unit, style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.w600)),
              ),
            ],
          ]),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)),
            child: Text(category, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.icon, required this.color, required this.body, this.secondary});

  final String title;
  final IconData icon;
  final Color color;
  final String body;
  final String? secondary;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
              Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(body, style: const TextStyle(height: 1.25)),
              if (secondary != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(secondary!, style: TextStyle(color: Colors.grey.shade700, fontSize: 12, height: 1.25)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class CardiovascularHistoryPage extends StatefulWidget {
  const CardiovascularHistoryPage({super.key});
  static const String routeName = '/cardio/history';

  @override
  State<CardiovascularHistoryPage> createState() => _CardiovascularHistoryPageState();
}

class _CardiovascularHistoryPageState extends State<CardiovascularHistoryPage> {
  bool _isExporting = false;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<CardioMeasurement> pressureHistory = context.watch<CardiovascularCubit>().state.history;
    final FastVisualPreferences fastPreferences = getIt<FastVisualPreferences>();
    final List<FastHistoryRecord> fastHistory = fastPreferences.loadHistory();
    final List<FastFinalHistoryRecord> finalFastHistory = fastPreferences.loadFinalHistory();
    final Map<DateTime, _DailyHistory> grouped = _groupHistory(pressureHistory, fastHistory, finalFastHistory);
    final List<DateTime> days = grouped.keys.toList()..sort((DateTime a, DateTime b) => b.compareTo(a));
    final bool hasAnyData = pressureHistory.isNotEmpty || fastHistory.isNotEmpty || finalFastHistory.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('cardio_history_title'))),
      body: !hasAnyData
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  Text(l10n.t('cardio_history_empty'), textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  _ExportReportButton(isExporting: _isExporting, onPressed: _exportPdf),
                ]),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                _ExportReportButton(isExporting: _isExporting, onPressed: _exportPdf),
                const SizedBox(height: 16),
                _WeeklyPressureChart(measurements: pressureHistory, l10n: l10n),
                const SizedBox(height: 16),
                for (final DateTime day in days) ...<Widget>[
                  _DailyHistorySection(day: day, history: grouped[day]!, l10n: l10n),
                  const SizedBox(height: 16),
                ],
              ],
            ),
    );
  }

  Future<void> _exportPdf() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('Generando informe PDF...')));
    try {
      final bytes = await getIt<HistoryPdfService>().buildPdf();
      await Printing.sharePdf(bytes: bytes, filename: 'informe_acv_test.pdf');
      if (!mounted) return;
      messenger.showSnackBar(const SnackBar(content: Text('Informe PDF generado.')));
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(const SnackBar(content: Text('No se pudo generar el informe PDF.')));
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Map<DateTime, _DailyHistory> _groupHistory(
    List<CardioMeasurement> pressureHistory,
    List<FastHistoryRecord> fastHistory,
    List<FastFinalHistoryRecord> finalFastHistory,
  ) {
    final Map<DateTime, _DailyHistory> grouped = <DateTime, _DailyHistory>{};
    DateTime key(DateTime value) => DateTime(value.year, value.month, value.day);
    final List<CardioMeasurement> pressureSorted = pressureHistory.toList()
      ..sort((CardioMeasurement a, CardioMeasurement b) => b.createdAt.compareTo(a.createdAt));
    for (final CardioMeasurement measurement in pressureSorted) {
      (grouped[key(measurement.createdAt)] ??= _DailyHistory()).pressures.add(measurement);
    }
    final List<FastSessionReport> sessions = HistoryReportBuilder.buildFastSessions(fastHistory, finalFastHistory);
    for (final FastSessionReport session in sessions) {
      (grouped[key(session.startedAt)] ??= _DailyHistory()).fastSessions.add(session);
    }
    for (final _DailyHistory history in grouped.values) {
      history.pressures.sort((CardioMeasurement a, CardioMeasurement b) => b.createdAt.compareTo(a.createdAt));
      history.fastSessions.sort((FastSessionReport a, FastSessionReport b) => b.startedAt.compareTo(a.startedAt));
    }
    return grouped;
  }
}

class _ExportReportButton extends StatelessWidget {
  const _ExportReportButton({required this.isExporting, required this.onPressed});

  final bool isExporting;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: isExporting ? null : onPressed,
      icon: isExporting
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.picture_as_pdf_outlined),
      label: Text(isExporting ? 'Generando informe...' : 'Exportar informe clínico'),
    );
  }
}

class _DailyHistory {
  final List<CardioMeasurement> pressures = <CardioMeasurement>[];
  final List<FastSessionReport> fastSessions = <FastSessionReport>[];
}

class _DailyHistorySection extends StatelessWidget {
  const _DailyHistorySection({required this.day, required this.history, required this.l10n});

  final DateTime day;
  final _DailyHistory history;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(_dayLabel(day, l10n), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Text('Historial cardiovascular', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (history.pressures.isEmpty)
              Text(l10n.t('history_no_record'))
            else
              for (final CardioMeasurement measurement in history.pressures) ...<Widget>[
                _PressureHistoryCard(measurement: measurement, l10n: l10n),
                const SizedBox(height: 10),
              ],
            const SizedBox(height: 8),
            Text('Historial FAST', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (history.fastSessions.isEmpty)
              Text(l10n.t('history_no_record'))
            else
              for (final FastSessionReport session in history.fastSessions) ...<Widget>[
                _FastSessionCard(session: session, l10n: l10n),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _FastSessionCard extends StatelessWidget {
  const _FastSessionCard({required this.session, required this.l10n});

  final FastSessionReport session;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final FastFinalHistoryRecord? finalRecord = session.finalRecord;
    final double colorScore = finalRecord?.finalScore ?? _maxModuleScore();
    final Color color = colorScore >= 70 ? const Color(0xFFD32F2F) : colorScore >= 40 ? const Color(0xFFE09F00) : const Color(0xFF238636);
    return Card(
      elevation: 0,
      color: color.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: color.withValues(alpha: 0.28))),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Row(children: <Widget>[
            Icon(Icons.fact_check_outlined, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text('FAST ${_timeLabel(session.startedAt)}${session.isEstimated ? ' · agrupación estimada' : ''}', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 16))),
          ]),
          const SizedBox(height: 8),
          Text(finalRecord == null ? 'Resultado final: ${l10n.t('history_no_record')}' : '${l10n.t('result_score')}: ${finalRecord.finalScore.toStringAsFixed(0)}% · ${l10n.t(finalRecord.category)}'),
          if (finalRecord != null) Text('Módulos omitidos: ${finalRecord.omittedModules.isEmpty ? 'Ninguno' : finalRecord.omittedModules.join(', ')}'),
          const SizedBox(height: 8),
          for (final FastModule module in FastModule.values) _FastSessionModuleLine(module: module, record: session.recordFor(module), l10n: l10n),
        ]),
      ),
    );
  }

  double _maxModuleScore() {
    if (session.records.isEmpty) return 0;
    return session.records.map((FastHistoryRecord record) => record.skipped ? 0.0 : record.score).reduce((double a, double b) => a > b ? a : b);
  }
}

class _FastSessionModuleLine extends StatelessWidget {
  const _FastSessionModuleLine({required this.module, required this.record, required this.l10n});

  final FastModule module;
  final FastHistoryRecord? record;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final String label = switch (module) { FastModule.face => 'Face', FastModule.arm => 'Arm', FastModule.speech => 'Speech' };
    final FastHistoryRecord? moduleRecord = record;
    if (moduleRecord == null) return Text('$label: ${l10n.t('history_no_record')}');
    if (moduleRecord.skipped) return Text('$label: Omitido · ${_timeLabel(moduleRecord.createdAt)}');
    final FastVisualStatus visualStatus = moduleRecord.visualStatus ?? getIt<FastVisualPreferences>().statusForScore(moduleRecord.score);
    final String statusLabel = switch (visualStatus) {
      FastVisualStatus.none => l10n.t('home_status_pending'),
      FastVisualStatus.healthy => l10n.t('home_status_healthy'),
      FastVisualStatus.suspicion => l10n.t('home_status_suspicion'),
      FastVisualStatus.highRisk => l10n.t('home_status_high'),
    };
    final String risk = moduleRecord.riskScore == null ? '' : ' · Riesgo ${moduleRecord.riskScore!.toStringAsFixed(0)}%';
    return Text('$label: $statusLabel · ${moduleRecord.score.toStringAsFixed(0)}%$risk · ${_timeLabel(moduleRecord.createdAt)}');
  }
}

class _PressureHistoryCard extends StatelessWidget {
  const _PressureHistoryCard({required this.measurement, required this.l10n});

  final CardioMeasurement measurement;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final _DayPeriodStyle periodStyle = _styleFor(measurement.createdAt.hour);
    final String bloodPressure = measurement.averageSystolic == null || measurement.averageDiastolic == null
        ? l10n.t('common_not_recorded')
        : '${measurement.averageSystolic}/${measurement.averageDiastolic} mmHg';
    final String heartRate = measurement.averageHeartRate == null
        ? l10n.t('common_not_recorded')
        : '${measurement.averageHeartRate} ${l10n.t('cardio_bpm_unit')}';
    return Card(
      elevation: 0,
      color: periodStyle.background,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: periodStyle.border)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Row(children: <Widget>[
            Icon(periodStyle.icon, color: periodStyle.foreground),
            const SizedBox(width: 8),
            Expanded(child: Text('${l10n.t('history_pressure_measurement')} ${_timeLabel(measurement.createdAt)}', style: const TextStyle(fontWeight: FontWeight.w700))),
            Icon(Icons.circle, size: 12, color: alertColor(measurement.alertLevel)),
          ]),
          const SizedBox(height: 8),
          Text('${l10n.t('cardio_blood_pressure')}: $bloodPressure'),
          Text('${l10n.t('cardio_heart_rate')}: $heartRate'),
          Text('${l10n.t('cardio_state')}: ${statusLabel(l10n, measurement.cardiovascularStatus)}'),
          Text('${l10n.t('cardio_source')}: ${sourceLabel(l10n, measurement.source)}'),
        ]),
      ),
    );
  }

  _DayPeriodStyle _styleFor(int hour) {
    if (hour < 12) return _DayPeriodStyle(Icons.wb_sunny_outlined, const Color(0xFFFFF8E1), const Color(0xFFFFD54F), const Color(0xFFF9A825));
    if (hour < 19) return _DayPeriodStyle(Icons.wb_twilight_outlined, const Color(0xFFFFF3E0), const Color(0xFFFFB74D), const Color(0xFFE65100));
    return _DayPeriodStyle(Icons.nightlight_round, const Color(0xFFECEFF7), const Color(0xFF9FA8DA), const Color(0xFF3949AB));
  }
}

class _DayPeriodStyle {
  const _DayPeriodStyle(this.icon, this.background, this.border, this.foreground);
  final IconData icon;
  final Color background;
  final Color border;
  final Color foreground;
}


class _WeeklyPressureChart extends StatefulWidget {
  const _WeeklyPressureChart({required this.measurements, required this.l10n});

  final List<CardioMeasurement> measurements;
  final AppLocalizations l10n;

  @override
  State<_WeeklyPressureChart> createState() => _WeeklyPressureChartState();
}

class _WeeklyPressureChartState extends State<_WeeklyPressureChart> {
  CardioMeasurement? selected;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final DateTime start = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
    final List<CardioMeasurement> weekly = widget.measurements.where((CardioMeasurement item) {
      final bool hasPressure = item.averageSystolic != null && item.averageDiastolic != null;
      final bool hasPulse = item.averageHeartRate != null;
      return !item.createdAt.isBefore(start) && (hasPressure || hasPulse);
    }).toList()
      ..sort((CardioMeasurement a, CardioMeasurement b) => a.createdAt.compareTo(b.createdAt));
    final _WeeklyPressureSummary? summary = weekly.length < 2 ? null : _WeeklyPressureSummary.from(weekly);
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Text(widget.l10n.t('history_weekly_pressure_chart'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          if (weekly.length < 2)
            Text(widget.l10n.t('history_no_weekly_chart_data'))
          else ...<Widget>[
            _ChartLegend(l10n: widget.l10n),
            const SizedBox(height: 10),
            if (selected != null) _SelectedMeasurementInfo(measurement: selected!, l10n: widget.l10n),
            SizedBox(
              height: 240,
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (TapDownDetails details) => setState(() => selected = _nearestMeasurement(weekly, details.localPosition, constraints.biggest)),
                    child: CustomPaint(painter: _PressureChartPainter(weekly, widget.l10n), child: const SizedBox.expand()),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            if (summary != null) _WeeklySummaryView(summary: summary, l10n: widget.l10n),
          ],
        ]),
      ),
    );
  }

  CardioMeasurement _nearestMeasurement(List<CardioMeasurement> measurements, Offset position, Size size) {
    const double leftPadding = 34;
    const double rightPadding = 12;
    final double chartWidth = size.width - leftPadding - rightPadding;
    double xFor(int index) => measurements.length == 1 ? leftPadding : leftPadding + chartWidth * index / (measurements.length - 1);
    int nearest = 0;
    double bestDistance = double.infinity;
    for (int i = 0; i < measurements.length; i++) {
      final double distance = (position.dx - xFor(i)).abs();
      if (distance < bestDistance) {
        bestDistance = distance;
        nearest = i;
      }
    }
    return measurements[nearest];
  }
}

class _SelectedMeasurementInfo extends StatelessWidget {
  const _SelectedMeasurementInfo({required this.measurement, required this.l10n});

  final CardioMeasurement measurement;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final String pressure = measurement.averageSystolic == null || measurement.averageDiastolic == null
        ? l10n.t('common_not_recorded')
        : '${measurement.averageSystolic}/${measurement.averageDiastolic} mmHg';
    final String pulse = measurement.averageHeartRate == null ? l10n.t('common_not_recorded') : '${measurement.averageHeartRate} ${l10n.t('cardio_bpm_unit')}';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: const Color(0xFFEAF2FF), borderRadius: BorderRadius.circular(12)),
      child: Text('${_shortDateLabel(measurement.createdAt)} ${_timeLabel(measurement.createdAt)} · PA $pressure · Pulso $pulse', style: const TextStyle(fontWeight: FontWeight.w700)),
    );
  }
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: <Widget>[
        _LegendItem(color: _PressureChartPainter.systolicColor, label: l10n.t('history_systolic')),
        _LegendItem(color: _PressureChartPainter.diastolicColor, label: l10n.t('history_diastolic')),
        _LegendItem(color: _PressureChartPainter.pulseColor, label: l10n.t('history_pulse')),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
      Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
    ]);
  }
}

class _WeeklySummaryView extends StatelessWidget {
  const _WeeklySummaryView({required this.summary, required this.l10n});

  final _WeeklyPressureSummary summary;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final String lastPressure = summary.last.averageSystolic == null || summary.last.averageDiastolic == null
        ? l10n.t('common_not_recorded')
        : '${summary.last.averageSystolic}/${summary.last.averageDiastolic} mmHg';
    final String lastPulse = summary.last.averageHeartRate == null
        ? l10n.t('common_not_recorded')
        : '${summary.last.averageHeartRate} ${l10n.t('cardio_bpm_unit')}';
    final String weeklyAverage = summary.averageSystolic == null || summary.averageDiastolic == null
        ? l10n.t('common_not_recorded')
        : '${summary.averageSystolic}/${summary.averageDiastolic} mmHg';
    final String averagePulse = summary.averagePulse == null ? '' : ' · ${summary.averagePulse} ${l10n.t('cardio_bpm_unit')}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
      Text('${l10n.t('history_last_pressure')}: $lastPressure'),
      Text('${l10n.t('history_last_pulse')}: $lastPulse'),
      Text('${l10n.t('history_measurements_this_week')}: ${summary.count}'),
      Text('${l10n.t('history_weekly_average')}: $weeklyAverage$averagePulse'),
    ]);
  }
}

class _WeeklyPressureSummary {
  const _WeeklyPressureSummary({
    required this.last,
    required this.count,
    required this.averageSystolic,
    required this.averageDiastolic,
    required this.averagePulse,
  });

  final CardioMeasurement last;
  final int count;
  final int? averageSystolic;
  final int? averageDiastolic;
  final int? averagePulse;

  static _WeeklyPressureSummary from(List<CardioMeasurement> measurements) {
    int? average(Iterable<int?> values) {
      final List<int> valid = values.whereType<int>().toList();
      if (valid.isEmpty) return null;
      return (valid.reduce((int a, int b) => a + b) / valid.length).round();
    }

    return _WeeklyPressureSummary(
      last: measurements.last,
      count: measurements.length,
      averageSystolic: average(measurements.map((CardioMeasurement item) => item.averageSystolic)),
      averageDiastolic: average(measurements.map((CardioMeasurement item) => item.averageDiastolic)),
      averagePulse: average(measurements.map((CardioMeasurement item) => item.averageHeartRate)),
    );
  }
}

class _PressureChartPainter extends CustomPainter {
  const _PressureChartPainter(this.measurements, this.l10n);

  static const Color systolicColor = Color(0xFFE57373);
  static const Color diastolicColor = Color(0xFF4DB6AC);
  static const Color pulseColor = Color(0xFF9575CD);

  final List<CardioMeasurement> measurements;
  final AppLocalizations l10n;

  @override
  void paint(Canvas canvas, Size size) {
    const double leftPadding = 34;
    const double rightPadding = 12;
    const double topPadding = 18;
    const double bottomPadding = 40;
    final double chartWidth = size.width - leftPadding - rightPadding;
    final double chartHeight = size.height - topPadding - bottomPadding;
    final Rect chartRect = Rect.fromLTWH(leftPadding, topPadding, chartWidth, chartHeight);
    final Paint grid = Paint()..color = Colors.grey.withValues(alpha: 0.22)..strokeWidth = 1;
    final TextPainter textPainter = TextPainter(textDirection: TextDirection.ltr, textAlign: TextAlign.center);

    int minValue = 50;
    int maxValue = 200;
    final Iterable<int> values = measurements.expand((CardioMeasurement item) => <int?>[
      item.averageSystolic,
      item.averageDiastolic,
      item.averageHeartRate,
    ].whereType<int>());
    if (values.isNotEmpty) {
      minValue = (values.reduce((int a, int b) => a < b ? a : b) - 10).clamp(40, 220).toInt();
      maxValue = (values.reduce((int a, int b) => a > b ? a : b) + 10).clamp(60, 240).toInt();
      if (maxValue - minValue < 40) maxValue = minValue + 40;
    }

    double yFor(int value) => chartRect.bottom - ((value - minValue) / (maxValue - minValue) * chartRect.height);
    double xFor(int index) => measurements.length == 1 ? chartRect.left : chartRect.left + chartRect.width * index / (measurements.length - 1);

    for (int i = 0; i < 4; i++) {
      final double y = chartRect.top + chartRect.height * i / 3;
      canvas.drawLine(Offset(chartRect.left, y), Offset(chartRect.right, y), grid);
      final int labelValue = (maxValue - ((maxValue - minValue) * i / 3)).round();
      _paintText(canvas, textPainter, '$labelValue', Offset(0, y - 8), Colors.grey.shade600, 10, width: leftPadding - 6);
    }

    final bool showValueLabels = measurements.length <= 8;

    void drawSeries(int? Function(CardioMeasurement) read, Color color, {double labelOffset = -18}) {
      final Paint linePaint = Paint()..color = color..strokeWidth = 2.4..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
      final Paint pointPaint = Paint()..color = color..style = PaintingStyle.fill;
      final Path path = Path();
      bool started = false;
      for (int i = 0; i < measurements.length; i++) {
        final int? value = read(measurements[i]);
        if (value == null) continue;
        final Offset point = Offset(xFor(i), yFor(value));
        if (!started) {
          path.moveTo(point.dx, point.dy);
          started = true;
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      if (started) canvas.drawPath(path, linePaint);
      for (int i = 0; i < measurements.length; i++) {
        final int? value = read(measurements[i]);
        if (value == null) continue;
        final Offset point = Offset(xFor(i), yFor(value));
        canvas.drawCircle(point, 4.5, Paint()..color = Colors.white..style = PaintingStyle.fill);
        canvas.drawCircle(point, 4.5, Paint()..color = color..strokeWidth = 2..style = PaintingStyle.stroke);
        canvas.drawCircle(point, 2.3, pointPaint);
        if (showValueLabels) {
          _paintText(canvas, textPainter, '$value', Offset(point.dx - 15, point.dy + labelOffset), color, 10, width: 30);
        }
      }
    }

    drawSeries((CardioMeasurement item) => item.averageSystolic, systolicColor, labelOffset: -22);
    drawSeries((CardioMeasurement item) => item.averageDiastolic, diastolicColor, labelOffset: 8);
    drawSeries((CardioMeasurement item) => item.averageHeartRate, pulseColor, labelOffset: -8);

    DateTime? previousDay;
    final int labelStep = measurements.length <= 8 ? 1 : (measurements.length / 6).ceil();
    for (int i = 0; i < measurements.length; i++) {
      final DateTime date = measurements[i].createdAt;
      final DateTime day = DateTime(date.year, date.month, date.day);
      final bool dayChanged = previousDay == null || day != previousDay;
      final bool sampled = i == 0 || i == measurements.length - 1 || i % labelStep == 0;
      if (dayChanged || sampled) {
        _paintText(canvas, textPainter, _shortDateLabel(date), Offset(xFor(i) - 22, chartRect.bottom + 8), Colors.grey.shade700, 10, width: 44);
        if (measurements.length <= 10) {
          _paintText(canvas, textPainter, _timeLabel(date), Offset(xFor(i) - 22, chartRect.bottom + 22), Colors.grey.shade500, 9, width: 44);
        }
      }
      previousDay = day;
    }
  }

  void _paintText(Canvas canvas, TextPainter textPainter, String text, Offset offset, Color color, double fontSize, {required double width}) {
    textPainter.text = TextSpan(text: text, style: TextStyle(color: color, fontSize: fontSize, fontWeight: FontWeight.w600));
    textPainter.layout(minWidth: 0, maxWidth: width);
    textPainter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _PressureChartPainter oldDelegate) => oldDelegate.measurements != measurements || oldDelegate.l10n.locale != l10n.locale;
}

String _shortDateLabel(DateTime value) => '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}';

String _timeLabel(DateTime value) => '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

String _dayLabel(DateTime value, AppLocalizations l10n) {
  final bool isEnglish = l10n.locale.languageCode == 'en';
  final List<String> weekdays = isEnglish
      ? <String>['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']
      : <String>['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];
  final List<String> months = isEnglish
      ? <String>['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December']
      : <String>['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
  if (isEnglish) return '${weekdays[value.weekday - 1]}, ${months[value.month - 1]} ${value.day}';
  return '${weekdays[value.weekday - 1]} ${value.day} de ${months[value.month - 1]}';
}


String _shortDayLabel(DateTime value, AppLocalizations l10n) {
  final bool isEnglish = l10n.locale.languageCode == 'en';
  final List<String> weekdays = isEnglish
      ? <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
      : <String>['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  return '${weekdays[value.weekday - 1]} ${value.day}';
}

class CardiovascularSettingsPage extends StatelessWidget {
  const CardiovascularSettingsPage({super.key});
  static const String routeName = '/cardio/settings';

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final CardiovascularCubit cubit = context.watch<CardiovascularCubit>();
    final CardioSettings settings = cubit.state.settings;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('cardio_reminders'))),
      body: Column(
        children: <Widget>[
          SwitchListTile(
            value: settings.remindersEnabled,
            title: Text(l10n.t('cardio_reminders_enable')),
            onChanged: (bool value) => cubit.saveSettings(
              settings.copyWith(remindersEnabled: value),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l10n.t('cardio_reminders_help')),
          ),
        ],
      ),
    );
  }
}
