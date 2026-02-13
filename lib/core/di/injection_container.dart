import 'package:get_it/get_it.dart';

import '../../features/profile_clinical/data/datasources/profile_local_datasource.dart';
import '../../features/profile_clinical/data/repositories_impl/profile_repository_impl.dart';
import '../../features/profile_clinical/domain/repositories/profile_repository.dart';
import '../../features/profile_clinical/domain/usecases/get_profile_usecase.dart';
import '../../features/profile_clinical/domain/usecases/save_profile_usecase.dart';
import '../../features/speech_test/data/datasources/speech_datasource.dart';
import '../../features/speech_test/data/repositories_impl/speech_repository_impl.dart';
import '../../features/speech_test/domain/repositories/speech_repository.dart';
import '../../features/speech_test/domain/usecases/run_speech_test_usecase.dart';
import '../../features/face_test/data/datasources/face_datasource.dart';
import '../../features/face_test/data/repositories_impl/face_repository_impl.dart';
import '../../features/face_test/domain/repositories/face_repository.dart';
import '../../features/face_test/domain/usecases/run_face_test_usecase.dart';
import '../../features/arm_test/data/datasources/arm_datasource.dart';
import '../../features/arm_test/data/repositories_impl/arm_repository_impl.dart';
import '../../features/arm_test/domain/repositories/arm_repository.dart';
import '../../features/arm_test/domain/usecases/run_arm_test_usecase.dart';
import '../config/app_config.dart';
import '../permissions/permission_service.dart';
import '../storage/local_storage.dart';

final sl = GetIt.instance;

/// Registro global de dependencias por capas.
Future<void> configureDependencies() async {
  sl.registerLazySingleton<LocalStorage>(() => LocalStorage());
  await sl<LocalStorage>().init();

  final config = await AppConfig.load();
  sl.registerSingleton<AppConfig>(config);
  sl.registerLazySingleton<PermissionService>(() => PermissionService());

  // Profile Clinical
  sl.registerLazySingleton<ProfileLocalDataSource>(() => ProfileLocalDataSourceImpl(sl()));
  sl.registerLazySingleton<ProfileRepository>(() => ProfileRepositoryImpl(sl()));
  sl.registerLazySingleton(() => GetProfileUseCase(sl()));
  sl.registerLazySingleton(() => SaveProfileUseCase(sl()));

  // Speech
  sl.registerLazySingleton<SpeechDataSource>(() => SpeechDataSourceMock(sl()));
  sl.registerLazySingleton<SpeechRepository>(() => SpeechRepositoryImpl(sl()));
  sl.registerLazySingleton(() => RunSpeechTestUseCase(sl()));

  // Face
  sl.registerLazySingleton<FaceDataSource>(() => FaceDataSourceMock());
  sl.registerLazySingleton<FaceRepository>(() => FaceRepositoryImpl(sl()));
  sl.registerLazySingleton(() => RunFaceTestUseCase(sl()));

  // Arm
  sl.registerLazySingleton<ArmDataSource>(() => ArmDataSourceMock());
  sl.registerLazySingleton<ArmRepository>(() => ArmRepositoryImpl(sl()));
  sl.registerLazySingleton(() => RunArmTestUseCase(sl()));
}
