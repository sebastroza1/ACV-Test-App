import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'language_repository.dart';

class LocaleCubit extends Cubit<Locale> {
  LocaleCubit(this._repository) : super(_fromLocaleTag(_repository.getSavedLocaleTag()));

  static const String spanishTag = 'es-CL';
  static const String englishTag = 'en-US';
  static const String defaultTag = spanishTag;

  final LanguageRepository _repository;

  String get localeTag => _toLocaleTag(state);

  Future<void> setLocaleTag(String tag) async {
    final String normalizedTag = _normalizeTag(tag);
    final Locale next = _fromLocaleTag(normalizedTag);
    if (state == next) {
      return;
    }
    await _repository.saveLocaleTag(normalizedTag);
    emit(next);
  }

  static String _normalizeTag(String? tag) {
    if (tag != null && tag.toLowerCase() == englishTag.toLowerCase()) {
      return englishTag;
    }
    return spanishTag;
  }

  static Locale _fromLocaleTag(String? tag) {
    if (_normalizeTag(tag) == englishTag) {
      return const Locale('en', 'US');
    }
    return const Locale('es', 'CL');
  }

  static String _toLocaleTag(Locale locale) {
    if (locale.languageCode == 'en' && locale.countryCode?.toUpperCase() == 'US') {
      return englishTag;
    }
    return defaultTag;
  }
}
