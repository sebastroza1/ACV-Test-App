class FeatureSpec {
  const FeatureSpec({
    required this.vectorLength,
    required this.classifierThresholdMobile,
    required this.classifierThresholdTraining,
    required this.mean,
    required this.std,
    required this.labels,
    required this.imgSize,
    required this.layout,
    required this.landmarkCount,
    required this.refineLandmarks,
    required this.xyFlattenDim,
    required this.geometryDim,
  });

  factory FeatureSpec.fromJson(Map<String, dynamic> json) {
    final int resolvedVectorLength = (json['feature_dim'] ?? json['input_dim'] ?? json['vector_dim'] ?? 0) as int;
    final List<double> meanValues = _parseList(json['mean'] as List<dynamic>? ?? const <dynamic>[]);
    final List<double> stdValues = _parseList(json['std'] as List<dynamic>? ?? const <dynamic>[]);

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

    final Map<String, dynamic>? runtimeContract = json['runtime_contract'] as Map<String, dynamic>?;
    final Map<String, dynamic>? pipeline = json['pipeline'] as Map<String, dynamic>?;
    final Map<String, dynamic>? featureBlocks = json['feature_blocks'] as Map<String, dynamic>?;

    final int landmarkCount = (runtimeContract?['landmarks'] ?? pipeline?['landmark_count'] ?? 0) as int;
    final bool refineLandmarks = (runtimeContract?['refine_landmarks'] ?? json['refine_landmarks'] ?? false) as bool;
    final String layout = (runtimeContract?['layout'] ?? json['feature_layout'] ?? pipeline?['feature_layout'] ?? 'unknown').toString();

    return FeatureSpec(
      vectorLength: resolvedVectorLength,
      classifierThresholdMobile: (json['classifier_threshold_mobile'] as num? ?? double.nan).toDouble(),
      classifierThresholdTraining: (json['classifier_threshold_usual'] as num? ?? 0.23).toDouble(),
      mean: meanValues,
      std: stdValues,
      labels: labels,
      imgSize: (json['img_size'] as num? ?? 256).toInt(),
      layout: layout,
      landmarkCount: landmarkCount,
      refineLandmarks: refineLandmarks,
      xyFlattenDim: (featureBlocks?['xy_flatten'] as num? ?? 0).toInt(),
      geometryDim: (featureBlocks?['geometry'] as num? ?? 0).toInt(),
    );
  }

  static List<double> _parseList(List<dynamic> values) {
    return values.map((dynamic value) => (value as num).toDouble()).toList(growable: false);
  }

  final int vectorLength;
  final double classifierThresholdMobile;
  final double classifierThresholdTraining;
  final List<double> mean;
  final List<double> std;
  final List<String> labels;
  final int imgSize;
  final String layout;
  final int landmarkCount;
  final bool refineLandmarks;
  final int xyFlattenDim;
  final int geometryDim;

  bool get isConsistent =>
      vectorLength == 1001 &&
      mean.length == 1001 &&
      std.length == 1001 &&
      !classifierThresholdMobile.isNaN &&
      landmarkCount == 468 &&
      refineLandmarks == false &&
      layout == 'mobile468_936plus65' &&
      xyFlattenDim == 936 &&
      geometryDim == 65;

  double get resolvedThreshold => classifierThresholdTraining;
}
