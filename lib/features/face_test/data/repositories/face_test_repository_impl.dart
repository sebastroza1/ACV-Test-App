import 'dart:async';

import 'package:flutter/foundation.dart';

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
  static final StreamController<FaceCaptureProgress> _progressController =
      StreamController<FaceCaptureProgress>.broadcast();

  @override
  Stream<FaceCaptureProgress> watchCaptureProgress() => _progressController.stream;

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
    // gestureType representa SOLO la condición de captura (neutral/feliz/enojado).
    // El modelo siempre predice caída facial (normal/palsy), nunca emoción.
    final List<FaceImageAnalysis> validItems = <FaceImageAnalysis>[];
    int attempts = 0;
    int captureErrors = 0;
    int noFaceErrors = 0;
    int analysisErrors = 0;
    int capturedCount = 0;
    int analyzedCount = 0;
    final List<FaceCaptureDiagnostic> seriesDiagnostics = <FaceCaptureDiagnostic>[];

    FaceCaptureDiagnostic buildDiagnostic({
      required String stage,
      required bool success,
      required String message,
      required int captureIndex,
      Map<String, Object?> extraData = const <String, Object?>{},
    }) {
      final FaceCaptureDiagnostic diagnostic = FaceCaptureDiagnostic(
        stage: stage,
        success: success,
        message: message,
        expressionType: request.gestureType,
        captureIndex: captureIndex,
        elapsedMs: DateTime.now().millisecondsSinceEpoch,
        extraData: extraData,
      );
      seriesDiagnostics.add(diagnostic);
      debugPrint('[face_trace][$stage] success=$success capture=$captureIndex msg=$message extra=$extraData');
      return diagnostic;
    }

    while (validItems.length < request.imageCount && attempts < request.maxAttempts) {
      attempts++;
      try {
        buildDiagnostic(stage: 'capture_started', success: true, message: 'Iniciando captura still', captureIndex: attempts);
        final FaceFrame captured = await cameraDataSource.captureStill();
        if (!captured.hasImageData) {
          captureErrors++;
          final FaceCaptureDiagnostic diagnostic = buildDiagnostic(
            stage: 'capture_failed',
            success: false,
            message: 'Bytes vacíos en captura',
            captureIndex: attempts,
          );
          _progressController.add(
            FaceCaptureProgress(
              captured: capturedCount,
              analyzed: analyzedCount,
              target: request.imageCount,
              message: 'error_captura',
              gestureType: request.gestureType,
              validCount: validItems.length,
              failedCount: captureErrors + noFaceErrors + analysisErrors,
              lastError: 'Error de captura',
              latestDiagnostic: diagnostic,
            ),
          );
          continue;
        }
        buildDiagnostic(stage: 'capture_success', success: true, message: 'Captura still exitosa', captureIndex: attempts);
        capturedCount++;
        final FaceCaptureDiagnostic capturedDiag = buildDiagnostic(
          stage: 'capture_success',
          success: true,
          message: 'Imagen capturada',
          captureIndex: attempts,
        );
        _progressController.add(
          FaceCaptureProgress(
            captured: capturedCount,
            analyzed: analyzedCount,
            target: request.imageCount,
            message: 'capturada',
            gestureType: request.gestureType,
            validCount: validItems.length,
            failedCount: captureErrors + noFaceErrors + analysisErrors,
            latestDiagnostic: capturedDiag,
          ),
        );
        final AppResult<FaceLandmarkExtractionResult> landmarkResult = await landmarkDataSource.extractLandmarks(captured);

        final FaceImageAnalysis? analysis = await landmarkResult.when(
          success: (FaceLandmarkExtractionResult landmarks) async {
            seriesDiagnostics.addAll(
              landmarks.diagnostics.map(
                (FaceCaptureDiagnostic item) => FaceCaptureDiagnostic(
                  stage: item.stage,
                  success: item.success,
                  message: item.message,
                  expressionType: request.gestureType,
                  captureIndex: attempts,
                  elapsedMs: item.elapsedMs,
                  extraData: item.extraData,
                ),
              ),
            );
            if (!landmarks.faceDetected || !landmarks.landmarksAvailable) {
              if (!landmarks.faceDetected) {
                noFaceErrors++;
                analyzedCount++;
                final FaceCaptureDiagnostic diagnostic = buildDiagnostic(
                  stage: 'series_frame_rejected',
                  success: false,
                  message: landmarks.errorMessage ?? 'No se detectó rostro en la imagen capturada',
                  captureIndex: attempts,
                );
                _progressController.add(
                  FaceCaptureProgress(
                    captured: capturedCount,
                    analyzed: analyzedCount,
                    target: request.imageCount,
                    message: 'sin_rostro',
                    gestureType: request.gestureType,
                    validCount: validItems.length,
                    failedCount: captureErrors + noFaceErrors + analysisErrors,
                    lastError: 'No se detectó rostro en la imagen capturada',
                    lastTechnicalMessage: landmarks.errorMessage,
                    latestDiagnostic: diagnostic,
                  ),
                );
              } else {
                analysisErrors++;
                analyzedCount++;
                final FaceCaptureDiagnostic diagnostic = buildDiagnostic(
                  stage: 'series_frame_rejected',
                  success: false,
                  message: landmarks.errorMessage ?? 'Frame descartado durante análisis',
                  captureIndex: attempts,
                );
                _progressController.add(
                  FaceCaptureProgress(
                    captured: capturedCount,
                    analyzed: analyzedCount,
                    target: request.imageCount,
                    message: 'descartada',
                    gestureType: request.gestureType,
                    validCount: validItems.length,
                    failedCount: captureErrors + noFaceErrors + analysisErrors,
                    lastError: landmarks.errorMessage ?? 'Imagen descartada',
                    lastTechnicalMessage: 'focus=${landmarks.focusScore} landmarks=${landmarks.landmarkCount}',
                    latestDiagnostic: diagnostic,
                  ),
                );
              }
              return null;
            }

            final AppResult<FacialDroopPrediction> predictionResult = await modelDataSource.predict(landmarks.vector);
            return predictionResult.when(
              success: (FacialDroopPrediction prediction) {
                final FaceCaptureDiagnostic diagnostic = buildDiagnostic(
                  stage: 'series_frame_accepted',
                  success: true,
                  message: 'Frame aceptado con inferencia',
                  captureIndex: attempts,
                  extraData: <String, Object?>{
                    'droopScore': prediction.droopScore,
                    'threshold': prediction.thresholdUsed,
                    'landmarks': landmarks.landmarkCount,
                  },
                );
                return FaceImageAnalysis(
                  imageIndex: validItems.length + 1,
                  gestureType: request.gestureType,
                  timestamp: DateTime.now(),
                  faceDetected: true,
                  landmarksAvailable: true,
                  boundingBox: landmarks.boundingBox,
                  cropSize: landmarks.cropSize,
                  focusScore: landmarks.focusScore,
                  blurPassed: landmarks.blurPassed,
                  landmarkCount: landmarks.landmarkCount,
                  vectorLengthValid: landmarks.vectorLengthValid,
                  predictedLabel: prediction.label,
                  confidence: prediction.confidence,
                  droopScore: prediction.droopScore,
                  thresholdUsed: prediction.thresholdUsed,
                  diagnostics: <FaceCaptureDiagnostic>[diagnostic],
                );
              },
              failure: (AppError error) {
                analysisErrors++;
                analyzedCount++;
                final FaceCaptureDiagnostic diagnostic = buildDiagnostic(
                  stage: 'tflite_predict_failed',
                  success: false,
                  message: error.message,
                  captureIndex: attempts,
                  extraData: <String, Object?>{'code': error.code},
                );
                _progressController.add(
                  FaceCaptureProgress(
                    captured: capturedCount,
                    analyzed: analyzedCount,
                    target: request.imageCount,
                    message: 'error_analisis',
                    gestureType: request.gestureType,
                    validCount: validItems.length,
                    failedCount: captureErrors + noFaceErrors + analysisErrors,
                    lastError: _humanReadablePredictError(error),
                    lastTechnicalMessage: '${error.code}: ${error.message}',
                    latestDiagnostic: diagnostic,
                  ),
                );
                return null;
              },
            );
          },
          failure: (AppError error) async {
            analysisErrors++;
            analyzedCount++;
            final FaceCaptureDiagnostic diagnostic = buildDiagnostic(
              stage: 'series_frame_rejected',
              success: false,
              message: error.message,
              captureIndex: attempts,
              extraData: <String, Object?>{'code': error.code},
            );
            _progressController.add(
              FaceCaptureProgress(
                captured: capturedCount,
                analyzed: analyzedCount,
                target: request.imageCount,
                message: 'error_analisis',
                gestureType: request.gestureType,
                validCount: validItems.length,
                failedCount: captureErrors + noFaceErrors + analysisErrors,
                lastError: error.message,
                lastTechnicalMessage: '${error.code}: ${error.message}',
                latestDiagnostic: diagnostic,
              ),
            );
            return null;
          },
        );

        if (analysis != null) {
          analyzedCount++;
          validItems.add(analysis);
          final FaceCaptureDiagnostic diagnostic = buildDiagnostic(
            stage: 'series_frame_accepted',
            success: true,
            message: 'Frame agregado a la serie',
            captureIndex: attempts,
          );
          _progressController.add(
            FaceCaptureProgress(
              captured: capturedCount,
              analyzed: analyzedCount,
              target: request.imageCount,
              message: 'analizada',
              gestureType: request.gestureType,
              validCount: validItems.length,
              failedCount: captureErrors + noFaceErrors + analysisErrors,
              latestDiagnostic: diagnostic,
            ),
          );
          debugPrint('[face_capture] valid_frame=${validItems.length}/${request.imageCount}');
        }
      } catch (error) {
        debugPrint('[face_capture] capture_attempt_error=$error');
        captureErrors++;
      }

      await Future<void>.delayed(Duration(milliseconds: request.captureIntervalMs));
    }

    if (validItems.length < request.minValidFrames) {
      debugPrint('[face_capture] insufficient_valid_frames ${validItems.length}/${request.minValidFrames}');
      final AppError failure = _buildCaptureFailure(
        captureErrors: captureErrors,
        noFaceErrors: noFaceErrors,
        analysisErrors: analysisErrors,
      );
      return Failure<FaceSeriesAnalysis>(
        failure,
      );
    }

    return Success<FaceSeriesAnalysis>(_buildSeriesSummary(request.gestureType, validItems, request.imageCount));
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
    debugPrint('[face_trace][series_summary_built] gesture=${gestureType.name} valid=${valid.length} score=$avgScore label=${label.name}');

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
    debugPrint('[face_trace][final_result_built] score=$globalScore confidence=$globalConfidence label=${finalLabel.name}');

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

  AppError _buildCaptureFailure({
    required int captureErrors,
    required int noFaceErrors,
    required int analysisErrors,
  }) {
    if (captureErrors >= noFaceErrors && captureErrors >= analysisErrors) {
      return const AppError(
        message: 'Error al capturar imagen. Reintenta enfocando el rostro.',
        code: 'face_capture_image_error',
      );
    }
    if (noFaceErrors >= analysisErrors) {
      return const AppError(
        message: 'No se detectaron rostros válidos durante la ráfaga.',
        code: 'face_no_face_detected',
      );
    }
    return const AppError(
      message: 'Error al analizar capturas faciales.',
      code: 'face_analysis_error',
    );
  }

  String _humanReadablePredictError(AppError error) {
    return switch (error.code) {
      'face_tflite_not_loaded' => 'Modelo no cargado. Falta el archivo .tflite en assets/models',
      'face_invalid_input_dim' => 'Falló la inferencia por dimensión de entrada inválida',
      'face_inference_failed' => 'Falló la inferencia del modelo',
      _ => error.message,
    };
  }
}
