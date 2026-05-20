class ArmScoreDebug {
  const ArmScoreDebug({
    required this.driftAsymmetry,
    required this.pronationAsymmetry,
    required this.stabilityAsymmetry,
    required this.absoluteRisk,
    required this.finalSuspicionRatio,
  });

  final double driftAsymmetry;
  final double pronationAsymmetry;
  final double stabilityAsymmetry;
  final double absoluteRisk;
  final double finalSuspicionRatio;
}

class ArmScoreCalculator {
  const ArmScoreCalculator();

  double safeRatio(double a, double b) {
    final double denominator = a.abs() + b.abs() + 0.001;
    return ((a - b).abs() / denominator).clamp(0, 1);
  }

  double bandRisk(double maxAbsAngle) {
    if (maxAbsAngle <= 1) return 0.0;
    if (maxAbsAngle <= 3) return 0.25;
    if (maxAbsAngle <= 5) return 0.55;
    return 0.85;
  }

  ArmScoreDebug compute({
    required double leftDriftMax,
    required double rightDriftMax,
    required double leftPronationMax,
    required double rightPronationMax,
    required double leftStdDev,
    required double rightStdDev,
  }) {
    final double driftAsymmetry = safeRatio(leftDriftMax, rightDriftMax);
    final double pronationAsymmetry = safeRatio(leftPronationMax, rightPronationMax);
    final double stabilityAsymmetry = safeRatio(leftStdDev, rightStdDev);

    final double suspicionRatio =
        (0.45 * driftAsymmetry) + (0.35 * pronationAsymmetry) + (0.20 * stabilityAsymmetry);

    final double absoluteRisk = <double>[
      bandRisk(leftDriftMax),
      bandRisk(rightDriftMax),
      bandRisk(leftPronationMax),
      bandRisk(rightPronationMax),
    ].reduce((double a, double b) => a > b ? a : b);

    final double finalRisk =
        (suspicionRatio > absoluteRisk * 0.7 ? suspicionRatio : absoluteRisk * 0.7).clamp(0, 1);

    return ArmScoreDebug(
      driftAsymmetry: driftAsymmetry,
      pronationAsymmetry: pronationAsymmetry,
      stabilityAsymmetry: stabilityAsymmetry,
      absoluteRisk: absoluteRisk,
      finalSuspicionRatio: finalRisk,
    );
  }
}
