import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../../../core/utils/app_config.dart';
import '../../domain/entities/face_assessment.dart';
import '../models/feature_spec.dart';

class FacialDroopPrediction {
  const FacialDroopPrediction({
    required this.label,
    required this.confidence,
    required this.droopScore,
    required this.thresholdUsed,
  });

  final FacePredictionLabel label;
  final double confidence;
  final double droopScore;
  final double thresholdUsed;
}

abstract class FacialDroopModelDataSource {
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector);
}

class MockFacialDroopModelDataSource implements FacialDroopModelDataSource {
  @override
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector) async {
    return const Success<FacialDroopPrediction>(
      FacialDroopPrediction(
        label: FacePredictionLabel.normal,
        confidence: 0.86,
        droopScore: 0.22,
        thresholdUsed: 0.37,
      ),
    );
  }
}

class TfliteFacialDroopModelDataSource implements FacialDroopModelDataSource {
  TfliteFacialDroopModelDataSource(this._config);

  final FaceConfig _config;

  FeatureSpec? _cachedSpec;
  Interpreter? _interpreter;

  @override
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector) async {
    final FeatureSpec spec;
    try {
      spec = await _loadFeatureSpec();
    } on FlutterError {
      debugPrint('[FACE_ERROR][FACE_MODEL] feature_spec_not_found path=${_config.featureSpecAssetPath}');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error cargando feature_spec.json', code: 'face_spec_missing'),
      );
    } catch (error) {
      debugPrint('[FACE_ERROR][FACE_MODEL] invalid_feature_spec error=$error');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error leyendo configuración del modelo facial', code: 'face_feature_spec_invalid'),
      );
    }

    if (!spec.isConsistent) {
      debugPrint('[FACE_ERROR][FACE_MODEL] inconsistent_feature_spec vector=${spec.vectorLength} mean=${spec.mean.length} std=${spec.std.length}');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'feature_spec.json inconsistente', code: 'face_feature_spec_invalid'),
      );
    }

    if (inputVector.length != spec.vectorLength) {
      debugPrint('[FACE_ERROR][FACE_MODEL] invalid_feature_vector got=${inputVector.length} expected=${spec.vectorLength}');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error construyendo features faciales', code: 'face_invalid_vector'),
      );
    }

    try {
      final List<double> normalized = _config.runInBackgroundIsolate
          ? await compute(_normalizePayload, _NormalizePayload(inputVector: inputVector, mean: spec.mean, std: spec.std))
          : _normalizeVector(inputVector, spec.mean, spec.std);

      final Interpreter interpreter = await _loadInterpreter();
      final List<List<double>> output = List<List<double>>.generate(1, (_) => <double>[0], growable: false);
      interpreter.run(<List<double>>[normalized], output);

      final _ParsedPrediction parsed = _parsePrediction(output.first, spec.classifierThreshold);
      debugPrint(
        '[FACE_ANALYSIS][FACE_MODEL] image_score=${parsed.droopScore.toStringAsFixed(4)} threshold=${parsed.thresholdUsed.toStringAsFixed(4)} label=${parsed.label.name}',
      );
      return Success<FacialDroopPrediction>(
        FacialDroopPrediction(
          label: parsed.label,
          confidence: parsed.confidence,
          droopScore: parsed.droopScore,
          thresholdUsed: parsed.thresholdUsed,
        ),
      );
    } on FlutterError {
      debugPrint('[FACE_ERROR][FACE_MODEL] tflite_not_loaded path=${_config.modelAssetPath}');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error cargando modelo facial', code: 'face_tflite_not_loaded'),
      );
    } on ArgumentError catch (error) {
      debugPrint('[FACE_ERROR][FACE_MODEL] tflite_input_error error=$error');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error normalizando o dimensionando features', code: 'face_invalid_input_dim'),
      );
    } catch (error) {
      debugPrint('[FACE_ERROR][FACE_MODEL] inference_failed error=$error');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error ejecutando inferencia del modelo facial', code: 'face_inference_failed'),
      );
    }
  }

  Future<Interpreter> _loadInterpreter() async {
    if (_interpreter != null) {
      return _interpreter!;
    }

    debugPrint('[FACE_MODEL] loading_tflite path=${_config.modelAssetPath}');
    try {
      _interpreter = await Interpreter.fromAsset(_config.modelAssetPath);
      debugPrint('[FACE_MODEL] model_loaded_successfully');
      return _interpreter!;
    } on ArgumentError {
      throw FlutterError('TFLite model not found');
    }
  }

  Future<FeatureSpec> _loadFeatureSpec() async {
    if (_cachedSpec != null) {
      return _cachedSpec!;
    }
    debugPrint('[FACE_MODEL] loading_feature_spec path=${_config.featureSpecAssetPath}');
    final String rawSpec = await rootBundle.loadString(_config.featureSpecAssetPath);
    _cachedSpec = FeatureSpec.fromJson(json.decode(rawSpec) as Map<String, dynamic>);
    debugPrint(
      '[FACE_MODEL] feature_spec_loaded vector=${_cachedSpec!.vectorLength} threshold=${_cachedSpec!.classifierThreshold.toStringAsFixed(3)}',
    );
    return _cachedSpec!;
  }
}

List<double> _normalizePayload(_NormalizePayload payload) {
  return _normalizeVector(payload.inputVector, payload.mean, payload.std);
}

List<double> _normalizeVector(List<double> inputVector, List<double> mean, List<double> std) {
  return List<double>.generate(
    inputVector.length,
    (int index) {
      final double divisor = std[index] == 0 ? 1 : std[index];
      return (inputVector[index] - mean[index]) / divisor;
    },
    growable: false,
  );
}

_ParsedPrediction _parsePrediction(List<double> output, double classifierThreshold) {
  final double raw = output.isEmpty ? 0 : output.first;
  final double droopScore = raw > 1 || raw < 0 ? _sigmoid(raw) : raw;

  final bool isPalsy = droopScore >= classifierThreshold;

  return _ParsedPrediction(
    label: isPalsy ? FacePredictionLabel.palsy : FacePredictionLabel.normal,
    confidence: droopScore.clamp(0, 1).toDouble(),
    droopScore: droopScore.clamp(0, 1).toDouble(),
    thresholdUsed: classifierThreshold,
  );
}

double _sigmoid(double value) => 1 / (1 + math.exp(-value));

class _ParsedPrediction {
  const _ParsedPrediction({
    required this.label,
    required this.confidence,
    required this.droopScore,
    required this.thresholdUsed,
  });

  final FacePredictionLabel label;
  final double confidence;
  final double droopScore;
  final double thresholdUsed;
}

class _NormalizePayload {
  const _NormalizePayload({
    required this.inputVector,
    required this.mean,
    required this.std,
  });

  final List<double> inputVector;
  final List<double> mean;
  final List<double> std;
}
