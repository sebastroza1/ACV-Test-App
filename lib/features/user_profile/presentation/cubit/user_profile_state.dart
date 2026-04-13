import 'package:equatable/equatable.dart';

import '../../domain/entities/user_profile.dart';

enum UserProfileStatus { initial, loading, loaded, saving, saved, error }

class UserProfileState extends Equatable {
  const UserProfileState({
    this.status = UserProfileStatus.initial,
    this.profile,
    this.errorMessage,
  });

  final UserProfileStatus status;
  final UserProfile? profile;
  final String? errorMessage;

  UserProfileState copyWith({
    UserProfileStatus? status,
    UserProfile? profile,
    String? errorMessage,
    bool clearError = false,
  }) {
    return UserProfileState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => <Object?>[status, profile, errorMessage];
}
