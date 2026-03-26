import '../../../../core/errors/app_result.dart';
import '../entities/face_test_entities.dart';

abstract class FaceTestRepository {
  Future<AppResult<Object>> initializeCamera();
  Stream<FaceDetectionStatus> watchPreviewDetection();
  Future<void> startPreviewDetection();
  Future<void> stopPreviewDetection();
  Future<void> disposeCamera();

  Future<AppResult<FaceSeriesAnalysis>> captureAndAnalyzeSeries(
    FaceCaptureRequest request,
    void Function(int captured, int total) onProgress,
  );

  Future<AppResult<FaceTestResult>> buildFinalResult(
    Map<FaceGestureType, FaceSeriesAnalysis> allSeries,
  );
}
