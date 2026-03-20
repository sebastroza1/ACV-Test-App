class FeatureSpec {
  const FeatureSpec({
    required this.vectorLength,
    required this.classifierThreshold,
    required this.mean,
    required this.std,
  });

  factory FeatureSpec.fromJson(Map<String, dynamic> json) => FeatureSpec(
        vectorLength: json['vectorLength'] as int,
        classifierThreshold: (json['classifierThreshold'] as num).toDouble(),
        mean: (json['mean'] as List<dynamic>).map((dynamic value) => (value as num).toDouble()).toList(),
        std: (json['std'] as List<dynamic>).map((dynamic value) => (value as num).toDouble()).toList(),
      );

  final int vectorLength;
  final double classifierThreshold;
  final List<double> mean;
  final List<double> std;
}
