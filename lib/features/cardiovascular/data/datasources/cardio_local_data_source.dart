import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/cardio_models.dart';

class CardioLocalDataSource {
  CardioLocalDataSource(this._prefs);
  final SharedPreferences _prefs;
  static const String _historyKey = 'cardio_history_v1';
  static const String _fastHistoryKey = 'fast_history_v1';
  static const String _settingsKey = 'cardio_settings_v1';

  List<CardioMeasurement> loadHistory() {
    final List<String> raw = _prefs.getStringList(_historyKey) ?? <String>[];
    return raw.map((e) => CardioMeasurement.fromJson(jsonDecode(e) as Map<String, dynamic>)).toList();
  }

  Future<void> saveHistory(List<CardioMeasurement> items) async {
    await _prefs.setStringList(_historyKey, items.map((e) => jsonEncode(e.toJson())).toList());
  }

  List<FastHistoryEntry> loadFastHistory() {
    final List<String> raw = _prefs.getStringList(_fastHistoryKey) ?? <String>[];
    return raw.map((e) => FastHistoryEntry.fromJson(jsonDecode(e) as Map<String, dynamic>)).toList();
  }

  Future<void> saveFastHistory(List<FastHistoryEntry> items) async {
    await _prefs.setStringList(_fastHistoryKey, items.map((e) => jsonEncode(e.toJson())).toList());
  }

  CardioSettings loadSettings() => CardioSettings.fromRaw(_prefs.getString(_settingsKey));
  Future<void> saveSettings(CardioSettings s) async => _prefs.setString(_settingsKey, s.toRaw());
}
