import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../../../core/utils/app_config.dart';
import '../models/feature_spec.dart';

class FacialDroopPrediction {
  const FacialDroopPrediction({
    required this.label,
    required this.confidence,
    required this.droopScore,
    required this.thresholdUsed,
  });

  final String label;
  final double confidence;
  final double droopScore;
  final double thresholdUsed;
}

abstract class FacialDroopModelDataSource {
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector);
}

abstract class OnnxInferenceEngine {
  Future<List<double>> run({required String modelAssetPath, required List<double> input});
}

class MockFacialDroopModelDataSource implements FacialDroopModelDataSource {
  @override
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector) async {
    return const Success<FacialDroopPrediction>(
      FacialDroopPrediction(
        label: 'normal',
        confidence: 0.82,
        droopScore: 0.18,
        thresholdUsed: 0.5,
      ),
    );
  }
}

class OnnxFacialDroopModelDataSource implements FacialDroopModelDataSource {
  OnnxFacialDroopModelDataSource(this._engine, this._config);

  final OnnxInferenceEngine _engine;
  final FaceConfig _config;

  FeatureSpec? _cachedSpec;
  List<String>? _cachedLabels;

  @override
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector) async {
    try {
      final FeatureSpec spec = await _loadFeatureSpec();
      final List<String> labels = await _loadLabels(spec);

      if (inputVector.length != spec.inputDim) {
        return const Failure<FacialDroopPrediction>(
          AppError(message: 'invalid_input_dim', code: 'invalid_input_dim'),
        );
      }

      final List<double> normalized = _config.runInBackgroundIsolate
          ? await Isolate.run(() => _normalizeVector(inputVector, spec.mean, spec.std))
          : _normalizeVector(inputVector, spec.mean, spec.std);

      final List<double> output = await _engine.run(
        modelAssetPath: _config.modelAssetPath,
        input: normalized,
      );
      if (output.isEmpty) {
        return const Failure<FacialDroopPrediction>(AppError(message: 'empty_output', code: 'empty_output'));
      }

      final double threshold = spec.classifierThreshold;
      final double droopScore = output.length == 1 ? output.first.toDouble() : output[1].toDouble();
      final double probability = droopScore < 0 || droopScore > 1 ? _sigmoid(droopScore) : droopScore;
      final String predictedLabel = probability >= threshold
          ? (labels.length > 1 ? labels[1] : 'palsy')
          : (labels.isNotEmpty ? labels.first : 'normal');

      return Success<FacialDroopPrediction>(
        FacialDroopPrediction(
          label: predictedLabel,
          confidence: probability.clamp(0, 1).toDouble(),
          droopScore: probability.clamp(0, 1).toDouble(),
          thresholdUsed: threshold,
        ),
      );
    } catch (_) {
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'face_inference_failed', code: 'face_inference_failed'),
      );
    }
  }

  Future<FeatureSpec> _loadFeatureSpec() async {
    if (_cachedSpec != null) {
      return _cachedSpec!;
    }
    final String raw = await rootBundle.loadString(_config.featureSpecAssetPath);
    _cachedSpec = FeatureSpec.fromJson(json.decode(raw) as Map<String, dynamic>);
    return _cachedSpec!;
  }

  Future<List<String>> _loadLabels(FeatureSpec spec) async {
    if (_cachedLabels != null) {
      return _cachedLabels!;
    }
    if (spec.labels.isNotEmpty) {
      _cachedLabels = spec.labels;
      return _cachedLabels!;
    }
    final String raw = await rootBundle.loadString(_config.labelsAssetPath);
    _cachedLabels = raw.split('\n').map((String e) => e.trim()).where((String e) => e.isNotEmpty).toList();
    return _cachedLabels!;
  }
}

List<double> _normalizeVector(List<double> inputVector, List<double> mean, List<double> std) {
  return List<double>.generate(inputVector.length, (int index) {
    final double divisor = std[index] == 0 ? 1 : std[index];
    return (inputVector[index] - mean[index]) / divisor;
  }, growable: false);
}

double _sigmoid(double value) => 1 / (1 + math.exp(-value));
