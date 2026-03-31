class AppConfig {
  const AppConfig({
    required this.useMocks,
    required this.speech,
    required this.face,
    required this.arm,
    required this.score,
  });

  factory AppConfig.fromJson(Map<String, dynamic> json) {
    return AppConfig(
      useMocks: json['useMocks'] as bool? ?? true,
      speech: SpeechConfig.fromJson(
        json['speech'] as Map<String, dynamic>? ?? <String, dynamic>{},
      ),
      face: FaceConfig.fromJson(
        json['face'] as Map<String, dynamic>? ?? <String, dynamic>{},
      ),
      arm: ArmConfig.fromJson(
        json['arm'] as Map<String, dynamic>? ?? <String, dynamic>{},
      ),
      score: ScoreConfig.fromJson(
        json['score'] as Map<String, dynamic>? ?? <String, dynamic>{},
      ),
    );
  }

  final bool useMocks;
  final SpeechConfig speech;
  final FaceConfig face;
  final ArmConfig arm;
  final ScoreConfig score;
}

class SpeechConfig {
  const SpeechConfig({
    required this.pauseThresholdMs,
    required this.expectedDurationSeconds,
    required this.maxErrorRate,
    required this.phraseLocalizationKey,
  });

  factory SpeechConfig.fromJson(Map<String, dynamic> json) => SpeechConfig(
        pauseThresholdMs: json['pauseThresholdMs'] as int? ?? 900,
        expectedDurationSeconds: json['expectedDurationSeconds'] as int? ?? 10,
        maxErrorRate: (json['maxErrorRate'] as num? ?? 0.45).toDouble(),
        phraseLocalizationKey:
            json['phraseLocalizationKey'] as String? ?? 'speech_expected_phrase',
      );

  final int pauseThresholdMs;
  final int expectedDurationSeconds;
  final double maxErrorRate;
  final String phraseLocalizationKey;
}

class FaceConfig {
  const FaceConfig({
    required this.classifierThreshold,
    required this.minConfidence,
    required this.modelAssetPath,
    required this.labelsAssetPath,
    required this.featureSpecAssetPath,
    required this.expectedLandmarkCount,
    required this.expectedVectorLength,
    required this.runInBackgroundIsolate,
    required this.blurMinFocusScore,
    required this.faceCropPaddingRatio,
  });

  factory FaceConfig.fromJson(Map<String, dynamic> json) => FaceConfig(
        classifierThreshold:
            (json['classifierThreshold'] as num? ?? 0.5).toDouble(),
        minConfidence: (json['minConfidence'] as num? ?? 0.55).toDouble(),
        modelAssetPath: json['modelAssetPath'] as String? ??
            'assets/models/palsy_facemesh_mlp_float32.tflite',
        labelsAssetPath:
            json['labelsAssetPath'] as String? ?? 'assets/models/labels.txt',
        featureSpecAssetPath: json['featureSpecAssetPath'] as String? ??
            'assets/models/feature_spec.json',
        expectedLandmarkCount: json['expectedLandmarkCount'] as int? ?? 468,
        expectedVectorLength: json['expectedVectorLength'] as int? ?? 1404,
        runInBackgroundIsolate:
            json['runInBackgroundIsolate'] as bool? ?? true,
        blurMinFocusScore: (json['blurMinFocusScore'] as num? ?? 6.5).toDouble(),
        faceCropPaddingRatio: (json['faceCropPaddingRatio'] as num? ?? 0.40).toDouble(),
      );

  final double classifierThreshold;
  final double minConfidence;
  final String modelAssetPath;
  final String labelsAssetPath;
  final String featureSpecAssetPath;
  final int expectedLandmarkCount;
  final int expectedVectorLength;
  final bool runInBackgroundIsolate;
  final double blurMinFocusScore;
  final double faceCropPaddingRatio;
}

class ArmConfig {
  const ArmConfig({
    required this.windowSeconds,
    required this.maxStartDelayMs,
    required this.maxVariance,
  });

  factory ArmConfig.fromJson(Map<String, dynamic> json) => ArmConfig(
        windowSeconds: json['windowSeconds'] as int? ?? 10,
        maxStartDelayMs: json['maxStartDelayMs'] as int? ?? 2000,
        maxVariance: (json['maxVariance'] as num? ?? 3.5).toDouble(),
      );

  final int windowSeconds;
  final int maxStartDelayMs;
  final double maxVariance;
}

class ScoreConfig {
  const ScoreConfig({
    required this.speechWeight,
    required this.faceWeight,
    required this.armWeight,
    required this.mediumThreshold,
    required this.highThreshold,
  });

  factory ScoreConfig.fromJson(Map<String, dynamic> json) => ScoreConfig(
        speechWeight: (json['speechWeight'] as num? ?? 0.5).toDouble(),
        faceWeight: (json['faceWeight'] as num? ?? 0.3).toDouble(),
        armWeight: (json['armWeight'] as num? ?? 0.2).toDouble(),
        mediumThreshold: (json['mediumThreshold'] as num? ?? 40).toDouble(),
        highThreshold: (json['highThreshold'] as num? ?? 70).toDouble(),
      );

  final double speechWeight;
  final double faceWeight;
  final double armWeight;
  final double mediumThreshold;
  final double highThreshold;
}
