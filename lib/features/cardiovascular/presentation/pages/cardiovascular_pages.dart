import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/app_localizations.dart';
import '../../../../core/presentation/home_screen.dart';
import '../../../../features/alert_tests/presentation/automatic_alert_launcher.dart';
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
                    final bool anomalous =
                        measurement.cardiovascularStatus == CardiovascularStatus.suspicion ||
                        measurement.cardiovascularStatus == CardiovascularStatus.highRisk;
                    if (anomalous) {
                      await AutomaticAlertLauncher.show(
                        context,
                        reason: l10n.t('alert_reason_abnormal_bp'),
                      );
                    }
                    if (context.mounted) {
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        HomeScreen.routeName,
                        (Route<dynamic> route) => false,
                      );
                    }
                    return;
                  }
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
    final List<CardioMeasurement> history = context.watch<CardiovascularCubit>().state.history;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('cardio_history_title'))),
      body: history.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.t('cardio_history_empty'),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: history.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (BuildContext context, int index) {
                final CardioMeasurement measurement = history[index];
                final String bloodPressure = measurement.averageSystolic == null ||
                        measurement.averageDiastolic == null
                    ? l10n.t('common_not_recorded')
                    : '${measurement.averageSystolic}/${measurement.averageDiastolic} mmHg';
                final String heartRate = measurement.averageHeartRate == null
                    ? l10n.t('common_not_recorded')
                    : '${measurement.averageHeartRate} ${l10n.t('cardio_bpm_unit')}';
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.circle,
                              size: 14,
                              color: alertColor(measurement.alertLevel),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                measurementDateLabel(measurement.createdAt),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text('${l10n.t('cardio_blood_pressure')}: $bloodPressure'),
                        Text('${l10n.t('cardio_heart_rate')}: $heartRate'),
                        const SizedBox(height: 8),
                        Text('${l10n.t('cardio_state')}: ${statusLabel(l10n, measurement.cardiovascularStatus)}'),
                        Text('${l10n.t('cardio_alert_level')}: ${alertLabel(l10n, measurement.alertLevel)}'),
                        Text('${l10n.t('cardio_source')}: ${sourceLabel(l10n, measurement.source)}'),
                        Text('${l10n.t('cardio_quality')}: ${qualityFlagLabel(l10n, measurement.qualityFlag)}'),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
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
