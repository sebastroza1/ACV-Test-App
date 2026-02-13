import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Encapsula tecnología de persistencia para que capas superiores no dependan de Hive/SP.
class LocalStorage {
  static const String profileBoxName = 'profile_box';
  static const String bloodPressureBoxName = 'blood_pressure_box';
  static const String languageKey = 'language_code';

  Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox<dynamic>(profileBoxName);
    await Hive.openBox<dynamic>(bloodPressureBoxName);
  }

  Future<Box<dynamic>> getProfileBox() async => Hive.openBox<dynamic>(profileBoxName);

  Future<Box<dynamic>> getBloodPressureBox() async => Hive.openBox<dynamic>(bloodPressureBoxName);

  Future<void> saveLanguageCode(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(languageKey, code);
  }

  Future<String> getLanguageCode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(languageKey) ?? 'es';
  }
}
