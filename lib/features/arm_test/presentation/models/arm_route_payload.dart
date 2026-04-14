import '../../../face_test/domain/entities/face_assessment.dart';
import '../../../speech_test/domain/entities/speech_assessment.dart';

class ArmRoutePayload {
  const ArmRoutePayload({
    required this.speechAssessment,
    required this.faceAssessment,
  });

  final SpeechAssessment speechAssessment;
  final FaceAssessment faceAssessment;
}
