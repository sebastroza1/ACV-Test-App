import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/cardio_models.dart';

class CardioLocalDataSource {
  CardioLocalDataSource(this._prefs);
  final SharedPreferences _prefs;
  static const String _measurementsKey = 'cardio_measurements_v2';
  static const String _settingsKey = 'cardio_settings_v2';

  Future<List<CardioMeasurement>> loadAll() async {
    final List<String> raw = _prefs.getStringList(_measurementsKey) ?? <String>[];
    return raw.map(CardioMeasurement.fromJson).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<void> saveAll(List<CardioMeasurement> items) async {
    await _prefs.setStringList(_measurementsKey, items.map((e) => e.toJson()).toList());
  }

  Future<CardioSettings> loadSettings() async {
    final String? raw = _prefs.getString(_settingsKey);
    if (raw == null) return CardioSettings(remindersEnabled: true, morningHour: 8, morningMinute: 0, eveningHour: 20, eveningMinute: 0);
    return CardioSettings.fromMap(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveSettings(CardioSettings settings) async {
    await _prefs.setString(_settingsKey, jsonEncode(settings.toMap()));
  }
}
