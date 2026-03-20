import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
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
  OnnxFacialDroopModelDataSource(this._engine);

  final OnnxInferenceEngine _engine;

  @override
  Future<AppResult<FacialDroopPrediction>> predict(List<double> inputVector) async {
    final String rawSpec = await rootBundle.loadString('assets/models/feature_spec.json');
    final FeatureSpec spec = FeatureSpec.fromJson(json.decode(rawSpec) as Map<String, dynamic>);
    final List<String> labels = (await rootBundle.loadString('assets/models/labels.txt'))
        .split('\n')
        .where((String line) => line.trim().isNotEmpty)
        .toList();

    if (inputVector.length != spec.vectorLength) {
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Invalid landmark vector length', code: 'face_invalid_vector'),
      );
    }

    final List<double> normalized = List<double>.generate(
      inputVector.length,
      (int index) => (inputVector[index] - spec.mean[index]) / spec.std[index],
      growable: false,
    );

    final List<double> output = await _engine.run(
      modelAssetPath: 'assets/models/palsy_facemesh_mlp.onnx',
      input: normalized,
    );
    if (output.isEmpty) {
      return const Failure<FacialDroopPrediction>(
        AppError(message: 'Empty model output', code: 'face_empty_output'),
      );
    }

    final double palsyScore = output.length > 1 ? output[1] : output.first;
    final String label = palsyScore >= spec.classifierThreshold
        ? (labels.length > 1 ? labels[1] : 'palsy')
        : labels.first;

    return Success<FacialDroopPrediction>(
      FacialDroopPrediction(label: label, confidence: palsyScore.clamp(0, 1).toDouble()),
    );
  }
}
