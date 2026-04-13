import '../../domain/entities/user_profile.dart';
import '../../domain/repositories/user_profile_repository.dart';
import '../datasources/user_profile_local_data_source.dart';

class UserProfileRepositoryImpl implements UserProfileRepository {
  UserProfileRepositoryImpl(this._localDataSource);

  final UserProfileLocalDataSource _localDataSource;

  @override
  Future<UserProfile?> getProfile() => _localDataSource.getProfile();

  @override
  Future<bool> hasProfile() => _localDataSource.hasProfile();

  @override
  Future<void> saveProfile(UserProfile profile) => _localDataSource.saveProfile(profile);
}
