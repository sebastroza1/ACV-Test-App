import 'dart:convert';
import 'dart:io';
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
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector, {String? debugFrameId});
}

class MockFacialDroopModelDataSource implements FacialDroopModelDataSource {
  @override
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector, {String? debugFrameId}) async {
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

  static const List<String> _supportedModelAssets = <String>[
    'artifacts/palsy_facemesh_mobile.tflite',
    'artifacts/palsy_facemesh_mlp.tflite',
  ];

  final FaceConfig _config;

  FeatureSpec? _cachedSpec;
  Interpreter? _interpreter;

  @override
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector, {String? debugFrameId}) async {
    final FeatureSpec spec;
    try {
      spec = await _loadFeatureSpec();
    } on FlutterError {
      debugPrint('[FACE_ERROR] feature_spec_not_found path=${_config.featureSpecAssetPath}');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error cargando feature_spec.json', code: 'face_spec_missing'),
      );
    } catch (error) {
      debugPrint('[FACE_ERROR] invalid_feature_spec error=$error');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error leyendo configuración del modelo facial', code: 'face_feature_spec_invalid'),
      );
    }

    if (!spec.isConsistent) {
      debugPrint('[FACE_ERROR] feature_spec_mobile_contract_mismatch dim=${spec.vectorLength} layout=${spec.layout} landmarks=${spec.landmarkCount} refine=${spec.refineLandmarks} blocks=${spec.xyFlattenDim}+${spec.geometryDim}');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'feature_spec.json no cumple contrato mobile', code: 'face_feature_spec_invalid'),
      );
    }

    debugPrint(
      '[FACE_RUNTIME] expected_feature_dim=${spec.vectorLength} actual_feature_dim=${inputVector.length} '
      'threshold_used=${spec.resolvedThreshold}',
    );
    if (inputVector.length != spec.vectorLength) {
      debugPrint('[FACE_ERROR] invalid_feature_vector got=${inputVector.length} expected=${spec.vectorLength}');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error construyendo features faciales', code: 'face_invalid_vector'),
      );
    }
    if (inputVector.length != 1001) {
      return Failure<FacialDroopPrediction>(
        AppError(
          message: 'Longitud inválida de input para modelo: ${inputVector.length} (esperado 1001).',
          code: 'face_invalid_input_dim',
        ),
      );
    }
    final int rawNanCount = inputVector.where((double v) => v.isNaN).length;
    final int rawInfCount = inputVector.where((double v) => v.isInfinite).length;
    if (rawNanCount > 0 || rawInfCount > 0) {
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Input del modelo contiene NaN/Inf.', code: 'face_invalid_vector'),
      );
    }

    try {
      final _Stats rawStats = _stats(inputVector);
      _debugLog(
        '[FACE_FRAME_DIAG] feature_vector_stats min=${rawStats.min.toStringAsFixed(4)} max=${rawStats.max.toStringAsFixed(4)} mean=${rawStats.mean.toStringAsFixed(4)}',
      );

      final List<double> normalized = _config.runInBackgroundIsolate
          ? await compute(_normalizePayload, _NormalizePayload(inputVector: inputVector, mean: spec.mean, std: spec.std))
          : _normalizeVector(inputVector, spec.mean, spec.std);

      final int nanCount = normalized.where((double v) => v.isNaN).length;
      final int infCount = normalized.where((double v) => v.isInfinite).length;
      _debugLog('[FACE_NORMALIZATION] nan_count=$nanCount inf_count=$infCount');
      _debugLog('[FACE_FRAME_DIAG] nan_count=$nanCount');
      _debugLog('[FACE_FRAME_DIAG] inf_count=$infCount');
      if (nanCount > 0 || infCount > 0) {
        return const Failure<FacialDroopPrediction>(
          AppError(message: 'Features normalizados inválidos (NaN/Inf)', code: 'face_invalid_normalized_values'),
        );
      }

      final _Stats normalizedStats = _stats(normalized);
      final double meanAbs = normalized.fold<double>(0, (double a, double b) => a + b.abs()) / normalized.length;
      _debugLog('[FACE_FRAME_DIAG] normalized_min=${normalizedStats.min}');
      _debugLog('[FACE_FRAME_DIAG] normalized_max=${normalizedStats.max}');
      _debugLog('[FACE_FRAME_DIAG] normalized_mean=${normalizedStats.mean}');
      _debugLog('[FACE_DIAG] normalized_vector_mean_abs=$meanAbs');
      _debugLog('[FACE_DEBUG] raw_feature_stats min=${rawStats.min} max=${rawStats.max} mean=${rawStats.mean}');
      _debugLog(
        '[FACE_DEBUG] normalized_feature_stats min=${normalizedStats.min} max=${normalizedStats.max} mean=${normalizedStats.mean}',
      );

      final bool pipelineMismatchDetected = normalizedStats.max > 10 || normalizedStats.min < -10;
      final List<Map<String, Object>> topDrift = _topFeatureDrift(
        raw: inputVector,
        normalized: normalized,
        mean: spec.mean,
        std: spec.std,
      );
      _debugLog('[FACE_FRAME_DIAG] top_feature_drift=$topDrift');
      if (pipelineMismatchDetected) {
        debugPrint('PIPELINE_MISMATCH_DETECTED min=${normalizedStats.min} max=${normalizedStats.max}');
        debugPrint(
          '[FACE_PIPELINE_ERROR] code=face_pipeline_mismatch message=pipeline_input_out_of_distribution '
          'rejection_reason=normalized_values_out_of_range normalized_min=${normalizedStats.min} '
          'normalized_max=${normalizedStats.max} normalized_mean=${normalizedStats.mean} raw_nan_count=$rawNanCount '
          'raw_inf_count=$rawInfCount nan_count=$nanCount inf_count=$infCount threshold_used=${spec.resolvedThreshold} '
          'feature_vector_length=${inputVector.length} top_feature_drift=$topDrift',
        );
        debugPrint('[FACE_CAPTURE_ABORT] inference_blocked_invalid_pipeline=true');
        return const Failure<FacialDroopPrediction>(
          AppError(message: 'Pipeline de features inválido (input fuera de distribución).', code: 'face_pipeline_mismatch'),
        );
      } else {
        debugPrint('[FACE_PIPELINE_DEBUG] inference_blocked_invalid_pipeline=false');
      }

      final Interpreter interpreter = await _loadInterpreter();
      final Tensor inputTensor = interpreter.getInputTensor(0);
      final Tensor outputTensor = interpreter.getOutputTensor(0);
      _debugLog('[FACE_MODEL] input_shape=${inputTensor.shape} output_shape=${outputTensor.shape} output_type=${outputTensor.type}');
      final List<int> inputShape = inputTensor.shape;
      final int inputWidth = inputShape.isEmpty ? 0 : inputShape.last;
      if (inputWidth != spec.vectorLength) {
        return Failure<FacialDroopPrediction>(
          AppError(
            message: 'model_spec_dim_mismatch: model_input=$inputWidth spec_vector=${spec.vectorLength}',
            code: 'face_invalid_input_dim',
          ),
        );
      }

      final List<int> outputShape = outputTensor.shape;
      final int outputElements = outputShape.fold<int>(1, (int acc, int e) => acc * e);
      if (outputElements <= 0) {
        return const Failure<FacialDroopPrediction>(
          AppError(message: 'Salida inválida del modelo TFLite', code: 'face_invalid_output_shape'),
        );
      }

      final Object modelOutput = _buildOutputContainer(outputShape);
      interpreter.run(<List<double>>[normalized], modelOutput);
      final List<double> rawOutput = _flattenOutput(modelOutput);
      _debugLog('[FACE_FRAME_DIAG] raw_output_tensor=$rawOutput');
      _debugLog('[FACE_DEBUG] model_output_raw=$rawOutput');
      final double rawScore = rawOutput.isEmpty ? double.nan : rawOutput.first;
      if (rawScore.isNaN || rawScore.isInfinite || rawScore < 0 || rawScore > 1) {
        debugPrint('INVALID_MODEL_OUTPUT raw_score=$rawScore raw_output=$rawOutput');
      }

      final _ParsedPrediction parsed = _parseOutput(
        rawOutput: rawOutput,
        labels: spec.labels,
        threshold: spec.resolvedThreshold,
      );

      _debugLog(
        '[FACE_OUTPUT] final_score=${parsed.droopScore.toStringAsFixed(4)} output_interpretation=${parsed.interpretation} threshold=${parsed.thresholdUsed.toStringAsFixed(4)}',
      );
      _debugLog('[FACE_FRAME_DIAG] threshold_used=${parsed.thresholdUsed}');
      _debugLog('[FACE_FRAME_DIAG] final_score=${parsed.droopScore}');
      _debugLog('[FACE_FRAME_DIAG] final_label=${parsed.label.name}');
      debugPrint('[FACE_RUNTIME] raw_score=$rawScore final_score=${parsed.droopScore} final_label=${parsed.label.name} threshold_mobile=${parsed.thresholdUsed}');

      await _exportDebugFeatures(
        featuresRaw: inputVector,
        featuresNormalized: normalized,
        outputRaw: rawOutput,
        finalScore: parsed.droopScore,
        thresholdUsed: parsed.thresholdUsed,
        finalLabel: parsed.label.name,
        topFeatureDrift: topDrift,
      );
      await _patchFrameDebug(
        debugFrameId: debugFrameId,
        rawOutput: rawOutput,
        finalScore: parsed.droopScore,
        finalLabel: parsed.label.name,
        thresholdUsed: parsed.thresholdUsed,
        topFeatureDrift: topDrift,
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
      debugPrint('[FACE_ERROR] tflite_not_loaded path=${_config.modelAssetPath}');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error cargando modelo facial', code: 'face_tflite_not_loaded'),
      );
    } on ArgumentError catch (error) {
      debugPrint('[FACE_ERROR] tflite_input_error error=$error');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error normalizando o dimensionando features', code: 'face_invalid_input_dim'),
      );
    } catch (error) {
      debugPrint('[FACE_ERROR] inference_failed error=$error');
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Error ejecutando inferencia del modelo facial', code: 'face_inference_failed'),
      );
    }
  }

  Future<void> _patchFrameDebug({
    required String? debugFrameId,
    required List<double> rawOutput,
    required double finalScore,
    required String finalLabel,
    required double thresholdUsed,
    required List<Map<String, Object>> topFeatureDrift,
  }) async {
    if (!kDebugMode || debugFrameId == null || debugFrameId.isEmpty) {
      return;
    }
    try {
      final File file = File('/storage/emulated/0/Download/face_frame_debug_$debugFrameId.json');
      if (!await file.exists()) {
        return;
      }
      final Map<String, dynamic> payload = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      payload['raw_output_tensor'] = rawOutput;
      payload['final_score'] = finalScore;
      payload['final_label'] = finalLabel;
      payload['threshold_used'] = thresholdUsed;
      payload['top_feature_drift'] = topFeatureDrift;
      await file.writeAsString(jsonEncode(payload), flush: true);
    } catch (_) {}
  }

  Future<void> _exportDebugFeatures({
    required List<double> featuresRaw,
    required List<double> featuresNormalized,
    required List<double> outputRaw,
    required double finalScore,
    required double thresholdUsed,
    required String finalLabel,
    required List<Map<String, Object>> topFeatureDrift,
  }) async {
    if (!kDebugMode) {
      return;
    }
    try {
      final Directory outDir = Directory('/storage/emulated/0/Download');
      if (!await outDir.exists()) {
        return;
      }
      final File file = File('${outDir.path}/debug_features.json');
      Map<String, dynamic> payload = <String, dynamic>{};
      if (await file.exists()) {
        final String existing = await file.readAsString();
        if (existing.trim().isNotEmpty) {
          payload = jsonDecode(existing) as Map<String, dynamic>;
        }
      }
      payload.addAll(<String, dynamic>{
        'timestamp': DateTime.now().toIso8601String(),
        'features_raw': featuresRaw,
        'features_normalized': featuresNormalized,
        'feature_vector_stats': _stats(featuresRaw).toJson(),
        'normalized_vector_stats': _stats(featuresNormalized).toJson(),
        'features_raw_stats': _stats(featuresRaw).toJson(),
        'features_normalized_stats': _stats(featuresNormalized).toJson(),
        'output_raw_tensor': outputRaw,
        'threshold_used': thresholdUsed,
        'final_score': finalScore,
        'final_label': finalLabel,
        'top_feature_drift': topFeatureDrift,
      });
      await file.writeAsString(jsonEncode(payload), flush: true);
      debugPrint('[FACE_FEATURES] exported_debug_features path=${file.path}');
    } catch (error) {
      debugPrint('[FACE_ERROR] export_debug_features_failed error=$error');
    }
  }

  void _debugLog(String message) {
    if (!kDebugMode) {
      return;
    }
    debugPrint(message);
  }

  List<Map<String, Object>> _topFeatureDrift({
    required List<double> raw,
    required List<double> normalized,
    required List<double> mean,
    required List<double> std,
  }) {
    final List<int> indices = List<int>.generate(normalized.length, (int i) => i);
    indices.sort((int a, int b) => normalized[b].abs().compareTo(normalized[a].abs()));
    final int takeN = indices.length < 20 ? indices.length : 20;
    return indices.take(takeN).map((int i) {
      return <String, Object>{
        'index': i,
        'block': _blockNameForFeature(i),
        'raw': raw[i],
        'mean': mean[i],
        'std': std[i],
        'normalized': normalized[i],
      };
    }).toList(growable: false);
  }

  String _blockNameForFeature(int index) {
    if (index < 936) {
      return 'xy_flatten';
    }
    if (index < 1000) {
      return 'symmetry_yz';
    }
    if (index == 1000) {
      return 'mouth_angle';
    }
    return 'unknown';
  }

  Future<Interpreter> _loadInterpreter() async {
    if (_interpreter != null) {
      return _interpreter!;
    }

    if (!_supportedModelAssets.contains(_config.modelAssetPath)) {
      debugPrint('[FACE_ERROR] invalid_model_asset_for_mobile path=${_config.modelAssetPath}');
      throw const FormatException('Mobile flow requires a supported mobile TFLite asset');
    }

    final List<String> candidatePaths = <String>[
      _config.modelAssetPath,
      ..._supportedModelAssets.where((String path) => path != _config.modelAssetPath),
    ];

    final List<String> failedPaths = <String>[];
    for (final String candidatePath in candidatePaths) {
      debugPrint('[FACE_RUNTIME] model_load_attempt path=$candidatePath');
      try {
        _interpreter = await Interpreter.fromAsset(candidatePath);
        if (candidatePath != _config.modelAssetPath) {
          debugPrint('[FACE_RUNTIME] model_asset_fallback_used configured=${_config.modelAssetPath} loaded=$candidatePath');
        }
        debugPrint('[FACE_RUNTIME] model_asset_loaded path=$candidatePath');
        return _interpreter!;
      } catch (error) {
        failedPaths.add(candidatePath);
        debugPrint('[FACE_RUNTIME] model_load_failed path=$candidatePath error=$error');
      }
    }
    throw FlutterError('TFLite model not found. Tried: ${failedPaths.join(', ')}');
  }

  Future<FeatureSpec> _loadFeatureSpec() async {
    if (_cachedSpec != null) {
      return _cachedSpec!;
    }
    debugPrint('[FACE_RUNTIME] spec_load_attempt path=${_config.featureSpecAssetPath}');
    try {
      final String rawSpec = await rootBundle.loadString(_config.featureSpecAssetPath);
      _cachedSpec = FeatureSpec.fromJson(json.decode(rawSpec) as Map<String, dynamic>);
      debugPrint(
        '[FACE_RUNTIME] spec_loaded path=${_config.featureSpecAssetPath} expected_landmarks=${_cachedSpec!.landmarkCount} expected_feature_dim=${_cachedSpec!.vectorLength} threshold_mobile=${_cachedSpec!.classifierThresholdMobile.toStringAsFixed(3)} layout=${_cachedSpec!.layout}',
      );
      return _cachedSpec!;
    } catch (error) {
      debugPrint('[FACE_RUNTIME] spec_load_failed error=$error');
      rethrow;
    }
  }

}

Object _buildOutputContainer(List<int> shape) {
  if (shape.length == 2 && shape[0] == 1 && shape[1] == 1) {
    return List<List<double>>.generate(1, (_) => List<double>.filled(1, 0), growable: false);
  }
  if (shape.length == 2 && shape[0] == 1) {
    return List<List<double>>.generate(1, (_) => List<double>.filled(shape[1], 0), growable: false);
  }
  if (shape.length == 1) {
    return List<double>.filled(shape[0], 0);
  }
  throw FormatException('unsupported output shape: $shape');
}

List<double> _flattenOutput(Object output) {
  if (output is List<double>) {
    return output;
  }
  if (output is List<List<double>>) {
    return output.expand((List<double> row) => row).toList(growable: false);
  }
  throw const FormatException('unsupported output object type');
}

List<double> _normalizePayload(_NormalizePayload payload) {
  return _normalizeVector(payload.inputVector, payload.mean, payload.std);
}

List<double> _normalizeVector(List<double> inputVector, List<double> mean, List<double> std) {
  return List<double>.generate(
    inputVector.length,
    (int index) {
      final double divisor = std[index];
      if (divisor == 0) {
        throw const FormatException('std contains zero value');
      }
      return (inputVector[index] - mean[index]) / divisor;
    },
    growable: false,
  );
}

_Stats _stats(List<double> values) {
  final double minV = values.reduce(math.min);
  final double maxV = values.reduce(math.max);
  final double meanV = values.fold<double>(0, (double a, double b) => a + b) / values.length;
  return _Stats(min: minV, max: maxV, mean: meanV);
}

_ParsedPrediction _parseOutput({
  required List<double> rawOutput,
  required List<String> labels,
  required double threshold,
}) {
  if (rawOutput.isEmpty) {
    throw const FormatException('empty output tensor');
  }

  if (rawOutput.length == 1) {
    final double value = rawOutput.first;
    final bool alreadyProbability = value >= 0 && value <= 1;
    final double prob = alreadyProbability ? value : _sigmoid(value);
    final bool isPalsy = prob >= threshold;
    return _ParsedPrediction(
      label: isPalsy ? FacePredictionLabel.palsy : FacePredictionLabel.normal,
      confidence: prob,
      droopScore: prob,
      thresholdUsed: threshold,
      interpretation: alreadyProbability ? 'probability' : 'logit_sigmoid',
    );
  }

  if (rawOutput.length == 2) {
    final int palsyIndex = labels.indexWhere((String item) => item.toLowerCase() == 'palsy');
    final int normalIndex = labels.indexWhere((String item) => item.toLowerCase() == 'normal');
    if (palsyIndex == -1 || normalIndex == -1) {
      throw const FormatException('labels map for output[2] is invalid');
    }

    final bool looksProbabilities = rawOutput.every((double value) => value >= 0 && value <= 1) &&
        (rawOutput[0] + rawOutput[1] - 1).abs() < 0.05;

    final List<double> probs = looksProbabilities ? rawOutput : _softmax(rawOutput);
    final double prob = probs[palsyIndex];
    final bool isPalsy = prob >= threshold;

    return _ParsedPrediction(
      label: isPalsy ? FacePredictionLabel.palsy : FacePredictionLabel.normal,
      confidence: prob,
      droopScore: prob,
      thresholdUsed: threshold,
      interpretation: looksProbabilities ? 'softmax_probability' : 'softmax_from_logits',
    );
  }

  throw FormatException('unsupported output tensor length: ${rawOutput.length}');
}

List<double> _softmax(List<double> values) {
  final double maxVal = values.reduce(math.max);
  final List<double> exps = values.map((double v) => math.exp(v - maxVal)).toList(growable: false);
  final double sum = exps.fold<double>(0, (double a, double b) => a + b);
  return exps.map((double e) => e / sum).toList(growable: false);
}

double _sigmoid(double value) => 1 / (1 + math.exp(-value));

class _ParsedPrediction {
  const _ParsedPrediction({
    required this.label,
    required this.confidence,
    required this.droopScore,
    required this.thresholdUsed,
    required this.interpretation,
  });

  final FacePredictionLabel label;
  final double confidence;
  final double droopScore;
  final double thresholdUsed;
  final String interpretation;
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

class _Stats {
  const _Stats({required this.min, required this.max, required this.mean});

  final double min;
  final double max;
  final double mean;

  Map<String, double> toJson() => <String, double>{'min': min, 'max': max, 'mean': mean};
}
