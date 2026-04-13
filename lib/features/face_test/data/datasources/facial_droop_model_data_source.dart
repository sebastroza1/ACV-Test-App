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
        thresholdUsed: 0.23,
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
  static const int _xyBlockLength = 936;
  static const int _geometryBlockStart = 936;
  static const int _geometryBlockEndExclusive = 1001;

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
      final List<double> normalized = _config.runInBackgroundIsolate
          ? await compute(_normalizePayload, _NormalizePayload(inputVector: inputVector, mean: spec.mean, std: spec.std))
          : _normalizeVector(inputVector, spec.mean, spec.std);

      final int nanCount = normalized.where((double v) => v.isNaN).length;
      final int infCount = normalized.where((double v) => v.isInfinite).length;
      if (nanCount > 0 || infCount > 0) {
        return const Failure<FacialDroopPrediction>(
          AppError(message: 'Features normalizados inválidos (NaN/Inf)', code: 'face_invalid_normalized_values'),
        );
      }

      final _Stats normalizedStats = _stats(normalized);
      final List<double> rawXyBlock = inputVector.sublist(0, _xyBlockLength);
      final List<double> rawGeometryBlock = inputVector.sublist(_geometryBlockStart, _geometryBlockEndExclusive);
      final List<double> normalizedXyBlock = normalized.sublist(0, _xyBlockLength);
      final List<double> normalizedGeometryBlock = normalized.sublist(_geometryBlockStart, _geometryBlockEndExclusive);

      _debugLog('[FACE_DEBUG] raw_feature_stats min=${rawStats.min} max=${rawStats.max} mean=${rawStats.mean}');
      _debugLog('[FACE_DEBUG] normalized_feature_stats min=${normalizedStats.min} max=${normalizedStats.max} mean=${normalizedStats.mean}');
      _debugLog('[FACE_DEBUG] xy_block_stats min=${_stats(rawXyBlock).min} max=${_stats(rawXyBlock).max} mean=${_stats(rawXyBlock).mean}');
      _debugLog('[FACE_DEBUG] geometry_block_stats min=${_stats(rawGeometryBlock).min} max=${_stats(rawGeometryBlock).max} mean=${_stats(rawGeometryBlock).mean}');
      _debugLog('[FACE_DEBUG] geometry_first_20_values=${rawGeometryBlock.take(20).toList(growable: false)}');

      final List<Map<String, Object>> topDrift = _topFeatureDrift(
        raw: inputVector,
        normalized: normalized,
        mean: spec.mean,
        std: spec.std,
      );
      final List<Map<String, Object>> geometryTopDrift = topDrift
          .where((Map<String, Object> item) => (item['index'] as int) >= _geometryBlockStart)
          .toList(growable: false);
      _debugLog('[FACE_FRAME_DIAG] top_feature_drift=$topDrift');
      _debugLog('[FACE_DEBUG] geometry_top_feature_drift=$geometryTopDrift');

      final _MismatchBreakdown mismatchBreakdown = _computeMismatchBreakdown(normalized);
      final bool pipelineMismatchDetected = mismatchBreakdown.totalCount > 0;
      if (pipelineMismatchDetected) {
        debugPrint('PIPELINE_MISMATCH_DETECTED min=${normalizedStats.min} max=${normalizedStats.max}');
        if (mismatchBreakdown.geometryCount > mismatchBreakdown.xyCount) {
          debugPrint('GEOMETRY_BLOCK_MISMATCH_DETECTED geometry_out_of_range=${mismatchBreakdown.geometryCount} xy_out_of_range=${mismatchBreakdown.xyCount}');
        }
      }
      _debugLog('[FACE_DEBUG] out_of_range_percent=${mismatchBreakdown.percent.toStringAsFixed(2)} xy_out_of_range=${mismatchBreakdown.xyCount} geometry_out_of_range=${mismatchBreakdown.geometryCount} total_out_of_range=${mismatchBreakdown.totalCount}');
      _debugLog('[FACE_DEBUG] review_indices_938_939_940_978_979_986_996_997=${_specificFeatureDiagnostics(inputVector, normalized, spec.mean, spec.std)}');
      debugPrint('[FACE_PIPELINE_DEBUG] inference_blocked_invalid_pipeline=false');

      final Interpreter interpreter = await _loadInterpreter();
      final Tensor inputTensor = interpreter.getInputTensor(0);
      final Tensor outputTensor = interpreter.getOutputTensor(0);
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
      final Object modelOutput = _buildOutputContainer(outputShape);
      interpreter.run(<List<double>>[normalized], modelOutput);
      final List<double> rawOutput = _flattenOutput(modelOutput);
      final double rawScore = rawOutput.isEmpty ? double.nan : rawOutput.first;
      _debugLog('[FACE_DEBUG] model_output_raw=$rawOutput');
      if (rawScore.isNaN || rawScore.isInfinite || rawScore < 0 || rawScore > 1) {
        debugPrint('INVALID_MODEL_OUTPUT raw_score=$rawScore raw_output=$rawOutput');
      }

      final _ParsedPrediction parsed = _parseOutput(
        rawOutput: rawOutput,
        labels: spec.labels,
        threshold: spec.resolvedThreshold,
      );

      _debugLog('[FACE_FRAME_DIAG] threshold_used=${parsed.thresholdUsed}');
      _debugLog('[FACE_FRAME_DIAG] final_score=${parsed.droopScore}');
      _debugLog('[FACE_FRAME_DIAG] final_label=${parsed.label.name}');

      await _exportDebugFeatures(
        featuresRaw: inputVector,
        featuresNormalized: normalized,
        rawXyBlock: rawXyBlock,
        rawGeometryBlock: rawGeometryBlock,
        normalizedXyBlock: normalizedXyBlock,
        normalizedGeometryBlock: normalizedGeometryBlock,
        outputRaw: rawOutput,
        finalScore: parsed.droopScore,
        thresholdUsed: parsed.thresholdUsed,
        finalLabel: parsed.label.name,
        topFeatureDrift: topDrift,
        geometryTopFeatureDrift: geometryTopDrift,
      );

      await _patchFrameDebug(
        debugFrameId: debugFrameId,
        rawOutput: rawOutput,
        finalScore: parsed.droopScore,
        finalLabel: parsed.label.name,
        thresholdUsed: parsed.thresholdUsed,
        topFeatureDrift: topDrift,
        geometryTopFeatureDrift: geometryTopDrift,
      );

      return Success<FacialDroopPrediction>(
        FacialDroopPrediction(
          label: parsed.label,
          confidence: parsed.confidence,
          droopScore: parsed.droopScore,
          thresholdUsed: parsed.thresholdUsed,
        ),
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
    required List<Map<String, Object>> geometryTopFeatureDrift,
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
      payload['geometry_top_feature_drift'] = geometryTopFeatureDrift;
      await file.writeAsString(jsonEncode(payload), flush: true);
    } catch (_) {}
  }

  Future<void> _exportDebugFeatures({
    required List<double> featuresRaw,
    required List<double> featuresNormalized,
    required List<double> rawXyBlock,
    required List<double> rawGeometryBlock,
    required List<double> normalizedXyBlock,
    required List<double> normalizedGeometryBlock,
    required List<double> outputRaw,
    required double finalScore,
    required double thresholdUsed,
    required String finalLabel,
    required List<Map<String, Object>> topFeatureDrift,
    required List<Map<String, Object>> geometryTopFeatureDrift,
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
        'raw_xy_block': rawXyBlock,
        'raw_geometry_block': rawGeometryBlock,
        'normalized_xy_block': normalizedXyBlock,
        'normalized_geometry_block': normalizedGeometryBlock,
        'xy_block_stats': _stats(rawXyBlock).toJson(),
        'geometry_block_stats': _stats(rawGeometryBlock).toJson(),
        'normalized_xy_block_stats': _stats(normalizedXyBlock).toJson(),
        'normalized_geometry_block_stats': _stats(normalizedGeometryBlock).toJson(),
        'output_raw_tensor': outputRaw,
        'threshold_used': thresholdUsed,
        'final_score': finalScore,
        'final_label': finalLabel,
        'top_feature_drift': topFeatureDrift,
        'geometry_top_feature_drift': geometryTopFeatureDrift,
      });
      await file.writeAsString(jsonEncode(payload), flush: true);
    } catch (_) {}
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
        'name': _featureNameForIndex(i),
        'raw': raw[i],
        'mean': mean[i],
        'std': std[i],
        'normalized': normalized[i],
      };
    }).toList(growable: false);
  }

  _MismatchBreakdown _computeMismatchBreakdown(List<double> normalized) {
    int total = 0;
    int xy = 0;
    int geometry = 0;
    for (int i = 0; i < normalized.length; i++) {
      if (normalized[i] > 10 || normalized[i] < -10) {
        total++;
        if (i < _xyBlockLength) {
          xy++;
        } else if (i < _geometryBlockEndExclusive) {
          geometry++;
        }
      }
    }
    final double percent = normalized.isEmpty ? 0 : (total * 100.0) / normalized.length;
    return _MismatchBreakdown(totalCount: total, xyCount: xy, geometryCount: geometry, percent: percent);
  }

  List<Map<String, Object>> _specificFeatureDiagnostics(
    List<double> raw,
    List<double> normalized,
    List<double> mean,
    List<double> std,
  ) {
    const List<int> indices = <int>[938, 939, 940, 978, 979, 986, 996, 997];
    return indices.map((int i) {
      return <String, Object>{
        'index': i,
        'name': _featureNameForIndex(i),
        'raw': raw[i],
        'mean': mean[i],
        'std': std[i],
        'normalized': normalized[i],
      };
    }).toList(growable: false);
  }

  String _blockNameForFeature(int index) {
    if (index < _xyBlockLength) {
      return 'xy_flatten';
    }
    if (index < _geometryBlockEndExclusive) {
      return 'geometry';
    }
    return 'unknown';
  }

  String _featureNameForIndex(int index) {
    if (index < 936 || index > 1000) {
      return 'unknown';
    }
    if (index == 1000) {
      return 'mouth_angle';
    }
    const List<List<int>> pairs = <List<int>>[
      <int>[33, 263],
      <int>[133, 362],
      <int>[159, 386],
      <int>[145, 374],
      <int>[70, 300],
      <int>[63, 293],
      <int>[105, 334],
      <int>[66, 296],
      <int>[55, 285],
      <int>[46, 276],
      <int>[50, 280],
      <int>[52, 282],
      <int>[61, 291],
      <int>[40, 270],
      <int>[39, 269],
      <int>[37, 267],
      <int>[0, 17],
      <int>[13, 14],
      <int>[78, 308],
      <int>[95, 324],
      <int>[88, 318],
      <int>[178, 402],
      <int>[87, 317],
      <int>[84, 314],
      <int>[181, 405],
      <int>[146, 375],
      <int>[91, 321],
      <int>[181, 405],
      <int>[172, 397],
      <int>[136, 365],
      <int>[150, 379],
      <int>[149, 378],
    ];
    final int local = index - 936;
    final int pairIndex = local ~/ 2;
    final bool isY = local.isEven;
    final List<int> pair = pairs[pairIndex];
    return isY ? 'pair_${pair[0]}_${pair[1]}_delta_y' : 'pair_${pair[0]}_${pair[1]}_delta_z';
  }

  Future<Interpreter> _loadInterpreter() async {
    if (_interpreter != null) {
      return _interpreter!;
    }
    if (!_supportedModelAssets.contains(_config.modelAssetPath)) {
      throw const FormatException('Mobile flow requires a supported mobile TFLite asset');
    }
    final List<String> candidatePaths = <String>[
      _config.modelAssetPath,
      ..._supportedModelAssets.where((String path) => path != _config.modelAssetPath),
    ];

    for (final String candidatePath in candidatePaths) {
      try {
        _interpreter = await Interpreter.fromAsset(candidatePath);
        return _interpreter!;
      } catch (_) {}
    }
    throw FlutterError('TFLite model not found. Tried: ${candidatePaths.join(', ')}');
  }

  Future<FeatureSpec> _loadFeatureSpec() async {
    if (_cachedSpec != null) {
      return _cachedSpec!;
    }
    final String rawSpec = await rootBundle.loadString(_config.featureSpecAssetPath);
    _cachedSpec = FeatureSpec.fromJson(json.decode(rawSpec) as Map<String, dynamic>);
    return _cachedSpec!;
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

class _MismatchBreakdown {
  const _MismatchBreakdown({
    required this.totalCount,
    required this.xyCount,
    required this.geometryCount,
    required this.percent,
  });

  final int totalCount;
  final int xyCount;
  final int geometryCount;
  final double percent;
}
