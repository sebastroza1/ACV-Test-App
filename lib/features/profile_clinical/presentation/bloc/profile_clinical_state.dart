part of 'profile_clinical_bloc.dart';

enum ProfileStatus { initial, loading, loaded, error }

class ProfileClinicalState extends Equatable {
  final ProfileStatus status;
  final ProfileClinical? profile;
  final String message;

  const ProfileClinicalState({
    required this.status,
    this.profile,
    this.message = '',
  });

  const ProfileClinicalState.initial() : this(status: ProfileStatus.initial);

  ProfileClinicalState copyWith({
    ProfileStatus? status,
    ProfileClinical? profile,
    String? message,
  }) {
    return ProfileClinicalState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      message: message ?? this.message,
    );
  }

  bool get hasValidProfile => profile != null && profile!.consentAccepted;

  @override
  List<Object?> get props => [status, profile, message];
}
