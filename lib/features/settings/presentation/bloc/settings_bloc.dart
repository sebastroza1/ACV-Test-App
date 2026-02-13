import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/storage/local_storage.dart';

part 'settings_event.dart';
part 'settings_state.dart';

/// Estado global de ajustes básicos (idioma) persistidos localmente.
class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  final LocalStorage _storage = sl<LocalStorage>();

  SettingsBloc() : super(const SettingsState()) {
    on<LoadSettings>(_onLoad);
    on<LanguageChanged>(_onLanguageChanged);
  }

  Future<void> _onLoad(LoadSettings event, Emitter<SettingsState> emit) async {
    final code = await _storage.getLanguageCode();
    emit(state.copyWith(languageCode: code));
  }

  Future<void> _onLanguageChanged(LanguageChanged event, Emitter<SettingsState> emit) async {
    await _storage.saveLanguageCode(event.languageCode);
    emit(state.copyWith(languageCode: event.languageCode));
  }
}
