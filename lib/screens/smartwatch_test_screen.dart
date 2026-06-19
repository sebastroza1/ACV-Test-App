import 'dart:async';

import 'package:flutter/material.dart';

import '../models/smartwatch_data.dart';
import '../services/huawei_health_service.dart';
import '../services/smartwatch_sensor_service.dart';

class SmartwatchTestScreen extends StatefulWidget {
  const SmartwatchTestScreen({super.key});
  static const String routeName = '/smartwatch-test';

  @override
  State<SmartwatchTestScreen> createState() => _SmartwatchTestScreenState();
}

class _SmartwatchTestScreenState extends State<SmartwatchTestScreen> {
  final HuaweiHealthService _healthService = HuaweiHealthService();
  final SmartwatchSensorService _sensorService = SmartwatchSensorService();
  StreamSubscription<SmartwatchData>? _movementSubscription;

  SmartwatchData _data = const SmartwatchData(statusMessage: 'Presiona “Actualizar datos” o solicita permisos para comenzar.');
  bool _healthAvailable = false;
  bool? _permissionsGranted;
  bool _loading = false;
  bool _readingMovement = false;

  @override
  void initState() {
    super.initState();
    _checkAvailability();
  }

  @override
  void dispose() {
    _movementSubscription?.cancel();
    _sensorService.dispose();
    super.dispose();
  }

  Future<void> _checkAvailability() async {
    await _runAction(() async {
      final bool available = await _healthService.isHuaweiHealthAvailable();
      setState(() {
        _healthAvailable = available;
        _data = _data.copyWith(
          statusMessage: available
              ? 'Huawei Health disponible. Solicita permisos para leer datos sincronizados.'
              : 'Huawei Health no instalado, HMS no disponible o no inicializado correctamente.',
        );
      });
    });
  }

  Future<void> _requestPermissions() async {
    await _runAction(() async {
      final bool granted = await _healthService.requestPermissions();
      setState(() {
        _permissionsGranted = granted;
        _data = _data.copyWith(
          statusMessage: granted
              ? 'Permisos Huawei Health otorgados.'
              : 'Permisos pendientes. Si aparece error 102, revisa SHA-256 debug, Health Kit y agconnect-services.json.',
        );
      });
    });
  }

  Future<void> _readHeartRate() async {
    if (_permissionsGranted != true) {
      setState(() {
        _data = _data.copyWith(statusMessage: 'Primero debes autorizar Huawei Health.');
      });
      return;
    }
    await _runAction(() async {
      final int? heartRate = await _healthService.getLatestHeartRate();
      setState(() {
        _data = _data.copyWith(
          heartRateBpm: heartRate,
          lastUpdated: DateTime.now(),
          statusMessage: heartRate == null
              ? 'No hay datos de pulso disponibles. Verifica que Huawei Health muestre un pulso reciente y que el reloj esté sincronizado.'
              : 'Último pulso disponible leído desde Huawei Health.',
        );
      });
    });
  }

  Future<void> _refreshAll() async {
    await _runAction(() async {
      final SmartwatchData data = await _healthService.readSmartwatchData();
      setState(() {
        _data = data.copyWith(
          statusMessage: data.statusMessage ?? 'Datos actualizados. Los campos vacíos pueden no existir para tu dispositivo.',
        );
      });
    });
  }

  Future<void> _startMovement() async {
    _movementSubscription?.cancel();
    _movementSubscription = _sensorService.movementStream.listen((SmartwatchData movementData) {
      if (!mounted) return;
      setState(() {
        _data = _data.copyWith(
          accelerometerX: movementData.accelerometerX,
          accelerometerY: movementData.accelerometerY,
          accelerometerZ: movementData.accelerometerZ,
          gyroscopeX: movementData.gyroscopeX,
          gyroscopeY: movementData.gyroscopeY,
          gyroscopeZ: movementData.gyroscopeZ,
          movementSource: movementData.movementSource,
          lastUpdated: movementData.lastUpdated,
          statusMessage: movementData.statusMessage,
        );
      });
    });
    _sensorService.startPhoneFallback();
    setState(() {
      _readingMovement = true;
      _data = _data.copyWith(
        movementSource: 'Teléfono',
        statusMessage: 'El acceso al acelerómetro del smartwatch requiere integración nativa adicional. Fuente actual: teléfono.',
      );
    });
  }

  void _stopReading() {
    _movementSubscription?.cancel();
    _movementSubscription = null;
    _sensorService.stop();
    setState(() {
      _readingMovement = false;
      _data = _data.copyWith(statusMessage: 'Lectura detenida. No hay listeners activos.');
    });
  }

  Future<void> _runAction(Future<void> Function() action) async {
    setState(() => _loading = true);
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _data = _data.copyWith(statusMessage: 'Error: ${_friendlyError(error)}');
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _friendlyError(Object error) {
    final String message = error.toString();
    if (message.contains('HMS') || message.contains('Huawei')) return 'Huawei Mobile Services no disponible o Huawei Health no instalado.';
    if (message.contains('permission')) return 'El usuario rechazó permisos o están pendientes.';
    return 'No existen datos sincronizados, el reloj no está conectado o el dato no está soportado por el modelo.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Test Smartwatch')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
          _InfoBanner(),
          const SizedBox(height: 12),
          _SectionCard(title: 'Conexión', icon: Icons.watch_outlined, children: <Widget>[
            _StatusRow('Huawei Health', _healthAvailable ? 'Disponible' : 'No disponible', _healthAvailable ? Colors.green : Colors.amber),
            _StatusRow('Permisos', _permissionsLabel, _permissionsColor),
            _StatusRow('Última sincronización', _formatDate(_data.lastSync), Colors.grey),
          ]),
          _SectionCard(title: 'Datos médicos', icon: Icons.monitor_heart_outlined, children: <Widget>[
            _DataRow('Pulso', _data.heartRateBpm == null ? 'No disponible' : '${_data.heartRateBpm} bpm'),
            _DataRow('Presión arterial', _data.systolicPressure == null || _data.diastolicPressure == null ? 'Este dato no está disponible para tu dispositivo.' : '${_data.systolicPressure}/${_data.diastolicPressure} mmHg'),
            _DataRow('SpO₂', _data.oxygenSaturation == null ? 'No disponible' : '${_data.oxygenSaturation!.toStringAsFixed(1)} %'),
            _DataRow('Temperatura', _data.bodyTemperature == null ? 'No disponible' : '${_data.bodyTemperature!.toStringAsFixed(1)} °C'),
            _DataRow('Estrés', _data.stressLevel == null ? 'No disponible' : '${_data.stressLevel}'),
            _DataRow('Sueño', _data.sleepSummary ?? 'No disponible'),
            _DataRow('Pasos diarios', _data.stepsToday?.toString() ?? 'No disponible'),
            _DataRow('Calorías / distancia', '${_data.calories?.toStringAsFixed(0) ?? 'No disponible'} kcal / ${_data.distanceMeters?.toStringAsFixed(0) ?? 'No disponible'} m'),
          ]),
          _SectionCard(title: 'Movimiento', icon: Icons.sensors_outlined, children: <Widget>[
            _DataRow('Fuente', _data.movementSource),
            _DataRow('Acelerómetro X, Y, Z', _triple(_data.accelerometerX, _data.accelerometerY, _data.accelerometerZ)),
            _DataRow('Giroscopio X, Y, Z', _triple(_data.gyroscopeX, _data.gyroscopeY, _data.gyroscopeZ)),
          ]),
          _SectionCard(title: 'Estado / errores', icon: Icons.info_outline, children: <Widget>[
            Text(_data.statusMessage ?? 'Sin mensajes.'),
            if (_data.lastUpdated != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Última actualización: ${_formatDate(_data.lastUpdated)}')),
          ]),
          _SectionCard(title: 'Diagnóstico Huawei', icon: Icons.bug_report_outlined, children: <Widget>[
            _DataRow('Package name usado por la app', _healthService.packageName ?? 'com.sebastroza.tesis'),
            _DataRow('Huawei Health', _healthAvailable ? 'Disponible' : 'No disponible'),
            _DataRow('Permisos', _permissionsLabel),
            _DataRow('Último intento de autorización', _formatDate(_healthService.lastPermissionAttemptAt)),
            _DataRow('Último error completo', _healthService.lastError ?? 'Sin errores registrados'),
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'No se encontró hmsrootcas.bks; la integración actual usa plugin Flutter/Gradle, por lo que no se aplica la solución antigua de SDK Eclipse.',
                style: TextStyle(color: Colors.amber, fontWeight: FontWeight.w700),
              ),
            ),
            if (_hasHuaweiPlatformMinusOne)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'PlatformException(-1) / Activity Result is not successful suele indicar que Huawei no completó el flujo de autorización. Revisa HMS Core, Huawei ID, Health Kit, SHA-256 debug y agconnect-services.json.',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700),
                ),
              ),
            if (_hasHuaweiError102)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'El error 102 suele indicar un problema de autorización/configuración Huawei. Verifica SHA-256 debug en AppGallery Connect, Health Kit activado, Huawei ID iniciado, HMS Core actualizado y que agconnect-services.json corresponda a com.sebastroza.tesis.',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700),
                ),
              ),
          ]),
          _SectionCard(title: 'Qué revisar ahora', icon: Icons.manage_search_rounded, children: const <Widget>[
            _ChecklistItem('Para flutter run se usa SHA-256 debug.'),
            _ChecklistItem(r'El SHA-256 debug debe salir de .\gradlew signingReport.'),
            _ChecklistItem('El SHA-256 debe estar agregado en AppGallery Connect.'),
            _ChecklistItem('Confirmar Health Kit activado en AppGallery Connect.'),
            _ChecklistItem('Confirmar Huawei ID iniciado en Huawei Health.'),
            _ChecklistItem('Confirmar HMS Core instalado/actualizado desde AppGallery.'),
            _ChecklistItem('Después de agregar SHA-256 hay que descargar nuevamente agconnect-services.json.'),
            _ChecklistItem('El JSON debe quedar en android/app/agconnect-services.json.'),
            _ChecklistItem('Desinstalar la app antes de probar nuevamente.'),
            _ChecklistItem('Si Samsung sigue con HMS Core Error 102, probar en un celular Huawei.'),
          ]),
          _SectionCard(title: 'Checklist manual para conectar', icon: Icons.checklist_rounded, children: const <Widget>[
            Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Estos puntos deben verificarse manualmente; la app no puede confirmar todos automáticamente.'),
            ),
            _ChecklistItem('Huawei Health instalado.'),
            _ChecklistItem('HMS Core instalado y actualizado.'),
            _ChecklistItem('Huawei ID iniciado en Huawei Health.'),
            _ChecklistItem('Health Service Kit activado en Gestión de privacidad.'),
            _ChecklistItem('Reloj visible en Gestión de origen de datos.'),
            _ChecklistItem('AppGallery Connect con package com.sebastroza.tesis.'),
            _ChecklistItem('SHA-256 debug agregado en AppGallery Connect.'),
            _ChecklistItem('agconnect-services.json actualizado en android/app.'),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: <Widget>[
            FilledButton.icon(onPressed: _loading ? null : _requestPermissions, icon: const Icon(Icons.verified_user_outlined), label: const Text('Pedir permisos Huawei Health')),
            OutlinedButton.icon(onPressed: _loading ? null : _requestPermissions, icon: const Icon(Icons.replay_rounded), label: const Text('Reintentar autorización')),
            FilledButton.icon(onPressed: _loading ? null : _readHeartRate, icon: const Icon(Icons.favorite_outline), label: const Text('Leer último pulso')),
            FilledButton.icon(onPressed: _loading ? null : _refreshAll, icon: const Icon(Icons.refresh), label: const Text('Actualizar datos')),
            FilledButton.icon(onPressed: _readingMovement ? null : _startMovement, icon: const Icon(Icons.play_arrow), label: const Text('Iniciar lectura de movimiento')),
            OutlinedButton.icon(onPressed: _readingMovement ? _stopReading : null, icon: const Icon(Icons.stop), label: const Text('Detener lectura')),
          ]),
          if (_loading) const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator()),
        ]),
      ),
    );
  }

  bool get _hasHuaweiError102 => (_healthService.lastError ?? '').contains('102');
  bool get _hasHuaweiPlatformMinusOne {
    final String error = (_healthService.lastError ?? '').toLowerCase();
    return error.contains('platformexception(-1') || error.contains('activity result is not successful');
  }

  String get _permissionsLabel => switch (_permissionsGranted) { true => 'Otorgados', false => 'Pendientes / rechazados', null => 'Pendientes' };
  Color get _permissionsColor => switch (_permissionsGranted) { true => Colors.green, false => Colors.red, null => Colors.amber };

  String _triple(double? x, double? y, double? z) => x == null || y == null || z == null ? 'No disponible' : '${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)}, ${z.toStringAsFixed(2)}';
  String _formatDate(DateTime? date) => date == null ? 'No disponible' : date.toLocal().toString().split('.').first;
}

class _InfoBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Card(
        color: Colors.blue.withValues(alpha: 0.08),
        elevation: 0,
        child: const Padding(
          padding: EdgeInsets.all(14),
          child: Text('Estos datos son complementarios y no constituyen diagnóstico médico. Ante sospecha de ACV, acudir a urgencias.'),
        ),
      );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.icon, required this.children});
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Row(children: <Widget>[Icon(icon, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 8), Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))]),
            const Divider(height: 22),
            ...children,
          ]),
        ),
      );
}

class _ChecklistItem extends StatelessWidget {
  const _ChecklistItem(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Icon(Icons.check_circle_outline, color: Colors.green, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ]),
      );
}

class _StatusRow extends StatelessWidget {
  const _StatusRow(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: <Widget>[Expanded(child: Text(label)), Icon(Icons.circle, size: 10, color: color), const SizedBox(width: 8), Flexible(child: Text(value, textAlign: TextAlign.end, style: TextStyle(color: color, fontWeight: FontWeight.w700)))]),
      );
}

class _DataRow extends StatelessWidget {
  const _DataRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))), const SizedBox(width: 10), Expanded(child: Text(value, textAlign: TextAlign.end, style: TextStyle(color: value.contains('No disponible') ? Colors.grey : null)))]),
      );
}
