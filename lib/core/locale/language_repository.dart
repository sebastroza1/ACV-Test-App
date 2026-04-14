import 'package:shared_preferences/shared_preferences.dart';

class LanguageRepository {
  LanguageRepository(this._sharedPreferences);

  static const String _localeKey = 'app_locale_code';
  final SharedPreferences _sharedPreferences;

  String? getSavedLocaleCode() => _sharedPreferences.getString(_localeKey);

  Future<void> saveLocaleCode(String code) async {
    await _sharedPreferences.setString(_localeKey, code);
  }
}
