import 'package:equatable/equatable.dart';

import '../../domain/entities/profile_risk_assessment.dart';
import '../../domain/entities/user_profile.dart';

enum UserProfileStatus { initial, loading, loaded, saving, saved, error }

class UserProfileState extends Equatable {
  const UserProfileState({
    this.status = UserProfileStatus.initial,
    this.profile,
    this.assessment,
    this.recommendations = const <String>[],
    this.errorMessage,
  });

  final UserProfileStatus status;
  final UserProfile? profile;
  final ProfileRiskAssessment? assessment;
  final List<String> recommendations;
  final String? errorMessage;

  UserProfileState copyWith({
    UserProfileStatus? status,
    UserProfile? profile,
    ProfileRiskAssessment? assessment,
    List<String>? recommendations,
    String? errorMessage,
    bool clearError = false,
  }) {
    return UserProfileState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      assessment: assessment ?? this.assessment,
      recommendations: recommendations ?? this.recommendations,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => <Object?>[status, profile, assessment, recommendations, errorMessage];
}
