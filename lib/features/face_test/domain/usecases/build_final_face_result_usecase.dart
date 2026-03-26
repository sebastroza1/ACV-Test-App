import '../../../../core/errors/app_result.dart';
import '../entities/face_test_entities.dart';
import '../repositories/face_test_repository.dart';

class BuildFinalFaceResultUseCase {
  const BuildFinalFaceResultUseCase(this._repository);

  final FaceTestRepository _repository;

  Future<AppResult<FaceTestResult>> call(Map<FaceGestureType, FaceSeriesAnalysis> allSeries) {
    return _repository.buildFinalResult(allSeries);
  }
}
