import '../../../arm_test/domain/entities/arm_assessment.dart';
import '../../../face_test/domain/entities/face_assessment.dart';
import '../../../speech_test/domain/entities/speech_assessment.dart';

class FastTestInput {
  const FastTestInput({
    required this.speech,
    required this.face,
    required this.arm,
  });

  final SpeechAssessment speech;
  final FaceAssessment face;
  final ArmAssessment arm;
}
