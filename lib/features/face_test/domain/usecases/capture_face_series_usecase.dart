import '../../../../core/errors/app_result.dart';
import '../entities/face_test_entities.dart';
import '../repositories/face_test_repository.dart';

class CaptureFaceSeriesUseCase {
  const CaptureFaceSeriesUseCase(this._repository);

  final FaceTestRepository _repository;

  Future<AppResult<FaceSeriesAnalysis>> call(
    FaceCaptureRequest request,
    void Function(int captured, int total) onProgress,
  ) {
    return _repository.captureAndAnalyzeSeries(request, onProgress);
  }
}
