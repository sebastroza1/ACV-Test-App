import '../../../../core/utils/result.dart';
import '../entities/face_test_result.dart';
import '../repositories/face_repository.dart';

class RunFaceTestUseCase {
  final FaceRepository repository;
  RunFaceTestUseCase(this.repository);

  Future<Result<FaceTestResult>> call() => repository.runTest();
}
