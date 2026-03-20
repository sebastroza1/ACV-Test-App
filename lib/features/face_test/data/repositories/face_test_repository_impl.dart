import '../../../../core/errors/app_result.dart';
import '../../../../core/utils/app_config.dart';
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
    required this.config,
  });

  final FaceCaptureDataSource captureDataSource;
  final FaceLandmarkDataSource landmarkDataSource;
  final FacialDroopModelDataSource modelDataSource;
  final FacePreprocessor preprocessor;
  final FaceConfig config;

  @override
  Future<AppResult<FaceAssessment>> runFaceAssessment() async {
    final FaceFrame frame = await captureDataSource.capture();
    final FaceFrame processedFrame = await preprocessor.preprocess(frame);
    final AppResult<List<double>> landmarksResult =
        await landmarkDataSource.extractLandmarks(processedFrame);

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

  Future<AppResult<FaceAssessment>> _predictFromLandmarks(
    List<double> landmarks,
  ) async {
    final AppResult<FacialDroopPrediction> predictionResult =
        await modelDataSource.predict(landmarks);

    return switch (predictionResult) {
      Success<FacialDroopPrediction>(:final data) => Success<FaceAssessment>(
          FaceAssessment(
            predictedLabel: data.label,
            confidence: data.confidence,
            score: _calculateScore(data),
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

  double _calculateScore(FacialDroopPrediction prediction) {
    if (prediction.label == 'palsy') {
      final double confidenceBoost =
          ((prediction.confidence - config.classifierThreshold).clamp(0, 1) as double) *
              30;
      return (55 + confidenceBoost).clamp(0, 100).toDouble();
    }

    final double confidencePenalty =
        ((1 - prediction.confidence).clamp(0, 1) as double) * 20;
    return (20 - confidencePenalty).clamp(0, 40).toDouble();
  }
}
