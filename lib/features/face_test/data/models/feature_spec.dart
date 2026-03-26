class FeatureSpec {
  const FeatureSpec({
    required this.vectorLength,
    required this.classifierThreshold,
    required this.mean,
    required this.std,
    required this.labels,
  });

  factory FeatureSpec.fromJson(Map<String, dynamic> json) {
    final int resolvedVectorLength =
        (json['input_dim'] ?? json['vectorLength'] ?? json['vector_length'] ?? 1404) as int;
    final List<double> meanValues = _parseList(
      json['mean'] as List<dynamic>? ?? List<dynamic>.filled(resolvedVectorLength, 0),
    );
    final List<double> stdValues = _parseList(
      json['std'] as List<dynamic>? ?? List<dynamic>.filled(resolvedVectorLength, 1),
    );

    final List<String> labels = (json['labels'] as List<dynamic>? ?? const <dynamic>[])
        .map((dynamic item) => item.toString())
        .toList(growable: false);

    return FeatureSpec(
      vectorLength: resolvedVectorLength,
      classifierThreshold: ((json['classifier_threshold'] ?? json['classifierThreshold'] ?? 0.5) as num)
          .toDouble(),
      mean: meanValues,
      std: stdValues,
      labels: labels,
    );
  }

  static List<double> _parseList(List<dynamic> values) {
    return values.map((dynamic value) => (value as num).toDouble()).toList(growable: false);
  }

  final int vectorLength;
  final double classifierThreshold;
  final List<double> mean;
  final List<double> std;
  final List<String> labels;

  bool get isConsistent => mean.length == vectorLength && std.length == vectorLength;
}
