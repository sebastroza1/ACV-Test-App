import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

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
  static const List<String> _supportedModelAssets = <String>[
    'artifacts/palsy_facemesh_mobile.tflite',
    'artifacts/palsy_facemesh_mlp.tflite',
  ];
  static final StreamController<FaceCaptureProgress> _progressController =
      StreamController<FaceCaptureProgress>.broadcast();

  @override
  Stream<FaceCaptureProgress> watchCaptureProgress() => _progressController.stream;

  @override
  Future<AppResult<void>> initializeCamera() async {
    try {
      debugPrint('[FACE_CAMERA] initializing_face_camera');
      await cameraDataSource.initializeFrontCamera();
      debugPrint('[FACE_RUNTIME] spec_load_attempt path=${config.featureSpecAssetPath}');
      try {
        await rootBundle.loadString(config.featureSpecAssetPath);
        debugPrint('[FACE_RUNTIME] spec_loaded path=${config.featureSpecAssetPath}');
      } catch (error) {
        debugPrint('[FACE_RUNTIME] spec_load_failed error=$error');
        return const Failure<void>(
          AppError(message: 'No se pudo cargar artifacts/feature_spec.json', code: 'face_feature_spec_invalid'),
        );
      }

      if (!_supportedModelAssets.contains(config.modelAssetPath)) {
        return Failure<void>(
          AppError(
            message: 'Modelo no soportado para flujo mobile: ${config.modelAssetPath}',
            code: 'face_tflite_not_loaded',
          ),
        );
      }

      final List<String> modelCandidates = <String>[
        config.modelAssetPath,
        ..._supportedModelAssets.where((String path) => path != config.modelAssetPath),
      ];
      bool modelLoaded = false;
      for (final String candidate in modelCandidates) {
        debugPrint('[FACE_RUNTIME] model_load_attempt path=$candidate');
        try {
          final Interpreter warmupInterpreter = await Interpreter.fromAsset(candidate);
          warmupInterpreter.close();
          modelLoaded = true;
          if (candidate != config.modelAssetPath) {
            debugPrint('[FACE_RUNTIME] model_asset_fallback_used configured=${config.modelAssetPath} loaded=$candidate');
          }
          debugPrint('[FACE_RUNTIME] model_asset_loaded path=$candidate');
          break;
        } catch (error) {
          debugPrint('[FACE_RUNTIME] model_load_failed path=$candidate error=$error');
        }
      }
      if (!modelLoaded) {
        return Failure<void>(
          AppError(
            message: 'No se pudo cargar el modelo facial (intentados: ${modelCandidates.join(', ')})',
            code: 'face_tflite_not_loaded',
          ),
        );
      }

      return const Success<void>(null);
    } catch (error) {
      debugPrint('[FACE_ERROR][FACE_CAMERA] initialize_failed error=$error');
      return const Failure<void>(AppError(message: 'No fue posible iniciar la cámara facial', code: 'face_camera_init_failed'));
    }
  }

  @override
  Stream<FaceDetectionStatus> watchPreviewDetection() => previewFaceDetectorDataSource.watchFaceDetection();

  @override
  Future<AppResult<FaceSeriesAnalysis>> captureAndAnalyzeSeries(FaceCaptureRequest request) async {
    final List<FaceImageAnalysis> validItems = <FaceImageAnalysis>[];
    int attempts = 0;
    int captureErrors = 0;
    int noFaceErrors = 0;
    int analysisErrors = 0;
    int pipelineMismatchErrors = 0;
    int capturedCount = 0;
    int analyzedCount = 0;

    debugPrint(
      '[FACE_ANALYSIS] start_capture_series gesture=${request.gestureType.name} '
      'target_valid_frames=${request.minValidFrames} image_target=${request.imageCount} max_attempts=${request.maxAttempts}',
    );
    _progressController.add(
      FaceCaptureProgress(captured: 0, analyzed: 0, target: request.imageCount, message: 'capture_started'),
    );

    while (validItems.length < request.imageCount && attempts < request.maxAttempts) {
      attempts++;
      final int remainingAttempts = request.maxAttempts - attempts + 1;
      final int failedFrames = captureErrors + noFaceErrors + analysisErrors;
      final int remainingPossibleValidFrames = validItems.length + remainingAttempts;
      debugPrint(
        '[FACE_ANALYSIS] current_attempt=$attempts '
        'valid_frames_count=${validItems.length} failed_frames_count=$failedFrames '
        'remaining_attempts=$remainingAttempts remaining_possible_valid_frames=$remainingPossibleValidFrames',
      );
      // Abort only when it is mathematically impossible to reach min valid frames.
      if (remainingPossibleValidFrames < request.minValidFrames) {
        debugPrint(
          '[FACE_ANALYSIS] abort_decision reason=insufficient_possible_valid block_continues=false '
          'math=valid(${validItems.length})+remaining_attempts($remainingAttempts)='
          '$remainingPossibleValidFrames < min_valid(${request.minValidFrames})',
        );
        break;
      }
      debugPrint('[FACE_ANALYSIS] abort_decision reason=none block_continues=true');
      try {
        final FaceFrame captured = await cameraDataSource.captureStill();
        if (!captured.hasImageData) {
          captureErrors++;
          _progressController.add(
            FaceCaptureProgress(captured: capturedCount, analyzed: analyzedCount, target: request.imageCount, message: 'capture_failed'),
          );
          continue;
        }

        capturedCount++;
        debugPrint('[FACE_CAMERA] image_captured index=$capturedCount/${request.imageCount}');
        _progressController.add(
          FaceCaptureProgress(
            captured: capturedCount,
            analyzed: analyzedCount,
            target: request.imageCount,
            message: 'captured_$capturedCount',
          ),
        );
        _progressController.add(
          FaceCaptureProgress(
            captured: capturedCount,
            analyzed: analyzedCount,
            target: request.imageCount,
            message: 'analyzing_$capturedCount',
          ),
        );
        final AppResult<FaceLandmarkExtractionResult> landmarkResult = await landmarkDataSource.extractLandmarks(captured);

        final FaceImageAnalysis? analysis = await landmarkResult.when(
          success: (FaceLandmarkExtractionResult landmarks) async {
            if (!landmarks.faceDetected) {
              noFaceErrors++;
              analyzedCount++;
              debugPrint('[FACE_ERROR][FACE_MESH] no_face_detected_on_image index=$capturedCount');
              _progressController.add(
                FaceCaptureProgress(
                  captured: capturedCount,
                  analyzed: analyzedCount,
                  target: request.imageCount,
                  message: 'no_face_$capturedCount',
                ),
              );
              return null;
            }

            if (!landmarks.landmarksAvailable) {
              analysisErrors++;
              analyzedCount++;
              debugPrint('[FACE_ERROR][FACE_MESH] landmarks_missing_on_image index=$capturedCount');
              _progressController.add(
                FaceCaptureProgress(
                  captured: capturedCount,
                  analyzed: analyzedCount,
                  target: request.imageCount,
                  message: 'landmarks_failed_$capturedCount',
                ),
              );
              return null;
            }

            final AppResult<FacialDroopPrediction> predictionResult = await modelDataSource.predict(
              landmarks.vector,
              debugFrameId: landmarks.debugFrameId,
            );
            return predictionResult.when(
              success: (FacialDroopPrediction prediction) {
                debugPrint('[FACE_ANALYSIS] score_image_$capturedCount=${prediction.droopScore.toStringAsFixed(4)}');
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
              failure: (AppError error) {
                analysisErrors++;
                if (error.code == 'face_pipeline_mismatch') {
                  pipelineMismatchErrors++;
                  debugPrint('[FACE_DIAG] frame_marked_invalid reason=face_pipeline_mismatch block_continues=true');
                }
                analyzedCount++;
                debugPrint('[FACE_ERROR][FACE_MODEL] inference_failed index=$capturedCount code=${error.code}');
                _progressController.add(
                  FaceCaptureProgress(
                    captured: capturedCount,
                    analyzed: analyzedCount,
                    target: request.imageCount,
                    message: 'inference_failed_$capturedCount',
                  ),
                );
                return null;
              },
            );
          },
          failure: (AppError error) async {
            analysisErrors++;
            if (error.code == 'face_pipeline_mismatch') {
              pipelineMismatchErrors++;
              debugPrint('[FACE_DIAG] frame_marked_invalid reason=face_pipeline_mismatch block_continues=true');
            }
            analyzedCount++;
            debugPrint('[FACE_ERROR][FACE_ANALYSIS] landmark_pipeline_failed index=$capturedCount code=${error.code}');
            _progressController.add(
              FaceCaptureProgress(
                captured: capturedCount,
                analyzed: analyzedCount,
                target: request.imageCount,
                message: 'analysis_failed_$capturedCount',
              ),
            );
            return null;
          },
        );

        if (analysis != null) {
          analyzedCount++;
          validItems.add(analysis);
          _progressController.add(
            FaceCaptureProgress(
              captured: capturedCount,
              analyzed: analyzedCount,
              target: request.imageCount,
              message: 'analyzed_${analysis.imageIndex}',
            ),
          );
        }
      } catch (error) {
        debugPrint('[FACE_ERROR][FACE_CAMERA] capture_attempt_error=$error');
        captureErrors++;
      }

      debugPrint(
        '[FACE_ANALYSIS] valid_frames_count=${validItems.length} '
        'failed_frames_count=${captureErrors + noFaceErrors + analysisErrors} attempts=$attempts/${request.maxAttempts}',
      );
      await Future<void>.delayed(Duration(milliseconds: request.captureIntervalMs));
    }

    if (validItems.length < request.minValidFrames) {
      debugPrint('[FACE_ERROR][FACE_ANALYSIS] abort_reason=insufficient_valid_frames ${validItems.length}/${request.minValidFrames} capture=$captureErrors noface=$noFaceErrors analysis=$analysisErrors');
      final AppError failure = _buildCaptureFailure(
        captureErrors: captureErrors,
        noFaceErrors: noFaceErrors,
        analysisErrors: analysisErrors,
        pipelineMismatchErrors: pipelineMismatchErrors,
      );
      return Failure<FaceSeriesAnalysis>(failure);
    }

    final FaceSeriesAnalysis summary = _buildSeriesSummary(request.gestureType, validItems, request.imageCount);
    debugPrint('[FACE_ANALYSIS] block_average gesture=${request.gestureType.name} avg=${summary.averageDroopScore.toStringAsFixed(4)} valid=${summary.validAnalyses}');
    return Success<FaceSeriesAnalysis>(summary);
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
    final double mobileThreshold = _resolveMobileThreshold(valid);

    final FacePredictionLabel label = valid.isEmpty
        ? FacePredictionLabel.inconclusive
        : avgScore >= mobileThreshold
            ? FacePredictionLabel.palsy
            : FacePredictionLabel.normal;

    if (valid.isNotEmpty) {
      final double minScore = valid.map((FaceImageAnalysis e) => e.droopScore).reduce((double a, double b) => a < b ? a : b);
      final double maxScore = valid.map((FaceImageAnalysis e) => e.droopScore).reduce((double a, double b) => a > b ? a : b);
      final bool saturated = minScore >= 0.995;
      final bool almostFlat = (maxScore - minScore).abs() < 0.005;
      if (saturated || almostFlat) {
        debugPrint('[FACE_ERROR] suspicious_score_distribution gesture=${gestureType.name} min=$minScore max=$maxScore count=${valid.length}');
        debugPrint('[FACE_ERROR] training_pipeline_mismatch_detected reason=suspicious_score_distribution');
      }
    }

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
      severity: _severityFromScore(avgScore, thresholdOverride: mobileThreshold),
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

    final double mobileThreshold = _resolveMobileThreshold(
      valid.expand((FaceSeriesAnalysis s) => s.individualResults).where((FaceImageAnalysis i) => i.predictedLabel != FacePredictionLabel.inconclusive).toList(),
    );

    final FacePredictionLabel finalLabel = valid.isEmpty
        ? FacePredictionLabel.inconclusive
        : globalScore >= mobileThreshold
            ? FacePredictionLabel.palsy
            : FacePredictionLabel.normal;

    final FaceSeriesAnalysis worstSeries = all.reduce(
      (FaceSeriesAnalysis a, FaceSeriesAnalysis b) => a.averageDroopScore >= b.averageDroopScore ? a : b,
    );

    final FaceRiskSeverity severity = _severityFromScore(globalScore, thresholdOverride: mobileThreshold);
    final bool droopDetected = finalLabel == FacePredictionLabel.palsy;

    debugPrint('[FACE_ANALYSIS] final_summary global=${globalScore.toStringAsFixed(4)} label=${finalLabel.name}');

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
    debugPrint('[FACE_UI] releasing_face_resources');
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



  double _resolveMobileThreshold(List<FaceImageAnalysis> analyses) {
    if (analyses.isEmpty) {
      return config.classifierThreshold;
    }
    final double sum = analyses.map((FaceImageAnalysis e) => e.thresholdUsed).reduce((double a, double b) => a + b);
    final double threshold = sum / analyses.length;
    debugPrint('[FACE_ANALYSIS] runtime_mobile_threshold=${threshold.toStringAsFixed(4)} source=prediction');
    return threshold;
  }
  FaceRiskSeverity _severityFromScore(double score, {double? thresholdOverride}) {
    final double threshold = thresholdOverride ?? config.classifierThreshold;
    if (score >= 0.70) {
      return FaceRiskSeverity.high;
    }
    if (score >= 0.55) {
      return FaceRiskSeverity.moderate;
    }
    if (score >= threshold) {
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
    required int pipelineMismatchErrors,
  }) {
    if (pipelineMismatchErrors > 0 && pipelineMismatchErrors >= analysisErrors - pipelineMismatchErrors) {
      return const AppError(
        message: 'No fue posible analizar correctamente esta captura. Se detectó inconsistencia en el pipeline facial.',
        code: 'face_pipeline_mismatch',
      );
    }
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

  Future<AppResult<Map<String, dynamic>>> compareTrainingCompatiblePipeline(FaceFrame frame) async {
    final AppResult<TrainingCompatiblePipelineDebug> extraction = await landmarkDataSource.compareTrainingCompatiblePipeline(frame);
    return extraction.when(
      success: (TrainingCompatiblePipelineDebug debug) async {
        final List<double> raw = (debug.toJson()['first_20_features_raw'] as List<dynamic>).map((dynamic v) => (v as num).toDouble()).toList(growable: false);
        if (raw.isEmpty) {
          return Success<Map<String, dynamic>>(
            <String, dynamic>{
              ...debug.toJson(),
              'output_score': null,
              'threshold_used': debug.thresholdUsed,
              'raw_tflite_output': const <double>[],
            },
          );
        }
        final AppResult<FaceLandmarkExtractionResult> landmarks = await landmarkDataSource.extractLandmarks(frame);
        return landmarks.when(
          success: (FaceLandmarkExtractionResult result) async {
            final AppResult<FacialDroopPrediction> prediction = await modelDataSource.predict(
              result.vector,
              debugFrameId: result.debugFrameId,
            );
            return prediction.when(
              success: (FacialDroopPrediction p) {
                return Success<Map<String, dynamic>>(
                  <String, dynamic>{
                    ...debug.toJson(),
                    'output_score': p.droopScore,
                    'threshold_used': p.thresholdUsed,
                    'final_label': p.label.name,
                  },
                );
              },
              failure: (AppError e) {
                return Failure<Map<String, dynamic>>(e);
              },
            );
          },
          failure: (AppError error) async => Failure<Map<String, dynamic>>(error),
        );
      },
      failure: (AppError error) async => Failure<Map<String, dynamic>>(error),
    );
  }

  Future<AppResult<Map<String, dynamic>>> compareAgainstTrainingReference({
    required FaceFrame frame,
    required List<double> trainingRawFirst20,
    required List<double> trainingNormalizedFirst20,
    required double trainingScore,
    required String trainingLabel,
  }) async {
    final AppResult<TrainingCompatiblePipelineDebug> extraction =
        await landmarkDataSource.compareTrainingCompatiblePipeline(frame);

    return extraction.when(
      success: (TrainingCompatiblePipelineDebug debug) async {
        final AppResult<FaceLandmarkExtractionResult> landmarksResult = await landmarkDataSource.extractLandmarks(frame);
        return landmarksResult.when(
          success: (FaceLandmarkExtractionResult landmarks) async {
            final AppResult<FacialDroopPrediction> predictionResult = await modelDataSource.predict(
              landmarks.vector,
              debugFrameId: landmarks.debugFrameId,
            );
            return predictionResult.when(
              success: (FacialDroopPrediction prediction) {
                final List<double> rawFirst20 = debug.first20RawFeatures;
                final List<double> normalizedFirst20 = debug.first20NormalizedFeatures;

                final List<double> rawDiff = _absDiff(rawFirst20, trainingRawFirst20);
                final List<double> normalizedDiff = _absDiff(normalizedFirst20, trainingNormalizedFirst20);

                final bool landmarkMismatch =
                    debug.detectedLandmarkCountSecondPass != config.expectedLandmarkCount;
                final bool featureMismatch = debug.featureLength != config.expectedVectorLength;
                final bool scoreMismatch = (prediction.droopScore - trainingScore).abs() > 1e-3;
                final bool labelMismatch = prediction.label.name != trainingLabel;
                final bool rawVectorMismatch = rawDiff.any((double v) => v > 1e-3);
                final bool normalizedVectorMismatch = normalizedDiff.any((double v) => v > 1e-3);

                return Success<Map<String, dynamic>>(
                  <String, dynamic>{
                    'pipeline_version': 'face_training_compatible_v2',
                    'landmark_count': debug.detectedLandmarkCountSecondPass,
                    'feature_length': debug.featureLength,
                    'raw_features_first_20': rawFirst20,
                    'normalized_features_first_20': normalizedFirst20,
                    'score': prediction.droopScore,
                    'threshold': prediction.thresholdUsed,
                    'label': prediction.label.name,
                    'absolute_diff_first_20_raw': rawDiff,
                    'absolute_diff_first_20_normalized': normalizedDiff,
                    'mismatch_flags': <String, bool>{
                      'landmark_count_mismatch': landmarkMismatch,
                      'feature_length_mismatch': featureMismatch,
                      'raw_first20_mismatch': rawVectorMismatch,
                      'normalized_first20_mismatch': normalizedVectorMismatch,
                      'score_mismatch': scoreMismatch,
                      'label_mismatch': labelMismatch,
                    },
                    'reference': <String, dynamic>{
                      'score': trainingScore,
                      'label': trainingLabel,
                      'raw_features_first_20': trainingRawFirst20,
                      'normalized_features_first_20': trainingNormalizedFirst20,
                    },
                  },
                );
              },
              failure: (AppError error) => Failure<Map<String, dynamic>>(error),
            );
          },
          failure: (AppError error) async => Failure<Map<String, dynamic>>(error),
        );
      },
      failure: (AppError error) async => Failure<Map<String, dynamic>>(error),
    );
  }

  List<double> _absDiff(List<double> a, List<double> b) {
    final int length = a.length < b.length ? a.length : b.length;
    return List<double>.generate(length, (int index) => (a[index] - b[index]).abs(), growable: false);
  }
}
