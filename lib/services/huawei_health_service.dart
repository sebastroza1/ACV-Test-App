import 'package:flutter/services.dart';
import 'package:huawei_health/huawei_health.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../models/smartwatch_data.dart';

class HuaweiHealthService {
  DataController? _dataController;
  String? _packageName;
  bool _initialized = false;
  String? _lastError;
  DateTime? _lastPermissionAttemptAt;

  String? get lastError => _lastError;
  DateTime? get lastPermissionAttemptAt => _lastPermissionAttemptAt;
  String? get packageName => _packageName;

  Future<void> init() async {
    if (_initialized) return;
    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    _packageName = packageInfo.packageName;
    _dataController = await DataController.init();
    _initialized = true;
  }

  Future<bool> isHuaweiHealthAvailable() async {
    try {
      await _ensureInitialized();
      _lastError = null;
      return _dataController != null && (_packageName?.isNotEmpty ?? false);
    } catch (error) {
      _lastError = _describeHuaweiError(error);
      return false;
    }
  }

  Future<bool> requestPermissions() async {
    _lastPermissionAttemptAt = DateTime.now();
    await _ensureInitialized();
    try {
      final AuthHuaweiId? account = await HealthAuth.signIn(_readScopes);
      if (account == null) {
        _lastError = 'Huawei no devolvió autorización. Revisa Huawei Health, HMS Core, Huawei ID, Health Kit, SHA-256 debug en AppGallery Connect y agconnect-services.json.';
        return false;
      }
      _lastError = null;
      return true;
    } on PlatformException catch (error) {
      _lastError = _describeHuaweiError(error);
      return false;
    } catch (error) {
      _lastError = _describeHuaweiError(error);
      return false;
    }
  }

  Future<int?> getLatestHeartRate() async {
    final SamplePoint? point = await _readLatestPoint(DataType.DT_INSTANTANEOUS_HEART_RATE);
    final double? bpm = _numberFromPoint(point, <String>[
      'bpm',
      'BPM',
      'heartRate',
      'heart_rate',
      'heart rate',
    ]);
    return bpm?.round();
  }

  Future<Map<String, dynamic>?> getLatestBloodPressure() async {
    // No disponible en esta versión del plugin o dispositivo.
    return null;
  }

  Future<double?> getLatestOxygenSaturation() async {
    // No disponible en esta versión del plugin o dispositivo.
    return null;
  }

  Future<double?> getLatestBodyTemperature() async {
    // No disponible en esta versión del plugin o dispositivo.
    return null;
  }

  Future<int?> getTodaySteps() async {
    await _ensureInitialized();
    try {
      final SampleSet? sampleSet = await _dataController!.readTodaySummation(DataType.DT_CONTINUOUS_STEPS_DELTA);
      int total = 0;
      for (final SamplePoint point in sampleSet?.samplePoints ?? <SamplePoint>[]) {
        total += _numberFromPoint(point, <String>[
              'steps',
              'step',
              'stepsDelta',
              'steps_delta',
              'delta',
            ])?.round() ??
            0;
      }
      _lastError = null;
      return total == 0 ? null : total;
    } catch (error) {
      _lastError = _describeHuaweiError(error);
      return null;
    }
  }

  Future<Map<String, dynamic>> getAvailableHealthSummary() async {
    final int? heartRate = await getLatestHeartRate();
    final Map<String, dynamic>? pressure = await getLatestBloodPressure();
    final double? oxygen = await getLatestOxygenSaturation();
    final double? temperature = await getLatestBodyTemperature();
    final int? steps = await getTodaySteps();

    return <String, dynamic>{
      'heartRateBpm': heartRate,
      'bloodPressure': pressure,
      'oxygenSaturation': oxygen,
      'bodyTemperature': temperature,
      'stepsToday': steps,
      'lastSync': DateTime.now().toIso8601String(),
      'statusMessage': _buildStatusMessage(
        heartRateBpm: heartRate,
        systolicPressure: _asInt(pressure?['systolicPressure']),
        diastolicPressure: _asInt(pressure?['diastolicPressure']),
        oxygenSaturation: oxygen,
        bodyTemperature: temperature,
        stepsToday: steps,
      ),
    };
  }

  Future<SmartwatchData> readSmartwatchData() async {
    final int? heartRate = await getLatestHeartRate();
    final Map<String, dynamic>? pressure = await getLatestBloodPressure();
    final double? oxygen = await getLatestOxygenSaturation();
    final double? temperature = await getLatestBodyTemperature();
    final int? steps = await getTodaySteps();
    final DateTime now = DateTime.now();

    return SmartwatchData(
      heartRateBpm: heartRate,
      oxygenSaturation: oxygen,
      systolicPressure: _asInt(pressure?['systolicPressure']),
      diastolicPressure: _asInt(pressure?['diastolicPressure']),
      bodyTemperature: temperature,
      stepsToday: steps,
      movementSource: 'Huawei Health',
      lastSync: now,
      lastUpdated: now,
      statusMessage: _buildStatusMessage(
        heartRateBpm: heartRate,
        systolicPressure: _asInt(pressure?['systolicPressure']),
        diastolicPressure: _asInt(pressure?['diastolicPressure']),
        oxygenSaturation: oxygen,
        bodyTemperature: temperature,
        stepsToday: steps,
      ),
    );
  }

  Future<void> _ensureInitialized() async {
    if (!_initialized) await init();
  }

  Future<SamplePoint?> _readLatestPoint(DataType dataType) async {
    await _ensureInitialized();
    try {
      final Map<DataType, SamplePoint> latestData = await _dataController!.readLatestData(<DataType>[
        dataType,
      ], _packageName!);
      _lastError = null;
      return latestData[dataType] ?? (latestData.isEmpty ? null : latestData.values.first);
    } catch (error) {
      _lastError = _describeHuaweiError(error);
      return null;
    }
  }

  double? _numberFromPoint(SamplePoint? point, List<String> preferredFieldNames) {
    if (point == null) return null;
    final Map<String, dynamic>? values = point.fieldValues;
    if (values == null || values.isEmpty) return null;

    for (final String fieldName in preferredFieldNames) {
      final double? value = _asDouble(values[fieldName]);
      if (value != null) return value;
    }

    for (final Object? value in values.values) {
      final double? parsed = _asDouble(value);
      if (parsed != null) return parsed;
    }
    return null;
  }

  static int? _asInt(Object? value) => value is num ? value.round() : int.tryParse(value?.toString() ?? '');

  static double? _asDouble(Object? value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '');

  String _buildStatusMessage({
    required int? heartRateBpm,
    required int? systolicPressure,
    required int? diastolicPressure,
    required double? oxygenSaturation,
    required double? bodyTemperature,
    required int? stepsToday,
  }) {
    if (_lastError != null) return _lastError!;

    final List<String> missing = <String>[];
    if (heartRateBpm == null) missing.add('pulso');
    if (systolicPressure == null || diastolicPressure == null) missing.add('presión arterial');
    if (oxygenSaturation == null) missing.add('SpO₂');
    if (bodyTemperature == null) missing.add('temperatura');
    if (stepsToday == null) missing.add('pasos');

    if (missing.length == 5) {
      return 'No existen datos sincronizados. Verifica que el reloj esté conectado y sincronizado con Huawei Health.';
    }
    if (missing.isNotEmpty) {
      return 'Datos actualizados. No disponible todavía: ${missing.join(', ')}. Presión arterial, SpO₂ y temperatura pueden no estar disponibles en esta versión del plugin o dispositivo.';
    }
    return 'Datos actualizados desde Huawei Health.';
  }

  String _describeHuaweiError(Object error) {
    final String technicalError = _technicalHuaweiError(error);
    final String normalized = technicalError.toLowerCase();
    final bool needsConfigurationHelp = normalized.contains('platformexception(-1') ||
        normalized.contains('activity result is not successful') ||
        normalized.contains('hms core') ||
        normalized.contains('102') ||
        normalized.contains('update') ||
        normalized.contains('actualizar') ||
        normalized.contains('no se puede actualizar');

    if (!needsConfigurationHelp) return technicalError;

    return 'Huawei Health no pudo completar la autorización. En Samsung esto suele ocurrir cuando HMS Core no logra actualizarse, cuando falta SHA-256 debug en AppGallery Connect, cuando Health Kit no está activado para la app o cuando agconnect-services.json no corresponde al package com.sebastroza.tesis. Error técnico original: $technicalError';
  }

  String _technicalHuaweiError(Object error) {
    final StringBuffer buffer = StringBuffer()
      ..write('Huawei Health error completo: ')
      ..write(error.runtimeType)
      ..write(' | ')
      ..write(error.toString());
    if (error is PlatformException) {
      buffer
        ..write(' | code=')
        ..write(error.code)
        ..write(' | message=')
        ..write(error.message)
        ..write(' | details=')
        ..write(error.details);
    }
    return buffer.toString();
  }

  static const List<Scope> _readScopes = <Scope>[
    Scope.HEALTHKIT_HEARTRATE_READ,
    Scope.HEALTHKIT_STEP_READ,
    Scope.HEALTHKIT_HISTORYDATA_OPEN_WEEK,
  ];

  // El plugin Flutter huawei_health solo permite lectura real-time con
  // AutoRecorderController para pasos. Para pulso se lee el último dato
  // sincronizado o se actualiza periódicamente.
  // TODO: conectar SmartwatchData con historial diario sin alterar resultados FAST.
}
