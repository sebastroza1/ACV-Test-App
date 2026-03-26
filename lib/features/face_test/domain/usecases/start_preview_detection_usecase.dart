import '../repositories/face_test_repository.dart';

class StartPreviewDetectionUseCase {
  const StartPreviewDetectionUseCase(this._repository);

  final FaceTestRepository _repository;

  Future<void> call() => _repository.startPreviewDetection();
}
