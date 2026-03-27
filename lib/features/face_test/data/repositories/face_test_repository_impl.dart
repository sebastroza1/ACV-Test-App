import 'dart:async';

import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../../../core/utils/app_config.dart';
import '../../domain/entities/face_assessment.dart';
import '../../domain/repositories/face_test_repository.dart';
import '../datasources/face_capture_data_source.dart';
import '../datasources/face_landmark_data_source.dart';
import '../datasources/face_preview_face_detector_data_source.dart';
import '../datasources/facial_droop_model_data_source.dart';
import '../processors/face_preprocessor.dart';

class FaceTestRepositoryImpl implements FaceTestRepository {
  const FaceTestRepositoryImpl({
    required this.cameraDataSource,
    required this.previewFaceDetectorDataSource,
    required this.landmarkDataSource,
    required this.modelDataSource,
    required this.preprocessor,
    required this.config,
  });

  final FaceCameraDataSource cameraDataSource;
  final FacePreviewFaceDetectorDataSource previewFaceDetectorDataSource;
  final FaceLandmarkDataSource landmarkDataSource;
  final FacialDroopModelDataSource modelDataSource;
  final FacePreprocessor preprocessor;
  final FaceConfig config;

  @override
  Future<AppResult<void>> initializeCamera() async {
    try {
      await cameraDataSource.initializeFrontCamera();
      return const Success<void>(null);
    } catch (error) {
      return const Failure<void>(AppError(message: 'Unable to initialize face camera', code: 'face_camera_init_failed'));
    }
  }

  @override
  Stream<FaceDetectionStatus> watchPreviewDetection() => previewFaceDetectorDataSource.watchFaceDetection();

  @override
  Future<AppResult<FaceSeriesAnalysis>> captureAndAnalyzeSeries(FaceCaptureRequest request) async {
    final List<FaceImageAnalysis> items = <FaceImageAnalysis>[];

    for (int i = 0; i < request.imageCount; i++) {
      try {
        final FaceFrame captured = await cameraDataSource.captureStill();
        final FaceFrame processed = await preprocessor.preprocess(captured);
        final AppResult<FaceLandmarkExtractionResult> landmarkResult =
            await landmarkDataSource.extractLandmarks(processed);

        final FaceImageAnalysis analysis = await landmarkResult.when(
        success: (FaceLandmarkExtractionResult landmarks) async {
          if (!landmarks.faceDetected || !landmarks.landmarksAvailable) {
            return FaceImageAnalysis(
              imageIndex: i + 1,
              gestureType: request.gestureType,
              faceDetected: landmarks.faceDetected,
              landmarksAvailable: landmarks.landmarksAvailable,
              predictedLabel: FacePredictionLabel.inconclusive,
              confidence: 0,
              droopScore: 0,
              thresholdUsed: config.classifierThreshold,
            );
          }

          final AppResult<FacialDroopPrediction> predictionResult = await modelDataSource.predict(landmarks.vector);

          return predictionResult.when(
            success: (FacialDroopPrediction prediction) => FaceImageAnalysis(
              imageIndex: i + 1,
              gestureType: request.gestureType,
              faceDetected: true,
              landmarksAvailable: true,
              predictedLabel: prediction.label,
              confidence: prediction.confidence,
              droopScore: prediction.droopScore,
              thresholdUsed: prediction.thresholdUsed,
            ),
            failure: (_) => FaceImageAnalysis(
              imageIndex: i + 1,
              gestureType: request.gestureType,
              faceDetected: true,
              landmarksAvailable: true,
              predictedLabel: FacePredictionLabel.inconclusive,
              confidence: 0,
              droopScore: 0,
              thresholdUsed: config.classifierThreshold,
            ),
          );
        },
        failure: (_) async => FaceImageAnalysis(
          imageIndex: i + 1,
          gestureType: request.gestureType,
          faceDetected: false,
          landmarksAvailable: false,
          predictedLabel: FacePredictionLabel.inconclusive,
          confidence: 0,
          droopScore: 0,
          thresholdUsed: config.classifierThreshold,
        ),
      );

        items.add(analysis);
      } catch (_) {
        items.add(
          FaceImageAnalysis(
            imageIndex: i + 1,
            gestureType: request.gestureType,
            faceDetected: false,
            landmarksAvailable: false,
            predictedLabel: FacePredictionLabel.inconclusive,
            confidence: 0,
            droopScore: 0,
            thresholdUsed: config.classifierThreshold,
          ),
        );
      }
      await Future<void>.delayed(Duration(milliseconds: request.captureIntervalMs));
    }

    return Success<FaceSeriesAnalysis>(_buildSeriesSummary(request.gestureType, items));
  }

  FaceSeriesAnalysis _buildSeriesSummary(FaceGestureType gestureType, List<FaceImageAnalysis> items) {
    final List<FaceImageAnalysis> valid =
        items.where((FaceImageAnalysis item) => item.predictedLabel != FacePredictionLabel.inconclusive).toList();

    final double avgConfidence = valid.isEmpty
        ? 0
        : valid.map((FaceImageAnalysis e) => e.confidence).reduce((double a, double b) => a + b) / valid.length;
    final double avgScore = valid.isEmpty
        ? 0
        : valid.map((FaceImageAnalysis e) => e.droopScore).reduce((double a, double b) => a + b) / valid.length;

    final FacePredictionLabel label = valid.isEmpty
        ? FacePredictionLabel.inconclusive
        : avgScore >= config.classifierThreshold
            ? FacePredictionLabel.palsy
            : FacePredictionLabel.normal;

    return FaceSeriesAnalysis(
      gestureType: gestureType,
      totalImages: items.length,
      validAnalyses: valid.length,
      inconclusiveCount: items.length - valid.length,
      individualResults: items,
      averageConfidence: avgConfidence,
      averageDroopScore: avgScore,
      finalSeriesLabel: label,
      facialDroopDetected: label == FacePredictionLabel.palsy,
    );
  }

  @override
  Future<AppResult<FaceTestResult>> buildFinalResult({
    required FaceSeriesAnalysis neutralSeries,
    required FaceSeriesAnalysis smileSeries,
    required FaceSeriesAnalysis angrySeries,
  }) async {
    final List<FaceSeriesAnalysis> all = <FaceSeriesAnalysis>[neutralSeries, smileSeries, angrySeries];
    final List<FaceSeriesAnalysis> valid =
        all.where((FaceSeriesAnalysis item) => item.finalSeriesLabel != FacePredictionLabel.inconclusive).toList();

    final double globalScore = valid.isEmpty
        ? 0
        : valid.map((FaceSeriesAnalysis e) => e.averageDroopScore).reduce((double a, double b) => a + b) / valid.length;
    final double globalConfidence = valid.isEmpty
        ? 0
        : valid.map((FaceSeriesAnalysis e) => e.averageConfidence).reduce((double a, double b) => a + b) /
            valid.length;

    final FacePredictionLabel finalLabel = valid.isEmpty
        ? FacePredictionLabel.inconclusive
        : globalScore >= config.classifierThreshold
            ? FacePredictionLabel.palsy
            : FacePredictionLabel.normal;

    final bool droopDetected = finalLabel == FacePredictionLabel.palsy;

    return Success<FaceTestResult>(
      FaceTestResult(
        neutralSeriesResult: neutralSeries,
        smileSeriesResult: smileSeries,
        angrySeriesResult: angrySeries,
        globalAverageScore: globalScore,
        globalAverageConfidence: globalConfidence,
        finalFaceLabel: finalLabel,
        facialDroopDetected: droopDetected,
        summaryMessage: droopDetected ? 'face_result_detected' : 'face_result_not_detected',
      ),
    );
  }

  @override
  Future<void> disposeCamera() async {
    await previewFaceDetectorDataSource.dispose();
    await cameraDataSource.dispose();
  }

  @override
  Future<AppResult<FaceAssessment>> runFaceAssessment() async {
    final AppResult<FaceSeriesAnalysis> series =
        await captureAndAnalyzeSeries(const FaceCaptureRequest(gestureType: FaceGestureType.neutral));

    return series.when(
      success: (FaceSeriesAnalysis value) => Success<FaceAssessment>(
        FaceAssessment(
          predictedLabel: value.finalSeriesLabel.name,
          confidence: value.averageConfidence,
          score: value.averageDroopScore * 100,
          controlledFailure: value.finalSeriesLabel == FacePredictionLabel.inconclusive,
        ),
      ),
      failure: (_) => const Success<FaceAssessment>(
        FaceAssessment(predictedLabel: 'inconclusive', confidence: 0, score: 0, controlledFailure: true),
      ),
    );
  }
}
