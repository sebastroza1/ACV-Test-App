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

class FaceTestRepositoryImpl implements FaceTestRepository {
  const FaceTestRepositoryImpl({
    required this.cameraDataSource,
    required this.previewFaceDetectorDataSource,
    required this.landmarkDataSource,
    required this.modelDataSource,
    required this.config,
  });

  final FaceCameraDataSource cameraDataSource;
  final FacePreviewFaceDetectorDataSource previewFaceDetectorDataSource;
  final FaceLandmarkDataSource landmarkDataSource;
  final FacialDroopModelDataSource modelDataSource;
  final FaceConfig config;

  @override
  Future<AppResult<void>> initializeCamera() async {
    try {
      await cameraDataSource.initializeFrontCamera();
      return const Success<void>(null);
    } catch (_) {
      return const Failure<void>(AppError(message: 'Unable to initialize face camera', code: 'face_camera_init_failed'));
    }
  }

  @override
  Stream<FaceDetectionStatus> watchPreviewDetection() => previewFaceDetectorDataSource.watchFaceDetection();

  @override
  Future<AppResult<FaceSeriesAnalysis>> captureAndAnalyzeSeries(FaceCaptureRequest request) async {
    final List<FaceImageAnalysis> validItems = <FaceImageAnalysis>[];
    int attempts = 0;

    while (validItems.length < request.imageCount && attempts < request.maxAttempts) {
      attempts++;
      try {
        final FaceFrame captured = await cameraDataSource.captureStill();
        final AppResult<FaceLandmarkExtractionResult> landmarkResult = await landmarkDataSource.extractLandmarks(captured);

        final FaceImageAnalysis? analysis = await landmarkResult.when(
          success: (FaceLandmarkExtractionResult landmarks) async {
            if (!landmarks.faceDetected || !landmarks.landmarksAvailable) {
              return null;
            }

            final AppResult<FacialDroopPrediction> predictionResult = await modelDataSource.predict(landmarks.vector);
            return predictionResult.when(
              success: (FacialDroopPrediction prediction) {
                return FaceImageAnalysis(
                  imageIndex: validItems.length + 1,
                  gestureType: request.gestureType,
                  faceDetected: true,
                  landmarksAvailable: true,
                  predictedLabel: prediction.label,
                  confidence: prediction.confidence,
                  droopScore: prediction.droopScore,
                  thresholdUsed: prediction.thresholdUsed,
                );
              },
              failure: (_) => null,
            );
          },
          failure: (_) async => null,
        );

        if (analysis != null) {
          validItems.add(analysis);
        }
      } catch (_) {}

      await Future<void>.delayed(Duration(milliseconds: request.captureIntervalMs));
    }

    if (validItems.isEmpty) {
      return const Failure<FaceSeriesAnalysis>(
        AppError(
          message: 'No se lograron imágenes válidas para este gesto',
          code: 'face_not_enough_valid_frames',
        ),
      );
    }

    final List<FaceImageAnalysis> completedItems = List<FaceImageAnalysis>.from(validItems);
    while (completedItems.length < request.imageCount) {
      completedItems.add(
        FaceImageAnalysis(
          imageIndex: completedItems.length + 1,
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

    return Success<FaceSeriesAnalysis>(_buildSeriesSummary(request.gestureType, completedItems, request.imageCount));
  }

  FaceSeriesAnalysis _buildSeriesSummary(
    FaceGestureType gestureType,
    List<FaceImageAnalysis> items,
    int expectedImages,
  ) {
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
      totalImages: expectedImages,
      validAnalyses: valid.length,
      inconclusiveCount: expectedImages - valid.length,
      individualResults: items,
      averageConfidence: avgConfidence,
      averageDroopScore: avgScore,
      finalSeriesLabel: label,
      facialDroopDetected: label == FacePredictionLabel.palsy,
      severity: _severityFromScore(avgScore),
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

    final FaceSeriesAnalysis worstSeries = all.reduce(
      (FaceSeriesAnalysis a, FaceSeriesAnalysis b) => a.averageDroopScore >= b.averageDroopScore ? a : b,
    );

    final FaceRiskSeverity severity = _severityFromScore(globalScore);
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
        summaryMessage: _summaryFromSeverity(severity),
        severity: severity,
        mostCompromisedGesture: worstSeries.gestureType,
      ),
    );
  }

  @override
  Future<void> disposeCamera() async {
    await previewFaceDetectorDataSource.dispose();
    await landmarkDataSource.dispose();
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

  FaceRiskSeverity _severityFromScore(double score) {
    if (score >= 0.70) {
      return FaceRiskSeverity.high;
    }
    if (score >= 0.55) {
      return FaceRiskSeverity.moderate;
    }
    if (score >= config.classifierThreshold) {
      return FaceRiskSeverity.mild;
    }
    return FaceRiskSeverity.none;
  }

  String _summaryFromSeverity(FaceRiskSeverity severity) {
    return switch (severity) {
      FaceRiskSeverity.none => 'sin indicios relevantes',
      FaceRiskSeverity.mild => 'sospecha leve',
      FaceRiskSeverity.moderate => 'sospecha moderada',
      FaceRiskSeverity.high => 'sospecha alta',
    };
  }
}
