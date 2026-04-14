import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'language_repository.dart';

class LocaleCubit extends Cubit<Locale> {
  LocaleCubit(this._repository) : super(const Locale('es')) {
    final String? stored = _repository.getSavedLocaleCode();
    if (stored != null && stored.isNotEmpty) {
      emit(Locale(stored));
    }
  }

  final LanguageRepository _repository;

  Future<void> setLocale(String code) async {
    if (state.languageCode == code) {
      return;
    }
    await _repository.saveLocaleCode(code);
    emit(Locale(code));
  }
}
