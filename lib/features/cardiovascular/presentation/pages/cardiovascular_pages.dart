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

class CardiovascularHistoryPage extends StatefulWidget {
  const CardiovascularHistoryPage({super.key});
  static const String routeName = '/cardio/history';

  @override
  State<CardiovascularHistoryPage> createState() => _CardiovascularHistoryPageState();
}

class _CardiovascularHistoryPageState extends State<CardiovascularHistoryPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CardiovascularCubit>().loadHistory();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final CardiovascularState state = context.watch<CardiovascularCubit>().state;
    final List<CardioMeasurement> history = state.history;
    final List<FastHistoryEntry> fastHistory = state.fastHistory;
    final List<_HistoryDay> days = _buildHistoryDays(history, fastHistory);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('cardio_history_title'))),
      body: history.isEmpty && fastHistory.isEmpty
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
              itemCount: days.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (BuildContext context, int index) {
                if (index == 0) return _WeeklyPressureChart(measurements: history);
                return _HistoryDayCard(day: days[index - 1], l10n: l10n);
              },
            ),
    );
  }
}

List<_HistoryDay> _buildHistoryDays(List<CardioMeasurement> measurements, List<FastHistoryEntry> fastEntries) {
  final Map<DateTime, _HistoryDay> grouped = <DateTime, _HistoryDay>{};
  DateTime key(DateTime date) => DateTime(date.year, date.month, date.day);
  for (final CardioMeasurement measurement in measurements) {
    grouped.putIfAbsent(key(measurement.createdAt), () => _HistoryDay(date: key(measurement.createdAt)))
      .measurements
      .add(measurement);
  }
  for (final FastHistoryEntry entry in fastEntries) {
    grouped.putIfAbsent(key(entry.createdAt), () => _HistoryDay(date: key(entry.createdAt))).fastEntries.add(entry);
  }
  final List<_HistoryDay> days = grouped.values.toList()..sort((a, b) => b.date.compareTo(a.date));
  for (final _HistoryDay day in days) {
    day.measurements.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    day.fastEntries.sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }
  return days;
}

class _HistoryDay {
  _HistoryDay({required this.date});
  final DateTime date;
  final List<CardioMeasurement> measurements = <CardioMeasurement>[];
  final List<FastHistoryEntry> fastEntries = <FastHistoryEntry>[];
}

class _HistoryDayCard extends StatelessWidget {
  const _HistoryDayCard({required this.day, required this.l10n});
  final _HistoryDay day;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(_dayLabel(l10n, day.date), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ...day.measurements.map((CardioMeasurement measurement) => _PressureHistoryTile(measurement: measurement, l10n: l10n)),
            const SizedBox(height: 8),
            _FastDailySummary(entries: day.fastEntries, l10n: l10n),
          ],
        ),
      ),
    );
  }
}

class _PressureHistoryTile extends StatelessWidget {
  const _PressureHistoryTile({required this.measurement, required this.l10n});
  final CardioMeasurement measurement;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final _DayPartStyle style = _styleForHour(measurement.createdAt.hour);
    final String bloodPressure = measurement.averageSystolic == null || measurement.averageDiastolic == null
        ? l10n.t('common_not_recorded')
        : '${measurement.averageSystolic}/${measurement.averageDiastolic} mmHg';
    final String heartRate = measurement.averageHeartRate == null
        ? l10n.t('common_not_recorded')
        : '${measurement.averageHeartRate} ${l10n.t('cardio_bpm_unit')}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: style.color, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: <Widget>[
          Icon(style.icon, color: style.iconColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('${_timeLabel(measurement.createdAt)} · ${l10n.t('cardio_blood_pressure')}: $bloodPressure'),
                Text('${l10n.t('cardio_heart_rate')}: $heartRate'),
                Text('${l10n.t('cardio_state')}: ${statusLabel(l10n, measurement.cardiovascularStatus)}'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FastDailySummary extends StatelessWidget {
  const _FastDailySummary({required this.entries, required this.l10n});
  final List<FastHistoryEntry> entries;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final double average = entries.isEmpty ? 0 : entries.map((e) => e.finalScore).reduce((a, b) => a + b) / entries.length;
    final Color color = entries.isEmpty ? Colors.grey.shade200 : _fastColor(average);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withOpacity(0.16), borderRadius: BorderRadius.circular(14), border: Border.all(color: color)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.t('cardio_fast_day'), style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          for (final FastModuleType module in FastModuleType.values) Text(_moduleSummary(l10n, module, entries)),
        ],
      ),
    );
  }
}

class _WeeklyPressureChart extends StatelessWidget {
  const _WeeklyPressureChart({required this.measurements});
  final List<CardioMeasurement> measurements;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final List<CardioMeasurement> week = measurements
        .where((CardioMeasurement m) =>
            m.averageSystolic != null &&
            m.averageDiastolic != null &&
            now.difference(m.createdAt).inDays < 7)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Text(AppLocalizations.of(context).t('cardio_weekly_chart_title'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          if (week.length < 2)
            Text(AppLocalizations.of(context).t('cardio_weekly_chart_empty'))
          else
            Column(
              children: <Widget>[
                SizedBox(height: 150, width: double.infinity, child: CustomPaint(painter: _PressureChartPainter(week))),
                const SizedBox(height: 8),
                _PressureChartLegend(l10n: AppLocalizations.of(context)),
              ],
            ),
        ]),
      ),
    );
  }
}


class _PressureChartLegend extends StatelessWidget {
  const _PressureChartLegend({required this.l10n});
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        _LegendDot(color: Colors.blue, label: l10n.t('cardio_systolic_short')),
        const SizedBox(width: 16),
        _LegendDot(color: Colors.deepPurple, label: l10n.t('cardio_diastolic_short')),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(Icons.circle, size: 10, color: color),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _PressureChartPainter extends CustomPainter {
  _PressureChartPainter(this.measurements);
  final List<CardioMeasurement> measurements;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint linePaint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final Paint pointPaint = Paint()..color = Colors.blueAccent;
    final Paint diastolicLinePaint = Paint()
      ..color = Colors.deepPurple
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final Paint diastolicPointPaint = Paint()..color = Colors.deepPurpleAccent;
    final List<int> systolicValues = measurements.map((CardioMeasurement e) => e.averageSystolic!).toList();
    final List<int> diastolicValues = measurements.map((CardioMeasurement e) => e.averageDiastolic!).toList();
    final List<int> values = <int>[...systolicValues, ...diastolicValues];
    final int minValue = values.reduce((int a, int b) => a < b ? a : b) - 10;
    final int maxValue = values.reduce((int a, int b) => a > b ? a : b) + 10;
    Offset point(List<int> series, int index) {
      final double x = measurements.length == 1 ? size.width / 2 : (size.width / (measurements.length - 1)) * index;
      final double normalized = (series[index] - minValue) / (maxValue - minValue);
      return Offset(x, size.height - (normalized * size.height));
    }

    void drawSeries(List<int> series, Paint seriesLinePaint, Paint seriesPointPaint) {
      final Path path = Path()..moveTo(point(series, 0).dx, point(series, 0).dy);
      for (int i = 1; i < measurements.length; i++) {
        path.lineTo(point(series, i).dx, point(series, i).dy);
      }
      canvas.drawPath(path, seriesLinePaint);
      for (int i = 0; i < measurements.length; i++) {
        canvas.drawCircle(point(series, i), 4, seriesPointPaint);
      }
    }

    drawSeries(systolicValues, linePaint, pointPaint);
    drawSeries(diastolicValues, diastolicLinePaint, diastolicPointPaint);
  }

  @override
  bool shouldRepaint(covariant _PressureChartPainter oldDelegate) => oldDelegate.measurements != measurements;
}

class _DayPartStyle {
  const _DayPartStyle({required this.icon, required this.color, required this.iconColor});
  final IconData icon;
  final Color color;
  final Color iconColor;
}

_DayPartStyle _styleForHour(int hour) {
  if (hour >= 6 && hour < 12) {
    return _DayPartStyle(icon: Icons.wb_sunny_outlined, color: Colors.yellow.shade50, iconColor: Colors.orange);
  }
  if (hour >= 12 && hour < 19) {
    return _DayPartStyle(icon: Icons.wb_twilight_outlined, color: Colors.orange.shade50, iconColor: Colors.deepOrange);
  }
  return _DayPartStyle(icon: Icons.nightlight_round, color: Colors.indigo.shade50, iconColor: Colors.indigo);
}

Color _fastColor(double score) {
  if (score >= 70) return alertColor(AlertLevel.red);
  if (score >= 40) return alertColor(AlertLevel.amber);
  return alertColor(AlertLevel.green);
}

String _moduleSummary(AppLocalizations l10n, FastModuleType module, List<FastHistoryEntry> entries) {
  final List<FastHistoryEntry> scoped = entries.where((FastHistoryEntry e) => e.module == module).toList();
  final String label = switch (module) {
    FastModuleType.face => 'Face',
    FastModuleType.arm => 'Arm',
    FastModuleType.speech => 'Speech',
  };
  if (scoped.isEmpty) return '$label: ${l10n.t('cardio_fast_no_record')}';
  final double min = scoped.map((FastHistoryEntry e) => e.percentage).reduce((double a, double b) => a < b ? a : b);
  final double max = scoped.map((FastHistoryEntry e) => e.percentage).reduce((double a, double b) => a > b ? a : b);
  return l10n.t('cardio_fast_min_max').replaceAll('{module}', label).replaceAll('{min}', min.toStringAsFixed(0)).replaceAll('{max}', max.toStringAsFixed(0));
}

String _timeLabel(DateTime value) => '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

String _dayLabel(AppLocalizations l10n, DateTime date) {
  final bool isEnglish = l10n.locale.languageCode == 'en';
  const List<String> spanishWeekdays = <String>['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];
  const List<String> englishWeekdays = <String>['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  const List<String> spanishMonths = <String>[
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];
  const List<String> englishMonths = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final String weekday = (isEnglish ? englishWeekdays : spanishWeekdays)[date.weekday - 1];
  final String month = (isEnglish ? englishMonths : spanishMonths)[date.month - 1];
  return isEnglish ? '$weekday, $month ${date.day}' : '$weekday ${date.day} de $month';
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
