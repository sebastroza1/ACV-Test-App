part of 'profile_clinical_bloc.dart';

sealed class ProfileClinicalEvent extends Equatable {
  const ProfileClinicalEvent();

  @override
  List<Object?> get props => [];
}

class LoadProfileRequested extends ProfileClinicalEvent {
  const LoadProfileRequested();
}

class SaveProfileRequested extends ProfileClinicalEvent {
  final ProfileClinical profile;
  const SaveProfileRequested(this.profile);

  @override
  List<Object?> get props => [profile];
}
