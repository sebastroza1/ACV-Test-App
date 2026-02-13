import '../../../../core/utils/result.dart';
import '../entities/face_test_result.dart';

abstract class FaceRepository {
  Future<Result<FaceTestResult>> runTest();
}
