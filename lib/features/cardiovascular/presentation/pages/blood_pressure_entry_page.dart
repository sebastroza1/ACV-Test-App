import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/presentation/home_screen.dart';
import '../../domain/entities/cardio_models.dart';
import '../../domain/repositories/cardio_repository.dart';
import '../../domain/services/cardio_rules_service.dart';
import '../cubit/cardiovascular_cubit.dart';
import 'cardiovascular_result_page.dart';

class BloodPressureEntryPage extends StatefulWidget {
  const BloodPressureEntryPage({super.key, this.period = CardioMeasurementPeriod.manual, this.mandatory = false});
  static const routeName = '/cardio-entry';
  final CardioMeasurementPeriod period;
  final bool mandatory;

  @override
  State<BloodPressureEntryPage> createState() => _BloodPressureEntryPageState();
}

class _BloodPressureEntryPageState extends State<BloodPressureEntryPage> {
  final _s1 = TextEditingController();
  final _d1 = TextEditingController();
  final _h1 = TextEditingController();
  final _s2 = TextEditingController();
  final _d2 = TextEditingController();
  final _h2 = TextEditingController();
  final _notes = TextEditingController();
  String _source = 'not_specified';
  int _secondsLeft = 60;
  bool _secondEnabled = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _s1.dispose();_d1.dispose();_h1.dispose();_s2.dispose();_d2.dispose();_h2.dispose();_notes.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() { _secondsLeft = 60; _secondEnabled = false; });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() { _secondsLeft = 0; _secondEnabled = true; });
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  int? _parseInt(String raw) {
    final v = raw.trim();
    if (v.isEmpty) return null;
    if (!RegExp(r'^\d+$').hasMatch(v)) return -1;
    return int.parse(v);
  }

  String? _validate() {
    final s1 = _parseInt(_s1.text), d1 = _parseInt(_d1.text), h1 = _parseInt(_h1.text);
    final s2 = _parseInt(_s2.text), d2 = _parseInt(_d2.text), h2 = _parseInt(_h2.text);
    for (final v in [s1,d1,h1,s2,d2,h2]) { if (v == -1) return 'Solo se permiten números enteros no negativos.'; }
    if ((s1 == null) != (d1 == null)) return 'Ingresa sistólica y diastólica para registrar presión arterial.';
    if (s1 != null && d1 != null) {
      if (s1 <= d1) return 'La presión sistólica debe ser mayor que la diastólica.';
      if (s1 < 70 || s1 > 260 || d1 < 40 || d1 > 160) return 'El valor ingresado está fuera del rango esperado.';
    }
    if (h1 != null && (h1 < 30 || h1 > 220)) return 'El valor ingresado está fuera del rango esperado.';
    if ((_s2.text.isNotEmpty || _d2.text.isNotEmpty || _h2.text.isNotEmpty) && !_secondEnabled) return 'Completa el temporizador antes de la segunda medición.';
    if ((s2 == null) != (d2 == null)) return 'Ingresa sistólica y diastólica para registrar presión arterial.';
    if (s2 != null && d2 != null) {
      if (s2 <= d2) return 'La presión sistólica debe ser mayor que la diastólica.';
      if (s2 < 70 || s2 > 260 || d2 < 40 || d2 > 160) return 'El valor ingresado está fuera del rango esperado.';
    }
    if (h2 != null && (h2 < 30 || h2 > 220)) return 'El valor ingresado está fuera del rango esperado.';
    if (s1 == null && d1 == null && h1 == null && s2 == null && d2 == null && h2 == null) return 'No se usarán valores estimados si no ingresas la medición.';
    return null;
  }

  Future<void> _skip() async {
    if (!widget.mandatory) {
      Navigator.pop(context, false);
      return;
    }
    final rules = getIt<CardioRulesService>();
    await getIt<CardioRepository>().saveSkippedPeriod(rules.dateKey(DateTime.now()), widget.period);
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(HomeScreen.routeName, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Registro cardiovascular')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Antes de medir:\n1. Descansa sentado durante 5 minutos.\n2. Evita café, tabaco o ejercicio 30 minutos antes.\n3. Apoya el brazo a la altura del corazón.\n4. No hables durante la medición.\n5. Si puedes, realiza dos mediciones separadas por 1 minuto.'),
          TextField(controller: _s1, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Presión sistólica 1')),
          TextField(controller: _d1, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Presión diastólica 1')),
          TextField(controller: _h1, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Pulso 1')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _startTimer, child: const Text('Iniciar temporizador de 1 minuto')),
          Text(_secondEnabled ? 'Segunda medición habilitada' : 'Cuenta regresiva: ${_secondsLeft}s'),
          TextButton(onPressed: () => setState(() => _secondEnabled = true), child: const Text('Omitir segunda medición')),
          TextField(enabled: _secondEnabled, controller: _s2, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Presión sistólica 2')),
          TextField(enabled: _secondEnabled, controller: _d2, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Presión diastólica 2')),
          TextField(enabled: _secondEnabled, controller: _h2, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Pulso 2')),
          DropdownButton<String>(value: _source, items: const [
            DropdownMenuItem(value: 'arm_cuff', child: Text('Tensiómetro de brazo')),
            DropdownMenuItem(value: 'wrist_cuff', child: Text('Tensiómetro de muñeca')),
            DropdownMenuItem(value: 'manual', child: Text('Otro / manual')),
            DropdownMenuItem(value: 'not_specified', child: Text('No especificado')),
          ], onChanged: (v) => setState(() => _source = v!)),
          if (_source == 'wrist_cuff' || _source == 'manual') const Text('Para mayor confiabilidad se recomienda utilizar un tensiómetro automático de brazo validado.'),
          TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Observación opcional')),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: _skip, child: const Text('Omitir'))),
            const SizedBox(width: 8),
            Expanded(child: FilledButton(onPressed: () async {
              final err = _validate();
              if (err != null) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                return;
              }
              final m = await context.read<CardiovascularCubit>().saveMeasurement(
                period: widget.period,
                s1: _parseInt(_s1.text), d1: _parseInt(_d1.text), hr1: _parseInt(_h1.text),
                s2: _parseInt(_s2.text), d2: _parseInt(_d2.text), hr2: _parseInt(_h2.text),
                source: _source, notes: _notes.text.trim(),
              );
              if (!mounted) return;
              Navigator.pushReplacementNamed(context, CardiovascularResultPage.routeName, arguments: m);
            }, child: const Text('Guardar'))),
          ]),
        ]),
      ),
    );
  }
}
