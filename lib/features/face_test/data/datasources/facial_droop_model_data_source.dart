import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../../../core/utils/app_config.dart';
import '../models/feature_spec.dart';

class FacialDroopPrediction {
  const FacialDroopPrediction({required this.label, required this.confidence});

  final String label;
  final double confidence;
}

abstract class FacialDroopModelDataSource {
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector);
}

abstract class OnnxInferenceEngine {
  Future<List<double>> run({
    required String modelAssetPath,
    required List<double> input,
  });
}

class MockFacialDroopModelDataSource implements FacialDroopModelDataSource {
  @override
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector) async {
    return const Success<FacialDroopPrediction>(
      FacialDroopPrediction(label: 'normal', confidence: 0.86),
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
    final FeatureSpec spec = await _loadFeatureSpec();
    final List<String> labels = await _loadLabels();

    if (!spec.isConsistent) {
      return const Failure<FacialDroopPrediction>(
        AppError(
          message: 'Feature specification is inconsistent',
          code: 'face_feature_spec_invalid',
        ),
      );
    }

    if (inputVector.length != spec.vectorLength) {
      return const Failure<FacialDroopPrediction>(
        AppError(
          message: 'Invalid landmark vector length',
          code: 'face_invalid_vector',
        ),
      );
    }

    try {
      final List<double> normalized = _config.runInBackgroundIsolate
          ? await Isolate.run<List<double>>(
              () => _normalizeVector(inputVector, spec.mean, spec.std),
            )
          : _normalizeVector(inputVector, spec.mean, spec.std);

      final List<double> output = await _engine.run(
        modelAssetPath: _config.modelAssetPath,
        input: normalized,
      );
      if (output.isEmpty) {
        return const Failure<FacialDroopPrediction>(
          AppError(message: 'Empty model output', code: 'face_empty_output'),
        );
      }

      final _ParsedPrediction parsed = _parsePrediction(
        output,
        labels,
        _config.classifierThreshold > 0
            ? _config.classifierThreshold
            : spec.classifierThreshold,
      );

      return Success<FacialDroopPrediction>(
        FacialDroopPrediction(
          label: parsed.label,
          confidence: parsed.confidence,
        ),
      );
    } on FlutterError catch (_) {
      return const Failure<FacialDroopPrediction>(
        AppError(
          message: 'ONNX asset is missing from the application bundle',
          code: 'face_model_asset_missing',
        ),
      );
    } catch (_) {
      return const Failure<FacialDroopPrediction>(
        AppError(
          message: 'Facial droop inference failed',
          code: 'face_inference_failed',
        ),
      );
    }
  }

  Future<FeatureSpec> _loadFeatureSpec() async {
    if (_cachedSpec != null) {
      return _cachedSpec!;
    }
    final String rawSpec = await rootBundle.loadString(_config.featureSpecAssetPath);
    _cachedSpec = FeatureSpec.fromJson(json.decode(rawSpec) as Map<String, dynamic>);
    return _cachedSpec!;
  }

  Future<List<String>> _loadLabels() async {
    if (_cachedLabels != null) {
      return _cachedLabels!;
    }
    final String rawLabels = await rootBundle.loadString(_config.labelsAssetPath);
    _cachedLabels = rawLabels
        .split('\n')
        .map((String line) => line.trim())
        .where((String line) => line.isNotEmpty)
        .toList(growable: false);
    if (_cachedLabels!.isEmpty) {
      _cachedLabels = const <String>['normal', 'palsy'];
    }
    return _cachedLabels!;
  }
}

List<double> _normalizeVector(
  List<double> inputVector,
  List<double> mean,
  List<double> std,
) {
  return List<double>.generate(
    inputVector.length,
    (int index) {
      final double divisor = std[index] == 0 ? 1 : std[index];
      return (inputVector[index] - mean[index]) / divisor;
    },
    growable: false,
  );
}

_ParsedPrediction _parsePrediction(
  List<double> output,
  List<String> labels,
  double classifierThreshold,
) {
  final double palsyScore;
  if (output.length == 1) {
    palsyScore = output.first.clamp(0, 1).toDouble();
  } else {
    final double candidate = output[1];
    palsyScore = candidate > 1 || candidate < 0 ? _sigmoid(candidate) : candidate;
  }

  final String normalLabel = labels.isNotEmpty ? labels.first : 'normal';
  final String palsyLabel = labels.length > 1 ? labels[1] : 'palsy';

  return _ParsedPrediction(
    label: palsyScore >= classifierThreshold ? palsyLabel : normalLabel,
    confidence: palsyScore.clamp(0, 1).toDouble(),
  );
}

double _sigmoid(double value) => 1 / (1 + math.exp(-value));

class _ParsedPrediction {
  const _ParsedPrediction({required this.label, required this.confidence});

  final String label;
  final double confidence;
}
