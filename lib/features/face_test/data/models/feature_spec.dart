class FeatureSpec {
  const FeatureSpec({
    required this.vectorLength,
    required this.classifierThreshold,
    required this.mean,
    required this.std,
  });

  factory FeatureSpec.fromJson(Map<String, dynamic> json) {
    final int resolvedVectorLength =
        (json['vectorLength'] ?? json['vector_length'] ?? 1404) as int;
    final List<double> meanValues = _parseList(
      json['mean'] as List<dynamic>? ?? List<dynamic>.filled(resolvedVectorLength, 0),
    );
    final List<double> stdValues = _parseList(
      json['std'] as List<dynamic>? ?? List<dynamic>.filled(resolvedVectorLength, 1),
    );

    return FeatureSpec(
      vectorLength: resolvedVectorLength,
      classifierThreshold: ((json['classifierThreshold'] ??
                  json['classifier_threshold'] ??
                  0.5) as num)
              .toDouble(),
      mean: meanValues,
      std: stdValues,
    );
  }

  static List<double> _parseList(List<dynamic> values) {
    return values
        .map((dynamic value) => (value as num).toDouble())
        .toList(growable: false);
  }

  final int vectorLength;
  final double classifierThreshold;
  final List<double> mean;
  final List<double> std;

  bool get isConsistent => mean.length == vectorLength && std.length == vectorLength;
}
