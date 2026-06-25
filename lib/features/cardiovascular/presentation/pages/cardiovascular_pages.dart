import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/utils/fast_visual_preferences.dart';
import '../../../../core/presentation/home_screen.dart';
import '../../../../features/alert_tests/presentation/automatic_alert_launcher.dart';
import '../../../../features/alert_tests/domain/alert_test_models.dart';
import '../../../../features/face_test/presentation/pages/face_test_page.dart';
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
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('cardio_result_title'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${l10n.t('cardio_blood_pressure')}: ${measurement.averageSystolic == null || measurement.averageDiastolic == null ? l10n.t('common_not_recorded') : '${measurement.averageSystolic}/${measurement.averageDiastolic} mmHg'}',
            ),
            Text(
              '${l10n.t('cardio_heart_rate')}: ${measurement.averageHeartRate == null ? l10n.t('common_not_recorded') : '${measurement.averageHeartRate} ${l10n.t('cardio_bpm_unit')}'}',
            ),
            Text('${l10n.t('cardio_bp_category')}: ${bpLabel(l10n, measurement.bloodPressureCategory)}'),
            Text('${l10n.t('cardio_hr_category')}: ${hrLabel(l10n, measurement.heartRateCategory)}'),
            Text('${l10n.t('cardio_status')}: ${statusLabel(l10n, measurement.cardiovascularStatus)}'),
            Text('${l10n.t('cardio_alert_level')}: ${alertLabel(l10n, measurement.alertLevel)}'),
            const SizedBox(height: 8),
            Text(resultMessage(l10n, measurement)),
            const SizedBox(height: 8),
            Text(l10n.t('cardio_disclaimer')),
            const SizedBox(height: 8),
            if (measurement.fastRecommended)
              FilledButton(
                onPressed: () => Navigator.pushNamed(context, FaceTestPage.routeName),
                child: Text(l10n.t('cardio_run_fast')),
              )
            else
              TextButton(
                onPressed: () => Navigator.pushNamed(context, FaceTestPage.routeName),
                child: Text(l10n.t('cardio_run_fast_anyway')),
              ),
            TextButton(
              onPressed: () => Navigator.pushNamed(context, CardiovascularHistoryPage.routeName),
              child: Text(l10n.t('cardio_view_history')),
            ),
          ],
        ),
      ),
    );
  }
}


class CardiovascularHistoryPage extends StatelessWidget {
  const CardiovascularHistoryPage({super.key});
  static const String routeName = '/cardio/history';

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
                child: Text(l10n.t('cardio_history_empty'), textAlign: TextAlign.center),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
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

  Map<DateTime, _DailyHistory> _groupHistory(
    List<CardioMeasurement> pressureHistory,
    List<FastHistoryRecord> fastHistory,
    List<FastFinalHistoryRecord> finalFastHistory,
  ) {
    final Map<DateTime, _DailyHistory> grouped = <DateTime, _DailyHistory>{};
    DateTime key(DateTime value) => DateTime(value.year, value.month, value.day);
    for (final CardioMeasurement measurement in pressureHistory) {
      (grouped[key(measurement.createdAt)] ??= _DailyHistory()).pressures.add(measurement);
    }
    for (final FastHistoryRecord record in fastHistory) {
      (grouped[key(record.createdAt)] ??= _DailyHistory()).fast.add(record);
    }
    for (final FastFinalHistoryRecord record in finalFastHistory) {
      (grouped[key(record.createdAt)] ??= _DailyHistory()).finalFast.add(record);
    }
    for (final _DailyHistory history in grouped.values) {
      history.pressures.sort((CardioMeasurement a, CardioMeasurement b) => a.createdAt.compareTo(b.createdAt));
      history.fast.sort((FastHistoryRecord a, FastHistoryRecord b) => a.createdAt.compareTo(b.createdAt));
      history.finalFast.sort((FastFinalHistoryRecord a, FastFinalHistoryRecord b) => a.createdAt.compareTo(b.createdAt));
    }
    return grouped;
  }
}

class _DailyHistory {
  final List<CardioMeasurement> pressures = <CardioMeasurement>[];
  final List<FastHistoryRecord> fast = <FastHistoryRecord>[];
  final List<FastFinalHistoryRecord> finalFast = <FastFinalHistoryRecord>[];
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
            for (final CardioMeasurement measurement in history.pressures) ...<Widget>[
              _PressureHistoryCard(measurement: measurement, l10n: l10n),
              const SizedBox(height: 10),
            ],
            _FastDaySummary(records: history.fast, finalRecords: history.finalFast, l10n: l10n),
          ],
        ),
      ),
    );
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

class _FastDaySummary extends StatelessWidget {
  const _FastDaySummary({required this.records, required this.finalRecords, required this.l10n});

  final List<FastHistoryRecord> records;
  final List<FastFinalHistoryRecord> finalRecords;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final bool hasRecords = records.isNotEmpty;
    // Visual daily average for the history card. The clinical final FAST result,
    // when available from a complete FAST flow, is stored separately in finalRecords.
    final double average = hasRecords ? records.map((FastHistoryRecord e) => e.score).reduce((double a, double b) => a + b) / records.length : 0;
    final FastFinalHistoryRecord? finalRecord = finalRecords.isEmpty ? null : finalRecords.last;
    final double colorScore = finalRecord?.finalScore ?? average;
    final Color color = !hasRecords && finalRecord == null ? Colors.grey : colorScore >= 70 ? const Color(0xFFD32F2F) : colorScore >= 40 ? const Color(0xFFE09F00) : const Color(0xFF238636);
    return Card(
      elevation: 0,
      color: color.withValues(alpha: 0.09),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: color.withValues(alpha: 0.35))),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Row(children: <Widget>[
            Icon(Icons.fact_check_outlined, color: color),
            const SizedBox(width: 8),
            Text(l10n.t('history_fast_day'), style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 16)),
            const Spacer(),
            if (hasRecords) Text('${l10n.t('history_average')} ${average.toStringAsFixed(0)}%', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 10),
          if (!hasRecords && finalRecord == null) Text(l10n.t('history_no_record')) else if (finalRecord != null) Text('${l10n.t('result_score')}: ${finalRecord.finalScore.toStringAsFixed(0)}% · ${l10n.t(finalRecord.category)}'),
          for (final FastModule module in FastModule.values) _FastModuleSummaryLine(module: module, records: records.where((FastHistoryRecord e) => e.module == module).toList(), l10n: l10n),
        ]),
      ),
    );
  }
}

class _FastModuleSummaryLine extends StatelessWidget {
  const _FastModuleSummaryLine({required this.module, required this.records, required this.l10n});
  final FastModule module;
  final List<FastHistoryRecord> records;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final String label = switch (module) { FastModule.face => 'Face / F', FastModule.arm => 'Arm / A', FastModule.speech => 'Speech / S' };
    if (records.isEmpty) return Text('$label: ${l10n.t('history_no_record')}');
    final double min = records.map((FastHistoryRecord e) => e.score).reduce((double a, double b) => a < b ? a : b);
    final double max = records.map((FastHistoryRecord e) => e.score).reduce((double a, double b) => a > b ? a : b);
    final FastVisualStatus visualStatus = records
        .map((FastHistoryRecord e) => e.visualStatus ?? getIt<FastVisualPreferences>().statusForScore(e.score))
        .reduce((FastVisualStatus a, FastVisualStatus b) => a.index > b.index ? a : b);
    final String statusLabel = switch (visualStatus) {
      FastVisualStatus.none => l10n.t('home_status_pending'),
      FastVisualStatus.healthy => l10n.t('home_status_healthy'),
      FastVisualStatus.suspicion => l10n.t('home_status_suspicion'),
      FastVisualStatus.highRisk => l10n.t('home_status_high'),
    };
    final String times = records.map((FastHistoryRecord e) => _timeLabel(e.createdAt)).join(', ');
    return Text('$label: $statusLabel · ${l10n.t('history_minimum')} ${min.toStringAsFixed(0)}% / ${l10n.t('history_maximum')} ${max.toStringAsFixed(0)}% · $times');
  }
}


class _WeeklyPressureChart extends StatelessWidget {
  const _WeeklyPressureChart({required this.measurements, required this.l10n});

  final List<CardioMeasurement> measurements;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final DateTime start = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
    final List<CardioMeasurement> weekly = measurements.where((CardioMeasurement item) {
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
          Text(l10n.t('history_weekly_pressure_chart'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          if (weekly.length < 2)
            Text(l10n.t('history_no_weekly_chart_data'))
          else ...<Widget>[
            _ChartLegend(l10n: l10n),
            const SizedBox(height: 10),
            SizedBox(height: 220, child: CustomPaint(painter: _PressureChartPainter(weekly, l10n), child: const SizedBox.expand())),
            const SizedBox(height: 14),
            if (summary != null) _WeeklySummaryView(summary: summary, l10n: l10n),
          ],
        ]),
      ),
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
        _paintText(canvas, textPainter, '$value', Offset(point.dx - 15, point.dy + labelOffset), color, 10, width: 30);
      }
    }

    drawSeries((CardioMeasurement item) => item.averageSystolic, systolicColor, labelOffset: -22);
    drawSeries((CardioMeasurement item) => item.averageDiastolic, diastolicColor, labelOffset: 8);
    drawSeries((CardioMeasurement item) => item.averageHeartRate, pulseColor, labelOffset: -8);

    for (int i = 0; i < measurements.length; i++) {
      final DateTime date = measurements[i].createdAt;
      _paintText(canvas, textPainter, _shortDayLabel(date, l10n), Offset(xFor(i) - 22, chartRect.bottom + 12), Colors.grey.shade700, 10, width: 44);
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
