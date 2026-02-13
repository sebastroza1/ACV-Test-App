import '../../../../core/storage/local_storage.dart';
import '../models/profile_clinical_model.dart';

abstract class ProfileLocalDataSource {
  Future<ProfileClinicalModel?> getProfile();
  Future<void> saveProfile(ProfileClinicalModel model);
  Future<void> resetProfile();
}

class ProfileLocalDataSourceImpl implements ProfileLocalDataSource {
  static const _profileKey = 'profile';
  final LocalStorage storage;

  ProfileLocalDataSourceImpl(this.storage);

  @override
  Future<ProfileClinicalModel?> getProfile() async {
    final box = await storage.getProfileBox();
    final raw = box.get(_profileKey);
    if (raw == null) return null;
    return ProfileClinicalModel.fromMap(Map<dynamic, dynamic>.from(raw));
  }

  @override
  Future<void> saveProfile(ProfileClinicalModel model) async {
    final box = await storage.getProfileBox();
    await box.put(_profileKey, model.toMap());
  }

  @override
  Future<void> resetProfile() async {
    final box = await storage.getProfileBox();
    await box.delete(_profileKey);
  }
}
