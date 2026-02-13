import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/profile_clinical.dart';
import '../../domain/repositories/profile_repository.dart';
import '../datasources/profile_local_datasource.dart';
import '../models/profile_clinical_model.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  final ProfileLocalDataSource local;
  ProfileRepositoryImpl(this.local);

  @override
  Future<Result<ProfileClinical?>> getProfile() async {
    try {
      return Right(await local.getProfile());
    } catch (_) {
      return const Left(StorageFailure('No se pudo leer el perfil'));
    }
  }

  @override
  Future<Result<void>> saveProfile(ProfileClinical profile) async {
    try {
      final model = ProfileClinicalModel(
        name: profile.name,
        lastName: profile.lastName,
        age: profile.age,
        phone: profile.phone,
        consentAccepted: profile.consentAccepted,
        medicalHistory: profile.medicalHistory,
        faceConfounders: profile.faceConfounders,
        armConfounders: profile.armConfounders,
        speechConfounders: profile.speechConfounders,
        smoking: profile.smoking,
        alcohol: profile.alcohol,
        physicalActivity: profile.physicalActivity,
        sleep: profile.sleep,
        stress: profile.stress,
        takesMedication: profile.takesMedication,
        medicationNotes: profile.medicationNotes,
      );
      await local.saveProfile(model);
      return const Right(null);
    } catch (_) {
      return const Left(StorageFailure('No se pudo guardar el perfil'));
    }
  }

  @override
  Future<Result<void>> resetProfile() async {
    try {
      await local.resetProfile();
      return const Right(null);
    } catch (_) {
      return const Left(StorageFailure('No se pudo resetear el perfil'));
    }
  }
}
