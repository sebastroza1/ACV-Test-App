import '../../../../core/errors/app_result.dart';
import '../entities/face_assessment.dart';

abstract class FaceTestRepository {
  Future<AppResult<FaceAssessment>> runFaceAssessment();
}
