import '../repositories/face_test_repository.dart';

class StopPreviewDetectionUseCase {
  const StopPreviewDetectionUseCase(this._repository);

  final FaceTestRepository _repository;

  Future<void> call() => _repository.stopPreviewDetection();
}
