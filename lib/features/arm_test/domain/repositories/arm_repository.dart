import '../../../../core/utils/result.dart';
import '../entities/arm_test_result.dart';

abstract class ArmRepository {
  Future<Result<ArmTestResult>> runTest();
}
