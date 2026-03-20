import '../../../../core/errors/app_result.dart';
import '../entities/face_assessment.dart';
import '../repositories/face_test_repository.dart';

class RunFaceTestUseCase {
  const RunFaceTestUseCase(this.repository);

  final FaceTestRepository repository;

  Future<AppResult<FaceAssessment>> call() => repository.runFaceAssessment();
}
