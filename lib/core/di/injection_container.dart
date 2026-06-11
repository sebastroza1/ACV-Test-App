import 'package:flutter_tts/flutter_tts.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/arm_test/data/datasources/arm_sensor_service.dart';

import '../../features/cardiovascular/data/datasources/cardio_local_data_source.dart';
import '../../features/cardiovascular/data/repositories/cardio_repository_impl.dart';
import '../../features/cardiovascular/domain/repositories/cardio_repository.dart';
import '../../features/cardiovascular/domain/services/cardio_rules_service.dart';
import '../../features/cardiovascular/presentation/cubit/cardiovascular_cubit.dart';
import '../../features/cardiovascular/data/services/cardio_notification_service.dart';
import '../../features/arm_test/data/datasources/motion_data_sources.dart';
import '../../features/arm_test/data/processors/arm_imu_processor.dart';
import '../../features/arm_test/data/processors/motion_signal_processor.dart';
import '../../features/arm_test/data/repositories/arm_test_repository_impl.dart';
import '../../features/arm_test/domain/repositories/arm_test_repository.dart';
import '../../features/arm_test/domain/usecases/run_arm_test_usecase.dart';
import '../../features/arm_test/presentation/bloc/arm_test_bloc.dart';
import '../../features/face_test/data/datasources/face_capture_data_source.dart';
import '../../features/face_test/data/datasources/face_landmark_data_source.dart';
import '../../features/face_test/data/datasources/face_preview_context.dart';
import '../../features/face_test/data/datasources/face_preview_face_detector_data_source.dart';
import '../../features/face_test/data/datasources/facial_droop_model_data_source.dart';
import '../../features/face_test/data/processors/face_feature_builder.dart';
import '../../features/face_test/data/processors/face_preprocessor.dart';
import '../../features/face_test/data/repositories/face_test_repository_impl.dart';
import '../../features/face_test/domain/repositories/face_test_repository.dart';
import '../../features/face_test/domain/usecases/face_test_usecases.dart';
import '../../features/face_test/presentation/bloc/face_test_bloc.dart';
import '../../features/result_test/domain/services/score_engine.dart';
import '../../features/result_test/domain/usecases/calculate_final_assessment_usecase.dart';
import '../../features/result_test/presentation/bloc/result_test_bloc.dart';
import '../../features/speech_test/data/datasources/speech_recognition_data_source.dart';
import '../../features/speech_test/data/repositories/speech_test_repository_impl.dart';
import '../../features/speech_test/domain/repositories/speech_test_repository.dart';
import '../../features/speech_test/domain/services/personal_answer_validation_service.dart';
import '../../features/speech_test/domain/services/profile_fact_matcher.dart';
import '../../features/speech_test/domain/services/speak_prompt_factory.dart';
import '../../features/speech_test/domain/services/speak_scoring_service.dart';
import '../../features/speech_test/domain/usecases/run_speech_test_usecase.dart';
import '../../features/speech_test/presentation/bloc/speech_test_bloc.dart';
import '../../features/user_profile/data/datasources/user_profile_local_data_source.dart';
import '../../features/user_profile/data/repositories/user_profile_repository_impl.dart';
import '../../features/user_profile/domain/repositories/user_profile_repository.dart';
import '../../features/user_profile/domain/services/profile_recommendations_builder.dart';
import '../../features/user_profile/domain/services/profile_risk_scorer.dart';
import '../../features/user_profile/presentation/cubit/user_profile_cubit.dart';
import '../locale/language_repository.dart';
import '../locale/locale_cubit.dart';
import '../utils/app_config.dart';
import '../utils/config_loader.dart';
import '../utils/fast_test_session_manager.dart';

final GetIt getIt = GetIt.instance;

Future<void> configureDependencies() async {
  const ConfigLoader loader = ConfigLoader();
  final AppConfig config = await loader.load();
  final SharedPreferences sharedPreferences = await SharedPreferences.getInstance();

  getIt
    ..registerSingleton<AppConfig>(config)
    ..registerSingleton<SharedPreferences>(sharedPreferences)
    ..registerSingleton<FastTestSessionManager>(FastTestSessionManager())
    ..registerLazySingleton<LanguageRepository>(() => LanguageRepository(getIt()))
    ..registerSingleton<LocaleCubit>(LocaleCubit(getIt()))
    ..registerLazySingleton<UserProfileLocalDataSource>(() => UserProfileLocalDataSource(getIt()))
    ..registerLazySingleton<UserProfileRepository>(() => UserProfileRepositoryImpl(getIt()))
    ..registerLazySingleton<ProfileRiskScorer>(ProfileRiskScorer.new)
    ..registerLazySingleton<ProfileRecommendationsBuilder>(ProfileRecommendationsBuilder.new)
    ..registerFactory<UserProfileCubit>(() => UserProfileCubit(getIt(), getIt(), getIt()))
    ..registerLazySingleton<LiveSpeechCaptureBuffer>(LiveSpeechCaptureBuffer.new)
    ..registerLazySingleton<SpeechRecorderService>(
      () => config.useMocks ? MockSpeechRecorderService() : SpeechToTextSpeechRecorderService(getIt()),
    )
    ..registerLazySingleton<SpeechRecognitionService>(
      () => config.useMocks ? MockSpeechRecognitionService() : SpeechToTextRecognitionService(getIt()),
    )
    ..registerLazySingleton<SpeechTestRepository>(
      () => SpeechTestRepositoryImpl(recorderService: getIt(), recognitionService: getIt()),
    )
    ..registerLazySingleton<RunSpeechTestUseCase>(() => RunSpeechTestUseCase(getIt()))
    ..registerLazySingleton<ProfileFactMatcher>(ProfileFactMatcher.new)
    ..registerLazySingleton<PersonalAnswerValidationService>(() => PersonalAnswerValidationService(matcher: getIt()))
    ..registerLazySingleton<SpeakScoringService>(SpeakScoringService.new)
    ..registerLazySingleton<SpeakPromptFactory>(SpeakPromptFactory.new)
    ..registerFactory<SpeechTestBloc>(() => SpeechTestBloc(getIt(), getIt(), getIt(), getIt(), getIt()))
    ..registerLazySingleton<FaceCameraDataSource>(
      () => config.useMocks ? MockFaceDataSource() : CameraFaceDataSource(),
    )
    ..registerLazySingleton<FacePreviewContext>(FacePreviewContext.new)
    ..registerLazySingleton<FacePreviewFaceDetectorDataSource>(
      () => config.useMocks
          ? MockFacePreviewFaceDetectorDataSource()
          : MlKitFacePreviewFaceDetectorDataSource(cameraDataSource: getIt(), previewContext: getIt()),
    )
    ..registerLazySingleton<FacePreprocessor>(FacePreprocessor.new)
    ..registerLazySingleton<FaceFeatureBuilder>(FaceFeatureBuilder.new)
    ..registerLazySingleton<FaceLandmarkDataSource>(
      () => config.useMocks
          ? MockFaceLandmarkDataSource(config.face)
          : MlKitFaceLandmarkDataSource(config.face, getIt(), getIt(), getIt()),
    )
    ..registerLazySingleton<FacialDroopModelDataSource>(
      () => config.useMocks ? MockFacialDroopModelDataSource() : TfliteFacialDroopModelDataSource(config.face),
    )
    ..registerLazySingleton<FaceTestRepository>(
      () => FaceTestRepositoryImpl(
        cameraDataSource: getIt(),
        previewFaceDetectorDataSource: getIt(),
        landmarkDataSource: getIt(),
        modelDataSource: getIt(),
        config: config.face,
      ),
    )
    ..registerLazySingleton<StartFaceCameraUseCase>(() => StartFaceCameraUseCase(getIt()))
    ..registerLazySingleton<DetectFaceInPreviewUseCase>(() => DetectFaceInPreviewUseCase(getIt()))
    ..registerLazySingleton<CaptureFaceSeriesUseCase>(() => CaptureFaceSeriesUseCase(getIt()))
    ..registerLazySingleton<WatchFaceCaptureProgressUseCase>(() => WatchFaceCaptureProgressUseCase(getIt()))
    ..registerLazySingleton<BuildFinalFaceResultUseCase>(() => BuildFinalFaceResultUseCase(getIt()))
    ..registerLazySingleton<DisposeFaceCameraUseCase>(() => DisposeFaceCameraUseCase(getIt()))
    ..registerFactory<FaceTestBloc>(
      () => FaceTestBloc(
        startFaceCameraUseCase: getIt(),
        detectFaceInPreviewUseCase: getIt(),
        captureFaceSeriesUseCase: getIt(),
        watchFaceCaptureProgressUseCase: getIt(),
        buildFinalFaceResultUseCase: getIt(),
        disposeFaceCameraUseCase: getIt(),
        cameraDataSource: getIt(),
      ),
    )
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
    ..registerLazySingleton<ArmSensorService>(ArmSensorService.new)
    ..registerLazySingleton<ArmImuProcessor>(ArmImuProcessor.new)
    ..registerLazySingleton<FlutterTts>(FlutterTts.new)
    ..registerFactory<ArmTestBloc>(
      () => ArmTestBloc(
        getIt(),
        getIt(),
        getIt(),
        () => getIt<LocaleCubit>().state,
      ),
    )
    ..registerLazySingleton<ScoreEngine>(() => ScoreEngine(config.score))
    ..registerLazySingleton<CalculateFinalAssessmentUseCase>(
      () => CalculateFinalAssessmentUseCase(getIt()),
    )
    ..registerFactory<ResultTestBloc>(() => ResultTestBloc(getIt()))
    ..registerLazySingleton<CardioLocalDataSource>(() => CardioLocalDataSource(getIt()))
    ..registerLazySingleton<CardioRepository>(() => CardioRepositoryImpl(getIt()))
    ..registerLazySingleton<CardioRulesService>(CardioRulesService.new)
    ..registerLazySingleton<CardioNotificationService>(
      () => CardioNotificationService(
        localeProvider: () => getIt<LocaleCubit>().state,
      ),
    )
    ..registerFactory<CardiovascularCubit>(() => CardiovascularCubit(getIt(), getIt(), getIt()));

  await getIt<CardioNotificationService>().initialize();
}
