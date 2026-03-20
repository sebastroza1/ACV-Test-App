import '../../../../core/errors/app_result.dart';
import '../../domain/entities/face_assessment.dart';
import '../../domain/repositories/face_test_repository.dart';
import '../datasources/face_capture_data_source.dart';
import '../datasources/face_landmark_data_source.dart';
import '../datasources/facial_droop_model_data_source.dart';
import '../processors/face_preprocessor.dart';

class FaceTestRepositoryImpl implements FaceTestRepository {
  const FaceTestRepositoryImpl({
    required this.captureDataSource,
    required this.landmarkDataSource,
    required this.modelDataSource,
    required this.preprocessor,
  });

  final FaceCaptureDataSource captureDataSource;
  final FaceLandmarkDataSource landmarkDataSource;
  final FacialDroopModelDataSource modelDataSource;
  final FacePreprocessor preprocessor;

  @override
  Future<AppResult<FaceAssessment>> runFaceAssessment() async {
    final FaceFrame frame = await captureDataSource.capture();
    final FaceFrame processedFrame = await preprocessor.preprocess(frame);
    final AppResult<List<double>> landmarksResult = await landmarkDataSource.extractLandmarks(processedFrame);

    return switch (landmarksResult) {
      Success<List<double>>(:final data) => await _predictFromLandmarks(data),
      Failure<List<double>>() => const Success<FaceAssessment>(
          FaceAssessment(
            predictedLabel: 'controlled_failure',
            confidence: 0,
            score: 0,
            controlledFailure: true,
          ),
        ),
    };
  }

  Future<AppResult<FaceAssessment>> _predictFromLandmarks(List<double> landmarks) async {
    final AppResult<FacialDroopPrediction> predictionResult = await modelDataSource.predict(landmarks);
    return switch (predictionResult) {
      Success<FacialDroopPrediction>(:final data) => Success<FaceAssessment>(
          FaceAssessment(
            predictedLabel: data.label,
            confidence: data.confidence,
            score: data.label == 'palsy' ? 85 : 10,
            controlledFailure: false,
          ),
        ),
      Failure<FacialDroopPrediction>() => const Success<FaceAssessment>(
          FaceAssessment(
            predictedLabel: 'controlled_failure',
            confidence: 0,
            score: 0,
            controlledFailure: true,
          ),
        ),
    };
  }
}
