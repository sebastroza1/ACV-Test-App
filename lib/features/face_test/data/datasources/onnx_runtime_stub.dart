import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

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

class FlutterOnnxInferenceEngine implements OnnxInferenceEngine {
  FlutterOnnxInferenceEngine();

  final OnnxRuntime _runtime = OnnxRuntime();
  OrtSession? _session;
  String? _cachedModelPath;

  @override
  Future<List<double>> run({
    required String modelAssetPath,
    required List<double> input,
  }) async {
    try {
      final OrtSession session = await _resolveSession(modelAssetPath);
      final OrtValue inputTensor = await OrtValue.fromList(input, <int>[1, input.length]);
      final String inputName = _resolveInputName(session);
      final Map<String, OrtValue> outputs = await session.run(<String, OrtValue>{inputName: inputTensor});

      if (outputs.isEmpty) {
        return const <double>[];
      }

      final OrtValue first = outputs.values.first;
      final dynamic rawList = await first.asList();
      final Iterable<dynamic> flattened = _flatten(rawList);
      return flattened.map((dynamic item) => (item as num).toDouble()).toList(growable: false);
    } catch (_) {
      return const <double>[];
    }
  }

  Future<OrtSession> _resolveSession(String modelAssetPath) async {
    if (_session != null && _cachedModelPath == modelAssetPath) {
      return _session!;
    }

    _session = await _runtime.createSessionFromAsset(modelAssetPath);
    _cachedModelPath = modelAssetPath;
    return _session!;
  }


  String _resolveInputName(OrtSession session) {
    try {
      final dynamic names = session.inputNames;
      if (names is Iterable && names.isNotEmpty) {
        return names.first.toString();
      }
    } catch (_) {}
    return 'input';
  }

  Iterable<dynamic> _flatten(dynamic value) sync* {
    if (value is Iterable<dynamic>) {
      for (final dynamic item in value) {
        yield* _flatten(item);
      }
      return;
    }
    yield value;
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
