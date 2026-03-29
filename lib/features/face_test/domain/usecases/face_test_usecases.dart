import '../../../../core/errors/app_result.dart';
import '../entities/face_assessment.dart';
import '../repositories/face_test_repository.dart';

class StartFaceCameraUseCase {
  const StartFaceCameraUseCase(this._repository);

  final FaceTestRepository _repository;

  Future<AppResult<void>> call() => _repository.initializeCamera();
}

class DetectFaceInPreviewUseCase {
  const DetectFaceInPreviewUseCase(this._repository);

  final FaceTestRepository _repository;

  Stream<FaceDetectionStatus> call() => _repository.watchPreviewDetection();
}

class WatchFaceCaptureProgressUseCase {
  const WatchFaceCaptureProgressUseCase(this._repository);

  final FaceTestRepository _repository;

  Stream<FaceCaptureProgress> call() => _repository.watchCaptureProgress();
}

class CaptureFaceSeriesUseCase {
  const CaptureFaceSeriesUseCase(this._repository);

  final FaceTestRepository _repository;

  Future<AppResult<FaceSeriesAnalysis>> call(FaceCaptureRequest request) {
    return _repository.captureAndAnalyzeSeries(request);
  }
}

class BuildFinalFaceResultUseCase {
  const BuildFinalFaceResultUseCase(this._repository);

  final FaceTestRepository _repository;

  Future<AppResult<FaceTestResult>> call({
    required FaceSeriesAnalysis neutralSeries,
    required FaceSeriesAnalysis smileSeries,
    required FaceSeriesAnalysis angrySeries,
  }) {
    return _repository.buildFinalResult(
      neutralSeries: neutralSeries,
      smileSeries: smileSeries,
      angrySeries: angrySeries,
    );
  }
}

class DisposeFaceCameraUseCase {
  const DisposeFaceCameraUseCase(this._repository);

  final FaceTestRepository _repository;

  Future<void> call() => _repository.disposeCamera();
}
