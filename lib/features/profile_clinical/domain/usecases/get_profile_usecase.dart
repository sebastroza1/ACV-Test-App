import '../../../../core/utils/result.dart';
import '../entities/profile_clinical.dart';
import '../repositories/profile_repository.dart';

class GetProfileUseCase {
  final ProfileRepository repository;
  GetProfileUseCase(this.repository);

  Future<Result<ProfileClinical?>> call() => repository.getProfile();
}
