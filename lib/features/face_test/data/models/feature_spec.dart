class FeatureSpec {
  const FeatureSpec({
    required this.inputDim,
    required this.classifierThreshold,
    required this.mean,
    required this.std,
    required this.labels,
  });

  factory FeatureSpec.fromJson(Map<String, dynamic> json) {
    final int inputDim = (json['input_dim'] ?? json['inputDim'] ?? json['vectorLength'] ?? 1404) as int;
    final List<double> mean = _parseNumericList(json['mean'], inputDim, 0);
    final List<double> std = _parseNumericList(json['std'], inputDim, 1);
    final List<String> labels = ((json['labels'] as List<dynamic>?) ?? const <dynamic>[])
        .map((dynamic e) => e.toString())
        .toList(growable: false);

    return FeatureSpec(
      inputDim: inputDim,
      classifierThreshold: ((json['classifier_threshold'] ?? json['classifierThreshold'] ?? 0.5) as num)
          .toDouble(),
      mean: mean,
      std: std,
      labels: labels,
    );
  }

  final int inputDim;
  final double classifierThreshold;
  final List<double> mean;
  final List<double> std;
  final List<String> labels;

  bool get isConsistent => mean.length == inputDim && std.length == inputDim;

  static List<double> _parseNumericList(dynamic raw, int expectedLength, double fallback) {
    final List<dynamic>? list = raw as List<dynamic>?;
    if (list == null || list.length != expectedLength) {
      return List<double>.filled(expectedLength, fallback, growable: false);
    }
    return list.map((dynamic e) => (e as num).toDouble()).toList(growable: false);
  }
}
