import '../../../../core/utils/result.dart';
import '../entities/profile_clinical.dart';

abstract class ProfileRepository {
  Future<Result<ProfileClinical?>> getProfile();
  Future<Result<void>> saveProfile(ProfileClinical profile);
  Future<Result<void>> resetProfile();
}
