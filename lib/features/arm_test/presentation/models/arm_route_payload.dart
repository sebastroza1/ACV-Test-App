import '../../../../core/utils/fast_visual_preferences.dart';
import '../../../face_test/domain/entities/face_assessment.dart';

class ArmRoutePayload {
  const ArmRoutePayload({
    this.faceAssessment,
    this.mode = FastFlowMode.complete,
    this.faceSkipped = false,
  });

  final FaceAssessment? faceAssessment;
  final FastFlowMode mode;
  final bool faceSkipped;
}
