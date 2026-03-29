import '../../../../core/errors/app_result.dart';
import '../entities/face_assessment.dart';

abstract class FaceTestRepository {
  Future<AppResult<void>> initializeCamera();

  Stream<FaceDetectionStatus> watchPreviewDetection();
  Stream<FaceCaptureProgress> watchCaptureProgress();

  Future<AppResult<FaceSeriesAnalysis>> captureAndAnalyzeSeries(FaceCaptureRequest request);

  Future<AppResult<FaceTestResult>> buildFinalResult({
    required FaceSeriesAnalysis neutralSeries,
    required FaceSeriesAnalysis smileSeries,
    required FaceSeriesAnalysis angrySeries,
  });

  Future<void> disposeCamera();

  Future<AppResult<FaceAssessment>> runFaceAssessment();
}
