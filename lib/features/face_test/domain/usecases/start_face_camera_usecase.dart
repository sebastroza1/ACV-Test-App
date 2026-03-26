import '../../../../core/errors/app_result.dart';
import '../repositories/face_test_repository.dart';

class StartFaceCameraUseCase {
  const StartFaceCameraUseCase(this._repository);

  final FaceTestRepository _repository;

  Future<AppResult<Object>> call() => _repository.initializeCamera();
}
