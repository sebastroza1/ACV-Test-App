import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../domain/entities/arm_assessment.dart';
import '../../domain/repositories/arm_test_repository.dart';
import '../datasources/motion_data_sources.dart';
import '../processors/motion_signal_processor.dart';

class ArmTestRepositoryImpl implements ArmTestRepository {
  const ArmTestRepositoryImpl({
    required this.phoneMotionDataSource,
    required this.wearableMotionDataSource,
    required this.processor,
  });

  final PhoneMotionDataSource phoneMotionDataSource;
  final WearableMotionDataSource wearableMotionDataSource;
  final MotionSignalProcessor processor;

  @override
  Future<AppResult<ArmAssessment>> runArmAssessment() async {
    final List<MotionSample> phone = await phoneMotionDataSource.capturePhoneMotion();
    final List<MotionSample> wearable = await wearableMotionDataSource.captureWearableMotion();
    if (phone.isEmpty || wearable.isEmpty) {
      return const Failure<ArmAssessment>(
        AppError(message: 'Motion stream unavailable', code: 'arm_motion_empty'),
      );
    }

    final MotionMetrics metrics = processor.process(phoneSamples: phone, wearableSamples: wearable);
    final double score = ((metrics.symmetry * 60) +
            ((1 - (metrics.startDelayMs / 3000)).clamp(0, 1) * 20) +
            ((1 - (metrics.stability / 4)).clamp(0, 1) * 20))
        .clamp(0, 100)
        .toDouble();

    return Success<ArmAssessment>(
      ArmAssessment(
        symmetry: metrics.symmetry,
        startDelayMs: metrics.startDelayMs,
        stability: metrics.stability,
        score: score,
      ),
    );
  }
}
