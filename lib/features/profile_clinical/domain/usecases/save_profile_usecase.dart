import '../../../../core/utils/result.dart';
import '../entities/profile_clinical.dart';
import '../repositories/profile_repository.dart';

class SaveProfileUseCase {
  final ProfileRepository repository;
  SaveProfileUseCase(this.repository);

  Future<Result<void>> call(ProfileClinical profile) => repository.saveProfile(profile);
}
