import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'language_repository.dart';

class LocaleCubit extends Cubit<Locale> {
  LocaleCubit(this._repository) : super(const Locale('es', 'CL')) {
    final String? storedTag = _repository.getSavedLocaleTag();
    if (storedTag != null) {
      emit(_fromTag(storedTag));
    }
  }

  static const String spanishTag = 'es-CL';
  static const String englishTag = 'en-US';

  final LanguageRepository _repository;

  Future<void> setLocaleTag(String tag) async {
    final Locale next = _fromTag(tag);
    if (state == next) {
      return;
    }
    await _repository.saveLocaleTag(tag);
    emit(next);
  }

  String get speechLocaleTag => state.languageCode == 'en' ? englishTag : spanishTag;

  static Locale _fromTag(String tag) {
    if (tag.toLowerCase() == englishTag.toLowerCase()) {
      return const Locale('en', 'US');
    }
    return const Locale('es', 'CL');
  }
}
