import '../../../../core/errors/app_result.dart';
import '../entities/arm_assessment.dart';

abstract class ArmTestRepository {
  Future<AppResult<ArmAssessment>> runArmAssessment();
}
