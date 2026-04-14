import 'package:shared_preferences/shared_preferences.dart';

class LanguageRepository {
  LanguageRepository(this._sharedPreferences);

  static const String _localeTagKey = 'app_locale_tag';
  final SharedPreferences _sharedPreferences;

  String? getSavedLocaleTag() => _sharedPreferences.getString(_localeTagKey);

  Future<void> saveLocaleTag(String tag) async {
    await _sharedPreferences.setString(_localeTagKey, tag);
  }
}
