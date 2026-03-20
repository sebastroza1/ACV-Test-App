import 'package:flutter/services.dart';

import 'facial_droop_model_data_source.dart';

class PlatformOnnxInferenceEngine implements OnnxInferenceEngine {
  PlatformOnnxInferenceEngine({
    MethodChannel? channel,
    OnnxInferenceEngine? fallback,
  })  : _channel = channel ?? const MethodChannel('acv_test_app/onnx'),
        _fallback = fallback ?? StubOnnxInferenceEngine();

  final MethodChannel _channel;
  final OnnxInferenceEngine _fallback;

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
        return _fallback.run(modelAssetPath: modelAssetPath, input: input);
      }
      return output
          .map((dynamic value) => (value as num).toDouble())
          .toList(growable: false);
    } on MissingPluginException {
      return _fallback.run(modelAssetPath: modelAssetPath, input: input);
    } on PlatformException {
      return _fallback.run(modelAssetPath: modelAssetPath, input: input);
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
