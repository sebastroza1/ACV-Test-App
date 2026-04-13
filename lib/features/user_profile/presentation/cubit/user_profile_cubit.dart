import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/user_profile_repository.dart';
import 'user_profile_state.dart';

class UserProfileCubit extends Cubit<UserProfileState> {
  UserProfileCubit(this._repository) : super(const UserProfileState());

  final UserProfileRepository _repository;

  Future<void> loadProfile() async {
    emit(state.copyWith(status: UserProfileStatus.loading, clearError: true));
    try {
      final UserProfile? profile = await _repository.getProfile();
      emit(state.copyWith(status: UserProfileStatus.loaded, profile: profile, clearError: true));
    } catch (_) {
      emit(state.copyWith(status: UserProfileStatus.error, errorMessage: 'profile_load_error'));
    }
  }

  Future<bool> hasProfile() => _repository.hasProfile();

  Future<void> saveProfile(UserProfile profile) async {
    emit(state.copyWith(status: UserProfileStatus.saving, clearError: true));
    try {
      await _repository.saveProfile(profile);
      emit(state.copyWith(status: UserProfileStatus.saved, profile: profile, clearError: true));
      emit(state.copyWith(status: UserProfileStatus.loaded, profile: profile, clearError: true));
    } catch (_) {
      emit(state.copyWith(status: UserProfileStatus.error, errorMessage: 'profile_save_error'));
    }
  }
}
