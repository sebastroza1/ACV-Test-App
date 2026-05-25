import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../features/face_test/presentation/pages/face_test_page.dart';
import '../../domain/entities/cardio_models.dart';
import '../cubit/cardiovascular_cubit.dart';

const Map<String, String> symptomLabels = <String, String>{
  'facial_droop': 'Caída facial',
  'arm_weakness': 'Debilidad en un brazo',
  'speech_difficulty': 'Dificultad para hablar',
  'vision_change': 'Visión alterada',
  'balance_loss': 'Mareo fuerte o pérdida de equilibrio',
  'chest_pain': 'Dolor de pecho',
  'shortness_breath': 'Falta de aire',
  'numbness_weakness': 'Debilidad/adormecimiento',
  'none': 'Ninguno',
};

String bloodPressureCategoryLabel(BloodPressureCategory c) => switch (c) {
  BloodPressureCategory.notRecorded => 'no registrada',
  BloodPressureCategory.normal => 'normal',
  BloodPressureCategory.elevated => 'elevada',
  BloodPressureCategory.stage1 => 'lectura compatible con hipertensión etapa 1',
  BloodPressureCategory.stage2 => 'lectura compatible con hipertensión etapa 2',
  BloodPressureCategory.severe => 'lectura severamente elevada',
};

String heartRateCategoryLabel(HeartRateCategory c) => switch (c) {
  HeartRateCategory.notRecorded => 'no registrada',
  HeartRateCategory.normal => 'normal',
  HeartRateCategory.possibleBradycardia => 'posible bradicardia en reposo',
  HeartRateCategory.possibleTachycardia => 'posible taquicardia en reposo',
};

String alertLevelLabel(AlertLevel a) => switch (a) {
  AlertLevel.neutral => 'sin datos suficientes',
  AlertLevel.green => 'verde',
  AlertLevel.yellow => 'amarillo',
  AlertLevel.amber => 'ámbar',
  AlertLevel.red => 'rojo',
  AlertLevel.critical => 'rojo crítico',
};

String rhythmLabel(RhythmStatus r) => switch (r) {
  RhythmStatus.regular => 'regular',
  RhythmStatus.irregular => 'irregular reportado',
  RhythmStatus.unknown => 'no sé',
};

class CardiovascularHomePage extends StatelessWidget {
  const CardiovascularHomePage({super.key});
  static const String routeName = '/cardio';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Monitoreo cardiovascular')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Este registro no diagnostica un ACV. Sirve para monitorear señales cardiovasculares y activar el test FAST si se detectan valores anómalos o síntomas.',
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.pushNamed(context, BloodPressureEntryPage.routeName),
              child: const Text('Entendido, registrar presión'),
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
}

class BloodPressureEntryPage extends StatefulWidget {
  const BloodPressureEntryPage({super.key});
  static const String routeName = '/cardio/entry';

  @override
  State<BloodPressureEntryPage> createState() => _BloodPressureEntryPageState();
}

class _BloodPressureEntryPageState extends State<BloodPressureEntryPage> {
  final List<TextEditingController> controllers = List<TextEditingController>.generate(
    7,
    (_) => TextEditingController(),
  );
  Timer? timer;
  int seconds = 60;
  bool timerDone = false;
  bool skipSecond = false;
  RhythmStatus rhythm = RhythmStatus.unknown;
  Set<String> symptoms = <String>{'none'};
  String source = 'upper_arm_cuff';

  @override
  void dispose() {
    timer?.cancel();
    for (final TextEditingController c in controllers) {
      c.dispose();
    }
    super.dispose();
  }

  int? _parseInt(int index) {
    final String v = controllers[index].text.trim();
    if (v.isEmpty) return null;
    if (!RegExp(r'^\d+$').hasMatch(v)) return -1;
    return int.tryParse(v);
  }

  void _startTimer() {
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
    return Scaffold(
      appBar: AppBar(title: const Text('Registro manual')),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: <Widget>[
              const Text(
                '1) Descansa 5 minutos. 2) Evita café/tabaco/ejercicio 30 min. 3) Usa brazo a nivel corazón. 4) Haz dos mediciones separadas por 1 minuto.',
              ),
              for (int i = 0; i < 3; i++)
                TextField(
                  controller: controllers[i],
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: <String>['Sistólica 1', 'Diastólica 1', 'FC 1'][i],
                  ),
                ),
              Row(
                children: <Widget>[
                  FilledButton(
                    onPressed: _startTimer,
                    child: const Text('Iniciar temporizador de 1 minuto'),
                  ),
                  const SizedBox(width: 12),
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
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
                          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Omitir')),
                        ],
                      ),
                    );
                    if (ok != true) return;
                  }
                  setState(() => skipSecond = value ?? false);
                },
              ),
              if (!skipSecond)
                for (int i = 3; i < 6; i++)
                  TextField(
                    enabled: timerDone,
                    controller: controllers[i],
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: <String>['Sistólica 2', 'Diastólica 2', 'FC 2'][i - 3],
                    ),
                  ),
              DropdownButtonFormField<RhythmStatus>(
                value: rhythm,
                items: RhythmStatus.values
                    .map(
                      (RhythmStatus value) => DropdownMenuItem<RhythmStatus>(
                        value: value,
                        child: Text(rhythmLabel(value)),
                      ),
                    )
                    .toList(),
                onChanged: (RhythmStatus? value) => setState(() => rhythm = value ?? RhythmStatus.unknown),
              ),
              Wrap(
                children: symptomLabels.entries
                    .map(
                      (MapEntry<String, String> entry) => FilterChip(
                        label: Text(entry.value),
                        selected: symptoms.contains(entry.key),
                        onSelected: (_) {
                          setState(() {
                            if (entry.key == 'none') {
                              symptoms = <String>{'none'};
                            } else {
                              symptoms.remove('none');
                              if (symptoms.contains(entry.key)) {
                                symptoms.remove(entry.key);
                              } else {
                                symptoms.add(entry.key);
                              }
                              if (symptoms.isEmpty) symptoms = <String>{'none'};
                            }
                          });
                        },
                      ),
                    )
                    .toList(),
              ),
              DropdownButtonFormField<String>(
                value: source,
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: 'upper_arm_cuff', child: Text('Tensiómetro de brazo')),
                  DropdownMenuItem(value: 'wrist_cuff', child: Text('Tensiómetro de muñeca')),
                  DropdownMenuItem(value: 'other', child: Text('Estimación manual / otro')),
                  DropdownMenuItem(value: 'unspecified', child: Text('No especificado')),
                ],
                onChanged: (String? value) => setState(() => source = value ?? 'unspecified'),
              ),
              if (source == 'wrist_cuff' || source == 'other')
                const Text('Para mayor confiabilidad se recomienda tensiómetro automático de brazo validado.'),
              TextField(controller: controllers[6], decoration: const InputDecoration(labelText: 'Observaciones')),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () async {
                  final int? s1 = _parseInt(0);
                  final int? d1 = _parseInt(1);
                  final int? hr1 = _parseInt(2);
                  final int? s2 = _parseInt(3);
                  final int? d2 = _parseInt(4);
                  final int? hr2 = _parseInt(5);

                  if (<int?>[s1, d1, hr1, s2, d2, hr2].contains(-1)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('El valor ingresado está fuera del rango esperado.')),
                    );
                    return;
                  }

                  final String? err = cubit.validateEntry(
                    s1: s1,
                    d1: d1,
                    hr1: hr1,
                    s2: s2,
                    d2: d2,
                    hr2: hr2,
                    skipSecond: skipSecond,
                  );
                  if (err != null) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                    return;
                  }

                  final CardioMeasurement m = await cubit.submit(
                    s1: s1,
                    d1: d1,
                    hr1: hr1,
                    s2: s2,
                    d2: d2,
                    hr2: hr2,
                    skipSecond: skipSecond,
                    rhythm: rhythm,
                    symptoms: symptoms.where((String x) => x != 'none').toList(),
                    source: source,
                    notes: controllers[6].text,
                  );
                  if (context.mounted) {
                    Navigator.pushNamed(context, CardiovascularResultPage.routeName, arguments: m);
                  }
                },
                child: const Text('Guardar'),
              ),
            ],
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
    final CardioMeasurement m = measurement;
    final String bpText = m.averageSystolic == null || m.averageDiastolic == null
        ? 'no registrada'
        : '${m.averageSystolic}/${m.averageDiastolic} mmHg';
    final String hrText = m.averageHeartRate == null ? 'no registrada' : '${m.averageHeartRate} lpm';

    return Scaffold(
      appBar: AppBar(title: const Text('Resultado cardiovascular')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Presión arterial: $bpText'),
            Text('Frecuencia cardiaca: $hrText'),
            Text('Categoría presión: ${bloodPressureCategoryLabel(m.bloodPressureCategory)}'),
            Text('Categoría frecuencia cardiaca: ${heartRateCategoryLabel(m.heartRateCategory)}'),
            Text('Ritmo: ${rhythmLabel(m.rhythmStatus)}'),
            Text('Semáforo: ${alertLevelLabel(m.alertLevel)}'),
            const SizedBox(height: 8),
            const Text('Este resultado no confirma diagnóstico médico.'),
            if (m.fastRecommended) const Text('Se recomienda realizar FAST.'),
            if (m.fastRequired)
              const Card(child: ListTile(title: Text('Se recomienda iniciar FAST ahora.'))),
            if (m.emergencyWarning)
              const Text(
                'Se detectan señales de alerta. Si los síntomas son repentinos o intensos, busca ayuda médica de emergencia.',
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.pushNamed(context, FaceTestPage.routeName),
              child: Text(m.fastRequired ? 'Iniciar test FAST ahora' : 'Realizar FAST'),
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
      appBar: AppBar(title: const Text('Historial')),
      body: ListView(
        children: history
            .map(
              (CardioMeasurement m) => ListTile(
                title: Text(
                  '${m.averageSystolic?.toString() ?? 'sin registro'}/${m.averageDiastolic?.toString() ?? 'sin registro'} · ${m.averageHeartRate?.toString() ?? 'sin registro'}',
                ),
                subtitle: Text('${m.createdAt} · ${alertLevelLabel(m.alertLevel)}'),
                onLongPress: () async {
                  final bool? ok = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      content: const Text('¿Eliminar registro?'),
                      actions: <Widget>[
                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
                        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar')),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await context.read<CardiovascularCubit>().deleteEntry(m.id);
                  }
                },
              ),
            )
            .toList(),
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
    final CardioSettings s = cubit.state.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Recordatorios')),
      body: Column(
        children: <Widget>[
          SwitchListTile(
            value: s.remindersEnabled,
            title: const Text('Activar recordatorios'),
            onChanged: (bool value) => cubit.saveSettings(
              CardioSettings(
                remindersEnabled: value,
                mode: s.mode,
                morningHour: s.morningHour,
                morningMinute: s.morningMinute,
                eveningHour: s.eveningHour,
                eveningMinute: s.eveningMinute,
                permissionDenied: s.permissionDenied,
                notificationsPendingIntegration: s.notificationsPendingIntegration,
              ),
            ),
          ),
          if (s.permissionDenied) const Text('Permiso de notificaciones denegado'),
          if (s.notificationsPendingIntegration)
            const Text('Recordatorios pendientes de integración.'),
        ],
      ),
    );
  }
}
