import '../../../../core/utils/result.dart';
import '../entities/arm_test_result.dart';
import '../repositories/arm_repository.dart';

class RunArmTestUseCase {
  final ArmRepository repository;
  RunArmTestUseCase(this.repository);

  Future<Result<ArmTestResult>> call() => repository.runTest();
}
