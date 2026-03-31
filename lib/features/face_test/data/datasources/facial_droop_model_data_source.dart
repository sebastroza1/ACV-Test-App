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
        thresholdUsed: 0.5,
      ),
    );
  }
}

class TfliteFacialDroopModelDataSource implements FacialDroopModelDataSource {
  TfliteFacialDroopModelDataSource(this._config);

  final FaceConfig _config;

  FeatureSpec? _cachedSpec;
  List<String>? _cachedLabels;
  Interpreter? _interpreter;
  static const List<String> _fallbackModelAssetPaths = <String>[
    'assets/models/palsy_facemesh_mlp_float32.tflite',
    'assets/models/modelo_mobila_face/palsy_facemesh_mlp_float32.tflite',
  ];

  @override
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector) async {
    final FeatureSpec spec;
    final List<String> labels;
    try {
      spec = await _loadFeatureSpec();
      labels = await _loadLabels();
    } on FlutterError {
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Spec o labels no encontrados en assets', code: 'face_spec_or_labels_missing'),
      );
    } catch (_) {
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Spec inválido', code: 'face_feature_spec_invalid'),
      );
    }

    if (!spec.isConsistent) {
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Feature specification is inconsistent', code: 'face_feature_spec_invalid'),
      );
    }

    if (inputVector.length != spec.vectorLength) {
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Invalid landmark vector length', code: 'face_invalid_vector'),
      );
    }

    try {
      final List<double> normalized = _config.runInBackgroundIsolate
          ? await compute(_normalizePayload, _NormalizePayload(inputVector: inputVector, mean: spec.mean, std: spec.std))
          : _normalizeVector(inputVector, spec.mean, spec.std);
      debugPrint('[face_trace][normalization_success] vector=${normalized.length}');

      final Interpreter interpreter = await _loadInterpreter();
      final List<List<double>> output = List<List<double>>.generate(1, (_) => <double>[0], growable: false);
      interpreter.run(<List<double>>[normalized], output);

      final _ParsedPrediction parsed = _parsePrediction(output.first, labels, spec.classifierThreshold);
      debugPrint('[face_trace][tflite_predict_success] score=${parsed.droopScore} threshold=${parsed.thresholdUsed}');
      return Success<FacialDroopPrediction>(
        FacialDroopPrediction(
          label: parsed.label,
          confidence: parsed.confidence,
          droopScore: parsed.droopScore,
          thresholdUsed: parsed.thresholdUsed,
        ),
      );
    } on FlutterError catch (error) {
      debugPrint('[face_trace][tflite_predict_failed] flutter_error=$error');
      return Failure<FacialDroopPrediction>(
        AppError(message: error.message ?? 'Modelo TFLite no encontrado o no cargado', code: 'face_tflite_not_loaded'),
      );
    } on ArgumentError {
      debugPrint('[face_trace][tflite_predict_failed] arg_error');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error de dimensión de input para TFLite', code: 'face_invalid_input_dim'),
      );
    } catch (_) {
      debugPrint('[face_trace][tflite_predict_failed] unknown');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Facial droop inference failed', code: 'face_inference_failed'),
      );
    }
  }

  Future<Interpreter> _loadInterpreter() async {
    if (_interpreter != null) {
      return _interpreter!;
    }

    final String configured = _config.modelAssetPath;
    if (configured.toLowerCase().endsWith('.onnx')) {
      throw FlutterError(
        'Modelo ONNX configurado ($configured), pero este datasource usa TFLite. '
        'Exporta el .tflite con modelo_Mobila_Face/export_mobile_model.py',
      );
    }

    final List<String> candidates = <String>{configured, ..._fallbackModelAssetPaths}.toList(growable: false);
    final List<String> tried = <String>[];
    for (final String candidate in candidates) {
      final String assetKey = candidate.replaceFirst('assets/', '');
      tried.add(candidate);
      try {
        _interpreter = await Interpreter.fromAsset(assetKey);
        debugPrint('[face_trace][tflite_model_loaded] asset=$candidate');
        return _interpreter!;
      } on ArgumentError {
        continue;
      }
    }

    throw FlutterError('No se encontró un modelo TFLite. Rutas intentadas: ${tried.join(', ')}');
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
      throw const FormatException('labels empty');
    }
    return _cachedLabels!;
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

_ParsedPrediction _parsePrediction(List<double> output, List<String> labels, double classifierThreshold) {
  final double raw = output.isEmpty ? 0 : output.first;
  final double droopScore = raw > 1 || raw < 0 ? _sigmoid(raw) : raw;

  final bool isPalsy = droopScore >= classifierThreshold;
  final int normalIdx = labels.indexWhere((String value) => value.toLowerCase() == 'normal');
  final int palsyIdx = labels.indexWhere((String value) => value.toLowerCase() == 'palsy');

  final FacePredictionLabel label;
  if (normalIdx != -1 && palsyIdx != -1) {
    label = isPalsy ? FacePredictionLabel.palsy : FacePredictionLabel.normal;
  } else {
    label = isPalsy ? FacePredictionLabel.palsy : FacePredictionLabel.normal;
  }

  return _ParsedPrediction(
    label: label,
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
