import 'dart:async';

import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../../../core/utils/app_config.dart';
import '../../domain/entities/face_test_entities.dart';
import '../../domain/repositories/face_test_repository.dart';
import '../datasources/face_camera_data_source.dart';
import '../datasources/face_capture_data_source.dart';
import '../datasources/face_mesh_extractor_data_source.dart';
import '../datasources/face_preview_face_detector_data_source.dart';
import '../datasources/facial_droop_model_data_source.dart';
import '../processors/face_preprocessor.dart';

class FaceTestRepositoryImpl implements FaceTestRepository {
  FaceTestRepositoryImpl({
    required this.cameraDataSource,
    required this.previewDetector,
    required this.meshExtractor,
    required this.modelDataSource,
    required this.preprocessing,
    required this.config,
  });

  final FaceCameraDataSource cameraDataSource;
  final FacePreviewFaceDetectorDataSource previewDetector;
  final FaceMeshExtractorDataSource meshExtractor;
  final FacialDroopModelDataSource modelDataSource;
  final FacePreprocessingService preprocessing;
  final FaceConfig config;

  StreamSubscription<FaceDetectionStatus>? _previewSubscription;
  final StreamController<FaceDetectionStatus> _previewStatusController =
      StreamController<FaceDetectionStatus>.broadcast();

  @override
  Future<AppResult<Object>> initializeCamera() async {
    try {
      final Object controller = await cameraDataSource.initializeFrontCamera();
      return Success<Object>(controller);
    } catch (e) {
      return Failure<Object>(
        AppError(message: 'camera_init_failed', code: 'camera_init_failed', exception: e),
      );
    }
  }

  @override
  Future<void> startPreviewDetection() async {
    await _previewSubscription?.cancel();
    _previewSubscription = previewDetector.bindPreviewStream(cameraDataSource.cameraImageStream()).listen(
      (FaceDetectionStatus status) {
        if (!_previewStatusController.isClosed) {
          _previewStatusController.add(status);
        }
      },
    );
  }

  @override
  Stream<FaceDetectionStatus> watchPreviewDetection() => _previewStatusController.stream;

  @override
  Future<AppResult<FaceSeriesAnalysis>> captureAndAnalyzeSeries(
    FaceCaptureRequest request,
    void Function(int captured, int total) onProgress,
  ) async {
    final List<FaceImageAnalysis> results = <FaceImageAnalysis>[];
    for (int i = 0; i < request.imagesToCapture; i++) {
      onProgress(i + 1, request.imagesToCapture);
      final FaceFrame frame = await cameraDataSource.captureFrame();
      final FaceImageAnalysis analysis = await _analyzeSingleImage(request.gestureType, i, frame);
      results.add(analysis);
      await Future<void>.delayed(Duration(milliseconds: request.captureDelayMs));
    }

    final List<FaceImageAnalysis> valid = results.where((FaceImageAnalysis e) => !e.isInconclusive).toList();
    final double avgConfidence = valid.isEmpty
        ? 0
        : valid.map((FaceImageAnalysis e) => e.confidence).reduce((a, b) => a + b) / valid.length;
    final double avgDroop = valid.isEmpty
        ? 0
        : valid.map((FaceImageAnalysis e) => e.droopScore).reduce((a, b) => a + b) / valid.length;

    final String finalLabel = valid.isEmpty
        ? 'inconclusive'
        : (avgDroop >= config.classifierThreshold ? 'palsy' : 'normal');

    return Success<FaceSeriesAnalysis>(
      FaceSeriesAnalysis(
        gestureType: request.gestureType,
        totalImages: request.imagesToCapture,
        validAnalyses: valid.length,
        inconclusiveCount: results.length - valid.length,
        individualResults: results,
        averageConfidence: avgConfidence,
        averageDroopScore: avgDroop,
        finalSeriesLabel: finalLabel,
        facialDroopDetected: finalLabel == 'palsy',
        thresholdUsed: config.classifierThreshold,
      ),
    );
  }

  Future<FaceImageAnalysis> _analyzeSingleImage(
    FaceGestureType gestureType,
    int index,
    FaceFrame frame,
  ) async {
    try {
      final FaceFrame preprocessed = await preprocessing.preprocess(frame);
      final AppResult<List<double>> landmarksResult = await meshExtractor.extract468Landmarks(preprocessed);
      if (landmarksResult is Failure<List<double>>) {
        return FaceImageAnalysis(
          imageIndex: index,
          gestureType: gestureType,
          faceDetected: false,
          landmarksAvailable: false,
          predictedLabel: 'inconclusive',
          confidence: 0,
          droopScore: 0,
          thresholdUsed: config.classifierThreshold,
        );
      }

      final List<double> vector = (landmarksResult as Success<List<double>>).data;
      final AppResult<FacialDroopPrediction> predictionResult = await modelDataSource.predict(vector);
      if (predictionResult is Failure<FacialDroopPrediction>) {
        return FaceImageAnalysis(
          imageIndex: index,
          gestureType: gestureType,
          faceDetected: true,
          landmarksAvailable: true,
          predictedLabel: 'inconclusive',
          confidence: 0,
          droopScore: 0,
          thresholdUsed: config.classifierThreshold,
        );
      }
      final FacialDroopPrediction prediction = (predictionResult as Success<FacialDroopPrediction>).data;
      return FaceImageAnalysis(
        imageIndex: index,
        gestureType: gestureType,
        faceDetected: true,
        landmarksAvailable: true,
        predictedLabel: prediction.label,
        confidence: prediction.confidence,
        droopScore: prediction.droopScore,
        thresholdUsed: prediction.thresholdUsed,
      );
    } catch (_) {
      return FaceImageAnalysis(
        imageIndex: index,
        gestureType: gestureType,
        faceDetected: false,
        landmarksAvailable: false,
        predictedLabel: 'inconclusive',
        confidence: 0,
        droopScore: 0,
        thresholdUsed: config.classifierThreshold,
      );
    }
  }

  @override
  Future<AppResult<FaceTestResult>> buildFinalResult(
    Map<FaceGestureType, FaceSeriesAnalysis> allSeries,
  ) async {
    final FaceSeriesAnalysis? neutral = allSeries[FaceGestureType.neutral];
    final FaceSeriesAnalysis? smile = allSeries[FaceGestureType.smile];
    final FaceSeriesAnalysis? angry = allSeries[FaceGestureType.angry];
    final List<FaceSeriesAnalysis> validSeries = <FaceSeriesAnalysis>[if (neutral != null) neutral, if (smile != null) smile, if (angry != null) angry];
    final double avgScore = validSeries.isEmpty
        ? 0
        : validSeries.map((FaceSeriesAnalysis e) => e.averageDroopScore).reduce((a, b) => a + b) / validSeries.length;
    final double avgConfidence = validSeries.isEmpty
        ? 0
        : validSeries.map((FaceSeriesAnalysis e) => e.averageConfidence).reduce((a, b) => a + b) / validSeries.length;
    final bool droop = avgScore >= config.classifierThreshold;

    return Success<FaceTestResult>(
      FaceTestResult(
        neutralSeriesResult: neutral,
        smileSeriesResult: smile,
        angrySeriesResult: angry,
        globalAverageScore: avgScore,
        globalAverageConfidence: avgConfidence,
        finalFaceLabel: validSeries.length < 3 ? 'inconclusive' : (droop ? 'palsy' : 'normal'),
        facialDroopDetected: droop,
        summaryMessage: droop ? 'face_final_droop_detected' : 'face_final_no_droop',
      ),
    );
  }

  @override
  Future<void> stopPreviewDetection() async {
    await _previewSubscription?.cancel();
    _previewSubscription = null;
  }

  @override
  Future<void> disposeCamera() async {
    await stopPreviewDetection();
    await previewDetector.dispose();
    await meshExtractor.dispose();
    await cameraDataSource.dispose();
    await _previewStatusController.close();
  }
}
