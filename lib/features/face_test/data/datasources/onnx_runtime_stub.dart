import 'package:flutter/services.dart';

import 'facial_droop_model_data_source.dart';

class PlatformOnnxInferenceEngine implements OnnxInferenceEngine {
  PlatformOnnxInferenceEngine({
    MethodChannel? channel,
    OnnxInferenceEngine? fallback,
  })  : _channel = channel ?? const MethodChannel('acv_test_app/onnx'),
        _fallback = fallback;

  final MethodChannel _channel;
  final OnnxInferenceEngine? _fallback;

  @override
  Future<List<double>> run({
    required String modelAssetPath,
    required List<double> input,
  }) async {
    try {
      final List<dynamic>? output =
          await _channel.invokeListMethod<dynamic>('runInference', <String, dynamic>{
        'modelAssetPath': modelAssetPath,
        'input': input,
      });
      if (output == null || output.isEmpty) {
        if (_fallback != null) {
          return _fallback.run(modelAssetPath: modelAssetPath, input: input);
        }
        return const <double>[];
      }
      return output
          .map((dynamic value) => (value as num).toDouble())
          .toList(growable: false);
    } on MissingPluginException {
      if (_fallback != null) {
        return _fallback.run(modelAssetPath: modelAssetPath, input: input);
      }
      return const <double>[];
    } on PlatformException {
      if (_fallback != null) {
        return _fallback.run(modelAssetPath: modelAssetPath, input: input);
      }
      return const <double>[];
    }
  }
}

class StubOnnxInferenceEngine implements OnnxInferenceEngine {
  @override
  Future<List<double>> run({
    required String modelAssetPath,
    required List<double> input,
  }) async {
    double leftEnergy = 0;
    double rightEnergy = 0;

    for (int index = 0; index < input.length; index += 6) {
      leftEnergy += input[index].abs();
      if (index + 3 < input.length) {
        rightEnergy += input[index + 3].abs();
      }
    }

    final double asymmetry =
        (leftEnergy - rightEnergy).abs() / ((leftEnergy + rightEnergy) + 1);
    final double palsyProbability = asymmetry.clamp(0, 1).toDouble();

    return <double>[1 - palsyProbability, palsyProbability];
  }
}
