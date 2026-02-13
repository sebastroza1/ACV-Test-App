import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../domain/entities/profile_clinical.dart';
import '../../domain/usecases/get_profile_usecase.dart';
import '../../domain/usecases/save_profile_usecase.dart';

part 'profile_clinical_event.dart';
part 'profile_clinical_state.dart';

/// BLoC que controla onboarding y edición del perfil clínico.
class ProfileClinicalBloc extends Bloc<ProfileClinicalEvent, ProfileClinicalState> {
  final GetProfileUseCase _getProfile = sl<GetProfileUseCase>();
  final SaveProfileUseCase _saveProfile = sl<SaveProfileUseCase>();

  ProfileClinicalBloc() : super(const ProfileClinicalState.initial()) {
    on<LoadProfileRequested>(_onLoadProfile);
    on<SaveProfileRequested>(_onSaveProfile);
  }

  Future<void> _onLoadProfile(LoadProfileRequested event, Emitter<ProfileClinicalState> emit) async {
    emit(state.copyWith(status: ProfileStatus.loading));
    final result = await _getProfile();
    result.fold(
      (failure) => emit(state.copyWith(status: ProfileStatus.error, message: failure.message)),
      (profile) => emit(state.copyWith(status: ProfileStatus.loaded, profile: profile)),
    );
  }

  Future<void> _onSaveProfile(SaveProfileRequested event, Emitter<ProfileClinicalState> emit) async {
    emit(state.copyWith(status: ProfileStatus.loading));
    final result = await _saveProfile(event.profile);
    result.fold(
      (failure) => emit(state.copyWith(status: ProfileStatus.error, message: failure.message)),
      (_) => emit(state.copyWith(status: ProfileStatus.loaded, profile: event.profile)),
    );
  }
}
