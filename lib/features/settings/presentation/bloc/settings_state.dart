part of 'settings_bloc.dart';

class SettingsState extends Equatable {
  final String languageCode;

  const SettingsState({this.languageCode = 'es'});

  SettingsState copyWith({String? languageCode}) {
    return SettingsState(languageCode: languageCode ?? this.languageCode);
  }

  @override
  List<Object?> get props => [languageCode];
}
