import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/profile_risk_assessment.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/user_profile_repository.dart';
import '../../domain/services/profile_recommendations_builder.dart';
import '../../domain/services/profile_risk_scorer.dart';
import 'user_profile_state.dart';

class UserProfileCubit extends Cubit<UserProfileState> {
  UserProfileCubit(
    this._repository,
    this._scorer,
    this._recommendationsBuilder,
  ) : super(const UserProfileState());

  final UserProfileRepository _repository;
  final ProfileRiskScorer _scorer;
  final ProfileRecommendationsBuilder _recommendationsBuilder;

  Future<void> loadProfile() async {
    emit(state.copyWith(status: UserProfileStatus.loading, clearError: true));
    try {
      final UserProfile? profile = await _repository.getProfile();
      final ProfileRiskAssessment? assessment = profile == null ? null : _scorer.calculate(profile);
      final List<String> recommendations =
          profile == null || assessment == null ? const <String>[] : _recommendationsBuilder.build(profile, assessment);

      emit(
        state.copyWith(
          status: UserProfileStatus.loaded,
          profile: profile,
          assessment: assessment,
          recommendations: recommendations,
          clearError: true,
        ),
      );
    } catch (_) {
      emit(state.copyWith(status: UserProfileStatus.error, errorMessage: 'profile_load_error'));
    }
  }

  Future<bool> hasProfile() => _repository.hasProfile();

  bool hasHighProfileRisk() => state.assessment?.hasHighProfileRisk ?? false;

  Future<void> saveProfile(UserProfile profile) async {
    emit(state.copyWith(status: UserProfileStatus.saving, clearError: true));
    try {
      await _repository.saveProfile(profile);
      final ProfileRiskAssessment assessment = _scorer.calculate(profile);
      final List<String> recommendations = _recommendationsBuilder.build(profile, assessment);

      emit(
        state.copyWith(
          status: UserProfileStatus.saved,
          profile: profile,
          assessment: assessment,
          recommendations: recommendations,
          clearError: true,
        ),
      );
      emit(
        state.copyWith(
          status: UserProfileStatus.loaded,
          profile: profile,
          assessment: assessment,
          recommendations: recommendations,
          clearError: true,
        ),
      );
    } catch (_) {
      emit(state.copyWith(status: UserProfileStatus.error, errorMessage: 'profile_save_error'));
    }
  }
}
