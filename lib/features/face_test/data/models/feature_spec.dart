class FeatureSpec {
  const FeatureSpec({
    required this.vectorLength,
    required this.classifierThreshold,
    required this.mean,
    required this.std,
    required this.labels,
    required this.imgSize,
    required this.inferredLayout,
  });

  factory FeatureSpec.fromJson(Map<String, dynamic> json) {
    final int resolvedVectorLength =
        (json['feature_dim'] ?? json['input_dim'] ?? json['vectorLength'] ?? json['vector_length'] ?? 1404) as int;

    final List<double> meanValues = _parseList(
      json['mean'] as List<dynamic>? ?? List<dynamic>.filled(resolvedVectorLength, 0),
    );
    final List<double> stdValues = _parseList(
      json['std'] as List<dynamic>? ?? List<dynamic>.filled(resolvedVectorLength, 1),
    );

    final dynamic rawLabels = json['labels'];
    final List<String> labels = switch (rawLabels) {
      final List<dynamic> value => value.map((dynamic item) => item.toString()).toList(growable: false),
      final Map<String, dynamic> value => (value.entries.toList()
            ..sort((MapEntry<String, dynamic> a, MapEntry<String, dynamic> b) =>
                int.parse(a.key).compareTo(int.parse(b.key))))
          .map((MapEntry<String, dynamic> item) => item.value.toString())
          .toList(growable: false),
      _ => const <String>['normal', 'palsy'],
    };

    final num? mobileThreshold = json['classifier_threshold_mobile'] as num?;
    final num? genericThreshold = json['classifier_threshold'] as num?;
    final num? camelThreshold = json['classifierThreshold'] as num?;

    return FeatureSpec(
      vectorLength: resolvedVectorLength,
      classifierThreshold: (mobileThreshold ?? genericThreshold ?? camelThreshold ?? 0.5).toDouble(),
      mean: meanValues,
      std: stdValues,
      labels: labels,
      imgSize: (json['img_size'] as num? ?? 256).toInt(),
      inferredLayout: _inferLayout(
        vectorLength: resolvedVectorLength,
        mean: meanValues,
        std: stdValues,
      ),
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
  final int imgSize;
  final FeatureLayout inferredLayout;

  bool get isConsistent => mean.length == vectorLength && std.length == vectorLength;

  static FeatureLayout _inferLayout({
    required int vectorLength,
    required List<double> mean,
    required List<double> std,
  }) {
    if (vectorLength != 1001 || mean.length < 4 || std.length < 4) {
      return FeatureLayout.unknown;
    }
    final bool noseTipAnchoredXY =
        mean[2].abs() < 1e-9 && mean[3].abs() < 1e-9 && (std[2] - 1.0).abs() < 1e-9 && (std[3] - 1.0).abs() < 1e-9;
    if (noseTipAnchoredXY) {
      return FeatureLayout.symmetry478_956plus45;
    }
    return FeatureLayout.mobile468_936plus65;
  }
}

enum FeatureLayout {
  symmetry478_956plus45,
  mobile468_936plus65,
  unknown,
}
