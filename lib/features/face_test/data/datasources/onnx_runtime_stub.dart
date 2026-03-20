import 'facial_droop_model_data_source.dart';

class StubOnnxInferenceEngine implements OnnxInferenceEngine {
  @override
  Future<List<double>> run({
    required String modelAssetPath,
    required List<double> input,
  }) async {
    return <double>[0.82, 0.18];
  }
}
