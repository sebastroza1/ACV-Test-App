import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppLocalizations {
  const AppLocalizations(this.locale, this._values);

  static const List<Locale> supportedLocales = <Locale>[
    Locale('es', 'CL'),
    Locale('en', 'US'),
  ];

  final Locale locale;
  final Map<String, String> _values;

  static AppLocalizations of(BuildContext context) {
    final AppLocalizations? localizations = Localizations.of<AppLocalizations>(context, AppLocalizations);
    assert(localizations != null, 'AppLocalizations not found');
    return localizations!;
  }

  String t(String key) => _values[key] ?? key;

  static Future<AppLocalizations> load(Locale locale) async {
    final String raw = await rootBundle.loadString('assets/i18n/${locale.languageCode}.json');
    final Map<String, dynamic> map = json.decode(raw) as Map<String, dynamic>;
    return AppLocalizations(
      locale,
      map.map((String key, dynamic value) => MapEntry<String, String>(key, value.toString())),
    );
  }
}

class AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales.any(
        (Locale supported) => supported.languageCode == locale.languageCode,
      );

  @override
  Future<AppLocalizations> load(Locale locale) => AppLocalizations.load(locale);

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) => false;
}
