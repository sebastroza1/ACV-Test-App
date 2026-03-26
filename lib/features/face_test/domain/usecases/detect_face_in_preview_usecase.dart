import '../entities/face_test_entities.dart';
import '../repositories/face_test_repository.dart';

class DetectFaceInPreviewUseCase {
  const DetectFaceInPreviewUseCase(this._repository);

  final FaceTestRepository _repository;

  Stream<FaceDetectionStatus> call() => _repository.watchPreviewDetection();
}
