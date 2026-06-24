import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppLocalizations {
  const AppLocalizations(this.locale, this._values);

  static const List<Locale> supportedLocales = <Locale>[
    Locale('es', 'CL'),
    Locale('en', 'US'),
  ];

  static final Map<String, Map<String, String>> _localizedValues =
      <String, Map<String, String>>{};

  final Locale locale;
  final Map<String, String> _values;

  static AppLocalizations of(BuildContext context) {
    final AppLocalizations? localizations =
        Localizations.of<AppLocalizations>(context, AppLocalizations);
    assert(localizations != null, 'AppLocalizations not found');
    return localizations!;
  }

  String t(
    String key, [
    Map<String, Object?> parameters = const <String, Object?>{},
  ]) {
    final String? value = _values[key];
    if (value == null) {
      debugPrint('Missing localization key: $key');
      return _interpolate(key, parameters);
    }
    return _interpolate(value, parameters);
  }

  static Future<void> initialize() async {
    await Future.wait(<Future<void>>[
      _loadLanguage('es'),
      _loadLanguage('en'),
    ]);
  }

  static String translate(
    Locale locale,
    String key, [
    Map<String, Object?> parameters = const <String, Object?>{},
  ]) {
    final String languageCode = locale.languageCode == 'en' ? 'en' : 'es';
    final Map<String, String>? values = _localizedValues[languageCode];
    final String? value = values?[key];
    if (value == null) {
      debugPrint('Missing localization key: $key');
      return _interpolate(key, parameters);
    }
    return _interpolate(value, parameters);
  }

  static Future<AppLocalizations> load(Locale locale) async {
    final String languageCode = locale.languageCode == 'en' ? 'en' : 'es';
    await _loadLanguage(languageCode);
    return AppLocalizations(locale, _localizedValues[languageCode]!);
  }

  static Future<void> _loadLanguage(String languageCode) async {
    if (_localizedValues.containsKey(languageCode)) return;
    final String raw =
        await rootBundle.loadString('assets/i18n/$languageCode.json');
    final Map<String, dynamic> map = json.decode(raw) as Map<String, dynamic>;
    _localizedValues[languageCode] = map.map(
      (String key, dynamic value) =>
          MapEntry<String, String>(key, value.toString()),
    );
  }

  static String _interpolate(
    String value,
    Map<String, Object?> parameters,
  ) {
    String result = value;
    for (final MapEntry<String, Object?> parameter in parameters.entries) {
      result = result.replaceAll('{${parameter.key}}', '${parameter.value ?? ''}');
    }
    return result;
  }
}

class AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.supportedLocales.any(
        (Locale supported) => supported.languageCode == locale.languageCode,
      );

  @override
  Future<AppLocalizations> load(Locale locale) => AppLocalizations.load(locale);

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) => false;
}
