import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/presentation/home_screen.dart';
import '../../../../features/alert_tests/presentation/automatic_alert_launcher.dart';
import '../../../../features/face_test/presentation/pages/face_test_page.dart';
import '../../domain/entities/cardio_models.dart';
import '../cubit/cardiovascular_cubit.dart';

String bpLabel(BloodPressureCategory c) => switch (c) {
  BloodPressureCategory.notRecorded => 'no registrada',
  BloodPressureCategory.normal => 'lectura normal',
  BloodPressureCategory.elevated => 'lectura compatible con presión elevada',
  BloodPressureCategory.stage1 => 'lectura compatible con hipertensión etapa 1',
  BloodPressureCategory.stage2 => 'lectura compatible con hipertensión etapa 2',
  BloodPressureCategory.severe => 'lectura severamente elevada',
};

String hrLabel(HeartRateCategory c) => switch (c) {
  HeartRateCategory.notRecorded => 'no registrada',
  HeartRateCategory.normal => 'normal',
  HeartRateCategory.low => 'frecuencia baja',
  HeartRateCategory.high => 'frecuencia elevada',
  HeartRateCategory.veryLow => 'frecuencia muy baja',
  HeartRateCategory.veryHigh => 'frecuencia muy elevada',
};

String statusLabel(CardiovascularStatus s) => switch (s) {
  CardiovascularStatus.notRecorded => 'sin datos',
  CardiovascularStatus.normal => 'normal',
  CardiovascularStatus.suspicion => 'sospecha',
  CardiovascularStatus.highRisk => 'riesgo máximo',
};

String alertLabel(AlertLevel a) => switch (a) {
  AlertLevel.neutral => 'sin datos suficientes',
  AlertLevel.green => 'verde',
  AlertLevel.yellow => 'amarillo',
  AlertLevel.amber => 'ámbar',
  AlertLevel.red => 'rojo',
  AlertLevel.critical => 'crítico',
};

String sourceLabel(String source) => switch (source) {
  'upper_arm_cuff' => 'Tensiómetro de brazo',
  'wrist_cuff' => 'Tensiómetro de muñeca',
  'other' => 'Otro / manual',
  _ => 'No especificado',
};

String qualityFlagLabel(String qualityFlag) => switch (qualityFlag) {
  'two_readings' => 'Dos mediciones',
  'single_reading' => 'Medición única',
  'missing_bp' => 'Presión no registrada',
  _ => 'Calidad no especificada',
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

String resultMessage(CardioMeasurement m) {
  if (m.cardiovascularStatus == CardiovascularStatus.notRecorded) {
    return 'No hay datos suficientes para clasificar el registro. Puedes guardar el registro o ingresar presión arterial y frecuencia cardiaca.';
  }
  if (m.bloodPressureCategory == BloodPressureCategory.severe) {
    return 'Lectura severamente elevada. Repite la medición después de 1 minuto. Si se mantiene alta, realiza el test FAST y considera contactar a un profesional de salud.';
  }
  if (m.cardiovascularStatus == CardiovascularStatus.highRisk) {
    return 'Se detectó una alteración cardiovascular importante. La medición fue guardada y se recomienda realizar el test FAST ahora.';
  }
  if (m.cardiovascularStatus == CardiovascularStatus.suspicion) {
    return 'Se detectó una variación en tus valores cardiovasculares. Mantén el seguimiento y vuelve a registrar tu medición en el horario recomendado.';
  }
  return 'Registro dentro de rango esperado. Tu medición fue guardada correctamente.';
}

class CardiovascularHomePage extends StatelessWidget {
  const CardiovascularHomePage({super.key});
  static const String routeName = '/cardio';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Monitoreo cardiovascular')),
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Este registro no diagnostica un ACV, hipertensión ni una enfermedad cardiaca. Sirve como monitoreo preventivo y puede activar el test FAST ante valores alterados.',
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.pushNamed(context, BloodPressureEntryPage.routeName),
            child: const Text('Registrar medición'),
          ),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, CardiovascularHistoryPage.routeName),
            child: const Text('Ver historial'),
          ),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, CardiovascularSettingsPage.routeName),
            child: const Text('Recordatorios'),
          ),
        ],
      ),
    ),
  );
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
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Recordatorio cardiovascular: todavía no registraste presión arterial y frecuencia cardiaca hoy. Te volveremos a recordar cada 1 hora mientras falte el registro.',
        ),
        duration: Duration(seconds: 6),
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
    final CardiovascularCubit cubit = context.read<CardiovascularCubit>();
    return PopScope(
      canPop: !widget.args.isDailyRequired,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.args.isDailyRequired,
          title: Text(widget.args.isDailyRequired ? 'Presión arterial diaria' : 'Registro manual'),
        ),
        body: SingleChildScrollView(
          child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: <Widget>[
              TextField(
                controller: c[0],
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Sistólica 1'),
              ),
              TextField(
                controller: c[1],
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Diastólica 1'),
              ),
              TextField(
                controller: c[2],
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Frecuencia cardiaca 1'),
              ),
              Row(
                children: <Widget>[
                  FilledButton(
                    onPressed: startTimer,
                    child: const Text('Iniciar temporizador de 1 minuto'),
                  ),
                  const SizedBox(width: 8),
                  Text(timerDone ? 'Puedes realizar la segunda medición' : '$seconds'),
                ],
              ),
              CheckboxListTile(
                value: skipSecond,
                title: const Text('Omitir segunda medición'),
                onChanged: (bool? value) async {
                  if (value == true) {
                    final bool? ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        content: const Text(
                          'Se guardará como medición única. Para mayor calidad se recomiendan dos mediciones.',
                        ),
                        actions: <Widget>[
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Omitir'),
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
                  decoration: const InputDecoration(labelText: 'Sistólica 2'),
                ),
                TextField(
                  enabled: timerDone,
                  controller: c[4],
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Diastólica 2'),
                ),
                TextField(
                  enabled: timerDone,
                  controller: c[5],
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Frecuencia cardiaca 2'),
                ),
              ],
              DropdownButtonFormField<String>(
                value: source,
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: 'upper_arm_cuff', child: Text('Tensiómetro de brazo')),
                  DropdownMenuItem(value: 'wrist_cuff', child: Text('Tensiómetro de muñeca')),
                  DropdownMenuItem(value: 'other', child: Text('Otro / manual')),
                  DropdownMenuItem(value: 'unspecified', child: Text('No especificado')),
                ],
                onChanged: (String? value) => setState(() => source = value ?? 'unspecified'),
              ),
              TextField(
                controller: c[6],
                decoration: const InputDecoration(labelText: 'Observación opcional'),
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
                      const SnackBar(content: Text('El valor ingresado está fuera del rango esperado.')),
                    );
                    return;
                  }
                  if (widget.args.isDailyRequired && (s1 == null || d1 == null)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('La presión sistólica y diastólica son obligatorias.')),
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
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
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
                        reason: 'presión arterial anómala',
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
                child: const Text('Guardar'),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Resultado cardiovascular')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Presión arterial: ${measurement.averageSystolic == null || measurement.averageDiastolic == null ? 'no registrada' : '${measurement.averageSystolic}/${measurement.averageDiastolic} mmHg'}',
            ),
            Text(
              'Frecuencia cardiaca: ${measurement.averageHeartRate == null ? 'no registrada' : '${measurement.averageHeartRate} lpm'}',
            ),
            Text('Categoría presión: ${bpLabel(measurement.bloodPressureCategory)}'),
            Text('Categoría frecuencia: ${hrLabel(measurement.heartRateCategory)}'),
            Text('Estado cardiovascular: ${statusLabel(measurement.cardiovascularStatus)}'),
            Text('Semáforo: ${alertLabel(measurement.alertLevel)}'),
            const SizedBox(height: 8),
            Text(resultMessage(measurement)),
            const SizedBox(height: 8),
            const Text(
              'Este registro no diagnostica un ACV, hipertensión ni una enfermedad cardiaca. Sirve como monitoreo preventivo y puede activar el test FAST ante valores alterados.',
            ),
            const SizedBox(height: 8),
            if (measurement.fastRecommended)
              FilledButton(
                onPressed: () => Navigator.pushNamed(context, FaceTestPage.routeName),
                child: const Text('Realizar test FAST'),
              )
            else
              TextButton(
                onPressed: () => Navigator.pushNamed(context, FaceTestPage.routeName),
                child: const Text('Realizar FAST de todos modos'),
              ),
            TextButton(
              onPressed: () => Navigator.pushNamed(context, CardiovascularHistoryPage.routeName),
              child: const Text('Ver historial'),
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
    final List<CardioMeasurement> history = context.watch<CardiovascularCubit>().state.history;
    return Scaffold(
      appBar: AppBar(title: const Text('Historial cardiovascular')),
      body: history.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Todavía no hay mediciones registradas.',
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
                    ? 'No registrada'
                    : '${measurement.averageSystolic}/${measurement.averageDiastolic} mmHg';
                final String heartRate = measurement.averageHeartRate == null
                    ? 'No registrada'
                    : '${measurement.averageHeartRate} lpm';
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
                        Text('Presión arterial: $bloodPressure'),
                        Text('Frecuencia cardiaca: $heartRate'),
                        const SizedBox(height: 8),
                        Text('Estado: ${statusLabel(measurement.cardiovascularStatus)}'),
                        Text('Semáforo: ${alertLabel(measurement.alertLevel)}'),
                        Text('Fuente: ${sourceLabel(measurement.source)}'),
                        Text('Calidad del registro: ${qualityFlagLabel(measurement.qualityFlag)}'),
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
    final CardiovascularCubit cubit = context.watch<CardiovascularCubit>();
    final CardioSettings settings = cubit.state.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Recordatorios')),
      body: Column(
        children: <Widget>[
          SwitchListTile(
            value: settings.remindersEnabled,
            title: const Text('Activar recordatorios'),
            onChanged: (bool value) => cubit.saveSettings(
              settings.copyWith(remindersEnabled: value),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Los recordatorios se programan cada 1 hora mientras falte el registro del día. Si no aparecen, revisa que el permiso de notificaciones esté habilitado en Android/iOS.',
            ),
          ),
        ],
      ),
    );
  }
}
