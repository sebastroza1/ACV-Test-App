import 'package:flutter/material.dart';

/// Implementación sencilla basada en mapas para evitar strings hardcodeados.
class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  static const supportedLocales = [Locale('es'), Locale('en')];

  static const Map<String, Map<String, String>> _localizedValues = {
    'es': {
      'app_title': 'ACV Test App',
      'start_fast_test': 'Iniciar test FAST',
      'edit_profile': 'Editar perfil clínico',
      'settings': 'Configuración',
      'onboarding_title': 'Completa tu perfil clínico',
      'save': 'Guardar',
      'speech_page_title': 'Prueba de habla',
      'face_page_title': 'Prueba facial',
      'arm_page_title': 'Prueba de brazos',
      'result_page_title': 'Resultado FAST',
      'next': 'Siguiente',
      'retry': 'Reintentar',
      'recommendations': 'Ver recomendaciones',
      'language': 'Idioma',
      'reset_profile': 'Resetear perfil',
      'consent_question': '¿Acepta el uso preventivo y académico de esta app?',
      'profile_required': 'Debe completar y aceptar consentimiento para usar la app.',
      'bp_status_high': 'Última presión arterial: ALTA',
      'bp_status_ok': 'Última presión arterial: normal',
    },
    'en': {
      'app_title': 'ACV Test App',
      'start_fast_test': 'Start FAST test',
      'edit_profile': 'Edit clinical profile',
      'settings': 'Settings',
      'onboarding_title': 'Complete your clinical profile',
      'save': 'Save',
      'speech_page_title': 'Speech test',
      'face_page_title': 'Face test',
      'arm_page_title': 'Arm test',
      'result_page_title': 'FAST Result',
      'next': 'Next',
      'retry': 'Retry',
      'recommendations': 'View recommendations',
      'language': 'Language',
      'reset_profile': 'Reset profile',
      'consent_question': 'Do you accept preventive and academic use of this app?',
      'profile_required': 'You must complete profile and consent to use app.',
      'bp_status_high': 'Latest blood pressure: HIGH',
      'bp_status_ok': 'Latest blood pressure: normal',
    }
  };

  String t(String key) => _localizedValues[locale.languageCode]?[key] ?? key;

  static AppLocalizations of(BuildContext context) {
    final locale = Localizations.localeOf(context);
    return AppLocalizations(locale);
  }
}
