import '../../../../core/errors/app_result.dart';
import '../entities/arm_assessment.dart';
import '../repositories/arm_test_repository.dart';

class RunArmTestUseCase {
  const RunArmTestUseCase(this.repository);

  final ArmTestRepository repository;

  Future<AppResult<ArmAssessment>> call() => repository.runArmAssessment();
}
