import 'package:flutter_test/flutter_test.dart';
import 'package:acv_test_app/features/arm_test/domain/services/arm_score_calculator.dart';

void main() {
  const ArmScoreCalculator calculator = ArmScoreCalculator();

  test('Caso A: ambos brazos normales -> sospecha baja', () {
    final ArmScoreDebug r = calculator.compute(
      leftDriftMax: 0.5,
      rightDriftMax: 0.6,
      leftPronationMax: 0.5,
      rightPronationMax: 0.4,
      leftStdDev: 0.3,
      rightStdDev: 0.2,
    );
    expect(r.finalSuspicionRatio * 100, lessThan(20));
  });

  test('Caso B: asimetría marcada -> sospecha alta/moderada alta', () {
    final ArmScoreDebug r = calculator.compute(
      leftDriftMax: 8,
      rightDriftMax: 1,
      leftPronationMax: 4,
      rightPronationMax: 1,
      leftStdDev: 2,
      rightStdDev: 0.2,
    );
    expect(r.finalSuspicionRatio * 100, greaterThan(50));
  });

  test('Caso C: ambos idénticos y bajos -> sospecha baja', () {
    final ArmScoreDebug r = calculator.compute(
      leftDriftMax: 1,
      rightDriftMax: 1,
      leftPronationMax: 1,
      rightPronationMax: 1,
      leftStdDev: 0.2,
      rightStdDev: 0.2,
    );
    expect(r.finalSuspicionRatio * 100, lessThan(20));
  });
}
