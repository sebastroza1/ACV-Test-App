import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/cardio_models.dart';

class CardioLocalDataSource {
  CardioLocalDataSource(this._prefs);
  final SharedPreferences _prefs;
  static const String _historyKey = 'cardio_history_v1';
  static const String _settingsKey = 'cardio_settings_v1';

  List<CardioMeasurement> loadHistory({int? limit, DateTime? since}) {
    final List<String> raw = _prefs.getStringList(_historyKey) ?? <String>[];
    final List<CardioMeasurement> records = raw
        .map((String e) => CardioMeasurement.fromJson(jsonDecode(e) as Map<String, dynamic>))
        .where((CardioMeasurement record) => since == null || !record.createdAt.isBefore(since))
        .toList()
      ..sort((CardioMeasurement a, CardioMeasurement b) => a.createdAt.compareTo(b.createdAt));
    if (limit == null || records.length <= limit) return records;
    return records.sublist(records.length - limit);
  }

  Future<void> saveHistory(List<CardioMeasurement> items) async {
    await _prefs.setStringList(_historyKey, items.map((e) => jsonEncode(e.toJson())).toList());
  }

  CardioSettings loadSettings() => CardioSettings.fromRaw(_prefs.getString(_settingsKey));
  Future<void> saveSettings(CardioSettings s) async => _prefs.setString(_settingsKey, s.toRaw());
}
