import 'package:get_it/get_it.dart';

import '../../features/arm_test/data/datasources/motion_data_sources.dart';
import '../../features/arm_test/data/processors/motion_signal_processor.dart';
import '../../features/arm_test/data/repositories/arm_test_repository_impl.dart';
import '../../features/arm_test/domain/repositories/arm_test_repository.dart';
import '../../features/arm_test/domain/usecases/run_arm_test_usecase.dart';
import '../../features/arm_test/presentation/bloc/arm_test_bloc.dart';
import '../../features/face_test/data/datasources/face_capture_data_source.dart';
import '../../features/face_test/data/datasources/face_landmark_data_source.dart';
import '../../features/face_test/data/datasources/facial_droop_model_data_source.dart';
import '../../features/face_test/data/datasources/onnx_runtime_stub.dart';
import '../../features/face_test/data/processors/face_preprocessor.dart';
import '../../features/face_test/data/repositories/face_test_repository_impl.dart';
import '../../features/face_test/domain/repositories/face_test_repository.dart';
import '../../features/face_test/domain/usecases/run_face_test_usecase.dart';
import '../../features/face_test/presentation/bloc/face_test_bloc.dart';
import '../../features/result_test/domain/services/score_engine.dart';
import '../../features/result_test/domain/usecases/calculate_final_assessment_usecase.dart';
import '../../features/result_test/presentation/bloc/result_test_bloc.dart';
import '../../features/speech_test/data/datasources/speech_recognition_data_source.dart';
import '../../features/speech_test/data/repositories/speech_test_repository_impl.dart';
import '../../features/speech_test/domain/repositories/speech_test_repository.dart';
import '../../features/speech_test/domain/usecases/run_speech_test_usecase.dart';
import '../../features/speech_test/presentation/bloc/speech_test_bloc.dart';
import '../utils/app_config.dart';
import '../utils/config_loader.dart';

final GetIt getIt = GetIt.instance;

Future<void> configureDependencies() async {
  const ConfigLoader loader = ConfigLoader();
  final AppConfig config = await loader.load();

  getIt
    ..registerSingleton<AppConfig>(config)
    ..registerLazySingleton<SpeechRecognitionDataSource>(
      () => config.useMocks
          ? MockSpeechRecognitionDataSource()
          : SpeechToTextSpeechRecognitionDataSource(),
    )
    ..registerLazySingleton<SpeechTestRepository>(
      () => SpeechTestRepositoryImpl(getIt()),
    )
    ..registerLazySingleton<RunSpeechTestUseCase>(() => RunSpeechTestUseCase(getIt()))
    ..registerFactory<SpeechTestBloc>(() => SpeechTestBloc(getIt()))
    ..registerLazySingleton<FaceCaptureDataSource>(
      () => config.useMocks
          ? MockFaceCaptureDataSource()
          : CameraFaceCaptureDataSource(),
    )
    ..registerLazySingleton<FaceLandmarkDataSource>(
      () => config.useMocks
          ? MockFaceLandmarkDataSource(config.face)
          : MlKitFaceLandmarkDataSource(config.face),
    )
    ..registerLazySingleton<OnnxInferenceEngine>(
      () => PlatformOnnxInferenceEngine(fallback: StubOnnxInferenceEngine()),
    )
    ..registerLazySingleton<FacialDroopModelDataSource>(
      () => config.useMocks
          ? MockFacialDroopModelDataSource()
          : OnnxFacialDroopModelDataSource(getIt(), config.face),
    )
    ..registerLazySingleton<FacePreprocessor>(FacePreprocessor.new)
    ..registerLazySingleton<FaceTestRepository>(
      () => FaceTestRepositoryImpl(
        captureDataSource: getIt(),
        landmarkDataSource: getIt(),
        modelDataSource: getIt(),
        preprocessor: getIt(),
        config: config.face,
      ),
    )
    ..registerLazySingleton<RunFaceTestUseCase>(() => RunFaceTestUseCase(getIt()))
    ..registerFactory<FaceTestBloc>(() => FaceTestBloc(getIt()))
    ..registerLazySingleton<PhoneMotionDataSource>(
      () => config.useMocks
          ? MockPhoneMotionDataSource()
          : SensorsPlusPhoneMotionDataSource(),
    )
    ..registerLazySingleton<WearableMotionDataSource>(
      () => config.useMocks
          ? MockWearableMotionDataSource()
          : AndroidEventChannelWearableMotionDataSource(),
    )
    ..registerLazySingleton<MotionSignalProcessor>(MotionSignalProcessor.new)
    ..registerLazySingleton<ArmTestRepository>(
      () => ArmTestRepositoryImpl(
        phoneMotionDataSource: getIt(),
        wearableMotionDataSource: getIt(),
        processor: getIt(),
      ),
    )
    ..registerLazySingleton<RunArmTestUseCase>(() => RunArmTestUseCase(getIt()))
    ..registerFactory<ArmTestBloc>(() => ArmTestBloc(getIt()))
    ..registerLazySingleton<ScoreEngine>(() => ScoreEngine(config.score))
    ..registerLazySingleton<CalculateFinalAssessmentUseCase>(
      () => CalculateFinalAssessmentUseCase(getIt()),
    )
    ..registerFactory<ResultTestBloc>(() => ResultTestBloc(getIt()));
}
