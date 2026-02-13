import '../../../../core/config/app_config.dart';
import '../../../arm_test/domain/entities/arm_test_result.dart';
import '../../../face_test/domain/entities/face_test_result.dart';
import '../../../profile_clinical/domain/entities/profile_clinical.dart';
import '../../../speech_test/domain/entities/speech_test_result.dart';
import '../entities/fast_result.dart';

/// Motor de puntuación FAST configurable por pesos desde JSON.
class ScoreEngine {
  final AppConfig config;
  const ScoreEngine(this.config);

  FastResult compute({
    required SpeechTestResult speech,
    required FaceTestResult face,
    required ArmTestResult arm,
    ProfileClinical? profile,
    required bool isLastBloodPressureHigh,
  }) {
    final weighted = (speech.score * config.speechWeight) +
        (face.score * config.faceWeight) +
        (arm.score * config.armWeight);

    final normalized = weighted.clamp(0, 100).toDouble();
    final category = normalized >= 70
        ? 'High suspicion'
        : normalized >= 40
            ? 'Medium suspicion'
            : 'Low suspicion';

    final warnings = <String>[];
    if (profile != null &&
        (profile.faceConfounders.isNotEmpty || profile.armConfounders.isNotEmpty || profile.speechConfounders.isNotEmpty)) {
      warnings.add('Existen confusores clínicos declarados por el usuario.');
    }
    if (isLastBloodPressureHigh) {
      warnings.add('Última presión arterial en rango elevado (>=140/90).');
    }

    return FastResult(totalScore: normalized, category: category, warnings: warnings);
  }
}
