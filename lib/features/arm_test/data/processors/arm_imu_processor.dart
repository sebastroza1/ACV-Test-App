import 'dart:math' as math;

import '../models/arm_imu_sample.dart';

class ArmCalibration {
  const ArmCalibration({required this.baselineRoll, required this.baselinePitch, required this.gyroBiasX, required this.gyroBiasY});
  final double baselineRoll;
  final double baselinePitch;
  final double gyroBiasX;
  final double gyroBiasY;
}

class ArmImuMetrics {
  const ArmImuMetrics({required this.mean, required this.maxAbs, required this.stdDev, required this.percentAbove3, required this.percentAbove5, required this.sampleCount, required this.samplingRate});
  final double mean;
  final double maxAbs;
  final double stdDev;
  final double percentAbove3;
  final double percentAbove5;
  final int sampleCount;
  final double samplingRate;
}

class ArmImuProcessor {
  static const double alpha = 0.98;

  ArmCalibration calibrate(List<ArmImuSample> samples) {
    final List<double> rolls = <double>[];
    final List<double> pitches = <double>[];
    for (final ArmImuSample s in samples) {
      rolls.add(_rollAcc(s));
      pitches.add(_pitchAcc(s));
    }
    return ArmCalibration(
      baselineRoll: _avg(rolls),
      baselinePitch: _avg(pitches),
      gyroBiasX: _avg(samples.map((e) => e.gyroX).toList()),
      gyroBiasY: _avg(samples.map((e) => e.gyroY).toList()),
    );
  }

  ArmImuMetrics compute(List<ArmImuSample> samples, ArmCalibration calibration, {required bool useRollPrimary}) {
    if (samples.length < 10) return const ArmImuMetrics(mean: 0, maxAbs: 0, stdDev: 0, percentAbove3: 0, percentAbove5: 0, sampleCount: 0, samplingRate: 0);
    double roll = calibration.baselineRoll;
    double pitch = calibration.baselinePitch;
    int above3 = 0;
    int above5 = 0;
    final List<double> values = <double>[];
    int prevTs = samples.first.timestampUs;
    for (final ArmImuSample s in samples.skip(1)) {
      final double dt = (s.timestampUs - prevTs) / 1e6;
      prevTs = s.timestampUs;
      if (dt <= 0 || dt > 0.2) continue;
      final double rollAcc = _rollAcc(s);
      final double pitchAcc = _pitchAcc(s);
      roll = alpha * (roll + ((s.gyroX - calibration.gyroBiasX) * dt * 180 / math.pi)) + (1 - alpha) * rollAcc;
      pitch = alpha * (pitch + ((s.gyroY - calibration.gyroBiasY) * dt * 180 / math.pi)) + (1 - alpha) * pitchAcc;
      final double relative = useRollPrimary ? (roll - calibration.baselineRoll) : (pitch - calibration.baselinePitch);
      if (!relative.isFinite) continue;
      values.add(relative);
      if (relative.abs() > 3) above3++;
      if (relative.abs() > 5) above5++;
    }
    final double durationSec = (samples.last.timestampUs - samples.first.timestampUs) / 1e6;
    final double mean = _avg(values);
    final double variance = values.isEmpty ? 0 : values.map((v) => math.pow(v - mean, 2) as double).reduce((a, b) => a + b) / values.length;
    return ArmImuMetrics(
      mean: mean,
      maxAbs: values.isEmpty ? 0 : values.map((e) => e.abs()).reduce(math.max),
      stdDev: math.sqrt(variance),
      percentAbove3: values.isEmpty ? 0 : (above3 / values.length) * 100,
      percentAbove5: values.isEmpty ? 0 : (above5 / values.length) * 100,
      sampleCount: values.length,
      samplingRate: durationSec > 0 ? values.length / durationSec : 0,
    );
  }

  double _avg(List<double> xs) => xs.isEmpty ? 0 : xs.reduce((a, b) => a + b) / xs.length;
  double _rollAcc(ArmImuSample s) => math.atan2(s.accY, s.accZ) * 180 / math.pi;
  double _pitchAcc(ArmImuSample s) => math.atan2(-s.accX, math.sqrt((s.accY * s.accY) + (s.accZ * s.accZ))) * 180 / math.pi;
}
