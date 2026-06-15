import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../../domain/entities/face_assessment.dart';

class FacePoint {
  const FacePoint(this.x, this.y, [this.z = 0]);

  final double x;
  final double y;
  final double z;

  FacePoint operator +(FacePoint other) => FacePoint(x + other.x, y + other.y, z + other.z);
  FacePoint operator -(FacePoint other) => FacePoint(x - other.x, y - other.y, z - other.z);
  FacePoint operator /(double value) => FacePoint(x / value, y / value, z / value);
}

class FaceQualityResult {
  const FaceQualityResult({
    required this.isValid,
    required this.faceDetected,
    required this.hint,
  });

  final bool isValid;
  final bool faceDetected;
  final String hint;
}

class HybridFaceFrameResult {
  const HybridFaceFrameResult({
    required this.quality,
    this.measurement,
  });

  final FaceQualityResult quality;
  final HybridFaceMeasurement? measurement;
}

class HybridFaceAnalyzer {
  static const double geomWeight = 0.95;
  static const double repeatThreshold = 0.25;
  static const double suspiciousThreshold = 0.45;
  static const double positiveThreshold = 0.65;
  static const double centralGate = 0.45;
  static const double centralThreshold = 0.80;

  static const List<int> _mpToLm68 = <int>[
    127, 234, 93, 132, 58, 172, 136, 150, 152, 379, 365, 397, 288, 361, 323, 454, 356,
    70, 63, 105, 66, 107, 336, 296, 334, 293, 300, 168, 6, 197, 195, 98, 97, 2, 326, 327,
    33, 160, 158, 133, 153, 144, 362, 385, 387, 263, 373, 380,
    61, 185, 40, 13, 267, 409, 291, 375, 321, 14, 91, 146, 78, 191, 80, 81, 308, 311, 402, 178,
  ];

  static const List<(int, int)> _pairs = <(int, int)>[
    (0, 16), (1, 15), (2, 14), (3, 13), (4, 12), (5, 11), (6, 10), (7, 9),
    (17, 26), (18, 25), (19, 24), (20, 23), (21, 22), (31, 35), (32, 34),
    (36, 45), (37, 44), (38, 43), (39, 42), (40, 47), (41, 46),
    (48, 54), (49, 53), (50, 52), (55, 59), (56, 58), (60, 64), (61, 63), (65, 67),
  ];

  Interpreter? _stage1;
  Interpreter? _stage2;
  List<String> _stage1Columns = const <String>[];
  List<String> _stage2Columns = const <String>[];
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _stage1Columns = await _loadColumns(
      'models_mobile/stage1_asymmetry_feature_schema.json',
    );
    _stage2Columns = await _loadColumns(
      'models_mobile/stage2_central_feature_schema.json',
    );
    if (_stage1Columns.length != 237 || _stage2Columns.length != 237) {
      throw StateError(
        'Los schemas faciales deben contener exactamente 237 features.',
      );
    }
    try {
      final Interpreter stage1 = await Interpreter.fromAsset(
        'models_mobile/stage1_asymmetry_best.tflite',
      );
      if (stage1.getInputTensor(0).shape.last != 237) {
        stage1.close();
        throw StateError(
          'Stage 1 no acepta el vector esperado de 237 features.',
        );
      }
      _stage1 = stage1;
      debugPrint('[FACE_HYBRID] stage1_tflite_loaded=true');
    } catch (error) {
      _stage1 = null;
      debugPrint(
        '[FACE_HYBRID] stage1_tflite_unavailable '
        'fallback=geometry_only error=$error',
      );
    }
    try {
      final Interpreter stage2 = await Interpreter.fromAsset(
        'models_mobile/stage2_central_best.tflite',
      );
      if (stage2.getInputTensor(0).shape.last != 237) {
        stage2.close();
        throw StateError(
          'Stage 2 no acepta el vector esperado de 237 features.',
        );
      }
      _stage2 = stage2;
      debugPrint('[FACE_HYBRID] stage2_tflite_loaded=true');
    } catch (error) {
      _stage2 = null;
      debugPrint(
        '[FACE_HYBRID] stage2_tflite_unavailable '
        'fallback=no_central_model error=$error',
      );
    }
    _initialized = true;
  }

  Future<List<String>> _loadColumns(String path) async {
    final Map<String, dynamic> schema =
        jsonDecode(await rootBundle.loadString(path)) as Map<String, dynamic>;
    return (schema['feature_cols'] as List<dynamic>).cast<String>();
  }

  HybridFaceFrameResult analyze(List<FacePoint> landmarks) {
    if (landmarks.length < 468) {
      return const HybridFaceFrameResult(
        quality: FaceQualityResult(
          isValid: false,
          faceDetected: false,
          hint: 'Coloque su rostro dentro del óvalo',
        ),
      );
    }
    final FaceQualityResult quality = _checkQuality(landmarks);
    if (!quality.isValid) return HybridFaceFrameResult(quality: quality);

    final List<FacePoint> normalized = _normalize(
      _mpToLm68.map((int index) => landmarks[index]).toList(growable: false),
    );
    final Map<String, double> geometry = _geometry(normalized);
    final double geometricScore = _geometricScore(geometry);
    final Map<String, double> features = _modelFeatures(normalized);
    final double modelDroop = _stage1 == null
        ? geometricScore
        : _predict(_stage1!, _stage1Columns, features);
    final double modelCentral = _stage2 == null
        ? 0.0
        : _predict(_stage2!, _stage2Columns, features);

    double droopFinal = _clip(
      geomWeight * geometricScore + (1 - geomWeight) * modelDroop,
    );
    if (geometricScore < 0.25) {
      droopFinal = math.min(droopFinal, 0.38);
    } else if (geometricScore < 0.40) {
      droopFinal = math.min(droopFinal, 0.58);
    }
    final double centralFinal =
        _stage2 != null && droopFinal >= centralGate ? modelCentral : 0.0;

    final String side = geometry['mouth_vertical_diff']!.abs() < 0.045
        ? 'No claro'
        : geometry['mouth_vertical_diff']! > 0
            ? 'Izquierdo en imagen'
            : 'Derecho en imagen';

    return HybridFaceFrameResult(
      quality: const FaceQualityResult(
        isValid: true,
        faceDetected: true,
        hint: 'Capturando rostro correctamente',
      ),
      measurement: HybridFaceMeasurement(
        geometricScore: geometricScore,
        modelDroop: modelDroop,
        droopFinal: droopFinal,
        modelCentral: modelCentral,
        centralFinal: centralFinal,
        estimatedSide: side,
      ),
    );
  }

  static HybridFaceResult summarize(List<HybridFaceMeasurement> measurements) {
    if (measurements.isEmpty) {
      throw ArgumentError.value(measurements, 'measurements', 'No puede estar vacío.');
    }
    double average(double Function(HybridFaceMeasurement item) select) =>
        measurements.map(select).reduce((double a, double b) => a + b) /
        measurements.length;
    final double geometry = average((HybridFaceMeasurement item) => item.geometricScore);
    final double modelDroop = average((HybridFaceMeasurement item) => item.modelDroop);
    final double droop = average((HybridFaceMeasurement item) => item.droopFinal);
    final double modelCentral = average((HybridFaceMeasurement item) => item.modelCentral);
    final double central = droop >= centralGate ? modelCentral : 0;

    late final String result;
    late final String message;
    if (droop >= suspiciousThreshold && central >= centralThreshold) {
      result = 'SOSPECHA ALTA';
      message = 'Hallazgos compatibles con patrón central. No corresponde a diagnóstico médico.';
    } else if (droop < repeatThreshold) {
      result = 'FACE NEGATIVO';
      message = 'Sin asimetría facial significativa';
    } else if (droop < suspiciousThreshold) {
      result = 'REPETIR';
      message = 'Asimetría baja o captura no concluyente';
    } else if (droop < positiveThreshold) {
      result = 'FACE SOSPECHOSO';
      message = 'Asimetría facial detectada';
    } else {
      result = 'FACE POSITIVO';
      message = 'Asimetría facial alta detectada';
    }
    return HybridFaceResult(
      scoreGeometrico: geometry,
      modeloCaida: modelDroop,
      caidaFinal: droop,
      modeloCentral: modelCentral,
      centralFinal: central,
      ladoEstimado: measurements.last.estimatedSide,
      resultadoTexto: result,
      mensajeResultado: message,
    );
  }

  FaceQualityResult _checkQuality(List<FacePoint> p) {
    FacePoint mean(List<int> indexes) {
      FacePoint total = const FacePoint(0, 0, 0);
      for (final int index in indexes) {
        total = total + p[index];
      }
      return total / indexes.length.toDouble();
    }

    final FacePoint rightEye = mean(<int>[33, 133, 159, 145]);
    final FacePoint leftEye = mean(<int>[263, 362, 386, 374]);
    final FacePoint eyeVector = leftEye - rightEye;
    final double interocular = _distance(rightEye, leftEye);
    final double roll = math.atan2(eyeVector.y, eyeVector.x) * 180 / math.pi;
    final FacePoint nose = p[1];
    final FacePoint eyeCenter = (rightEye + leftEye) / 2;
    final double noseOffset = (nose.x - eyeCenter.x).abs() / (interocular + 1e-6);
    final double mouthWidth = _distance(p[61], p[291]) / (interocular + 1e-6);
    final double cheekZ = (p[234].z - p[454].z).abs() / (interocular + 1e-6);
    final double cheekLeft = _distance(nose, p[454]);
    final double cheekRight = _distance(nose, p[234]);
    final double cheekRatio = math.min(cheekLeft, cheekRight) / (math.max(cheekLeft, cheekRight) + 1e-6);

    final double minX = p.map((FacePoint e) => e.x).reduce(math.min);
    final double maxX = p.map((FacePoint e) => e.x).reduce(math.max);
    final double minY = p.map((FacePoint e) => e.y).reduce(math.min);
    final double maxY = p.map((FacePoint e) => e.y).reduce(math.max);
    final FacePoint center = FacePoint((minX + maxX) / 2, (minY + maxY) / 2);

    double ovalValue(FacePoint point) {
      return math.pow((point.x - 0.50) / 0.23, 2).toDouble() +
          math.pow((point.y - 0.47) / 0.36, 2).toDouble();
    }

    if (ovalValue(center) > 0.28 ||
        ovalValue(nose) > 0.92 ||
        ovalValue((p[61] + p[291]) / 2) > 0.92 ||
        ovalValue(leftEye) > 0.92 ||
        ovalValue(rightEye) > 0.92) {
      return const FaceQualityResult(isValid: false, faceDetected: true, hint: 'Coloque su rostro dentro del óvalo');
    }
    for (final int index in <int>[152, 10, 454, 234]) {
      if (ovalValue(p[index]) > 1.35) {
        return const FaceQualityResult(isValid: false, faceDetected: true, hint: 'Coloque su rostro dentro del óvalo');
      }
    }
    if (interocular < 0.105) {
      return const FaceQualityResult(isValid: false, faceDetected: true, hint: 'Acérquese un poco');
    }
    if (interocular > 0.43) {
      return const FaceQualityResult(isValid: false, faceDetected: true, hint: 'Aléjese un poco');
    }
    if (mouthWidth < 0.45) {
      return const FaceQualityResult(isValid: false, faceDetected: true, hint: 'Mantenga boca y ojos visibles');
    }
    if (roll.abs() > 16) {
      return const FaceQualityResult(isValid: false, faceDetected: true, hint: 'Enderece la cabeza');
    }
    if (noseOffset > 0.14 || cheekZ > 0.36 || cheekRatio < 0.68) {
      return const FaceQualityResult(isValid: false, faceDetected: true, hint: 'Mire de frente');
    }
    return const FaceQualityResult(isValid: true, faceDetected: true, hint: 'Capturando rostro correctamente');
  }

  List<FacePoint> _normalize(List<FacePoint> points) {
    FacePoint average(Iterable<FacePoint> values) {
      FacePoint total = const FacePoint(0, 0);
      int count = 0;
      for (final FacePoint value in values) {
        total = total + value;
        count++;
      }
      return total / count.toDouble();
    }

    final FacePoint rightEye = average(points.sublist(36, 42));
    final FacePoint leftEye = average(points.sublist(42, 48));
    final FacePoint center = (rightEye + leftEye) / 2;
    final FacePoint eyeVector = leftEye - rightEye;
    final double angle = -math.atan2(eyeVector.y, eyeVector.x);
    final double cosine = math.cos(angle);
    final double sine = math.sin(angle);
    final double scale = _distance(rightEye, leftEye) + 1e-6;
    return points.map((FacePoint point) {
      final FacePoint translated = point - center;
      return FacePoint(
        (translated.x * cosine - translated.y * sine) / scale,
        (translated.x * sine + translated.y * cosine) / scale,
      );
    }).toList(growable: false);
  }

  Map<String, double> _geometry(List<FacePoint> p) {
    double avgY(List<int> indexes) =>
        indexes.map((int i) => p[i].y).reduce((double a, double b) => a + b) / indexes.length;
    final FacePoint rightMouth = p[48];
    final FacePoint leftMouth = p[54];
    final double mouthDiff = leftMouth.y - rightMouth.y;
    final List<double> mirror = <double>[];
    final List<double> yDiff = <double>[];
    for (final (int, int) pair in _pairs) {
      mirror.add((p[pair.$1].x + p[pair.$2].x).abs());
      yDiff.add((p[pair.$1].y - p[pair.$2].y).abs());
    }
    double mean(Iterable<double> values) =>
        values.reduce((double a, double b) => a + b) / values.length;
    final double rightEyeAperture =
        ((p[37].y - p[41].y).abs() + (p[38].y - p[40].y).abs()) / 2;
    final double leftEyeAperture =
        ((p[43].y - p[47].y).abs() + (p[44].y - p[46].y).abs()) / 2;
    return <String, double>{
      'mouth_vertical_abs': mouthDiff.abs(),
      'mouth_vertical_diff': mouthDiff,
      'mouth_slope_abs': math.atan2(mouthDiff, leftMouth.x - rightMouth.x + 1e-6).abs(),
      'mouth_center_x_abs': ((rightMouth.x + leftMouth.x) / 2).abs(),
      'upper_lip_y_asym': (avgY(<int>[52, 53]) - avgY(<int>[49, 50])).abs(),
      'lower_lip_y_asym': (avgY(<int>[55, 56]) - avgY(<int>[58, 59])).abs(),
      'eye_aperture_diff': (leftEyeAperture - rightEyeAperture).abs(),
      'brow_height_diff': (avgY(<int>[22, 23, 24, 25, 26]) - avgY(<int>[17, 18, 19, 20, 21])).abs(),
      'nose_chin_axis_diff': (p[30].x - p[8].x).abs(),
      'mirror_mean': mean(mirror),
      'ydiff_mean': mean(yDiff),
      'mouth_mirror_mean': mean(mirror.sublist(21, 29)),
      'mouth_ydiff_mean': mean(yDiff.sublist(21, 29)),
    };
  }

  double _geometricScore(Map<String, double> f) {
    double component(String name, double low, double high) {
      final double value = f[name]!;
      if (value <= low) return 0;
      if (value >= high) return 1;
      return (value - low) / (high - low + 1e-6);
    }

    final double mouthVertical = component('mouth_vertical_abs', 0.055, 0.160);
    final double mouthSlope = component('mouth_slope_abs', 0.060, 0.180);
    final double mouthCenter = component('mouth_center_x_abs', 0.045, 0.140);
    double score = 0.22 * mouthVertical +
        0.16 * mouthSlope +
        0.12 * mouthCenter +
        0.07 * component('upper_lip_y_asym', 0.040, 0.120) +
        0.07 * component('lower_lip_y_asym', 0.040, 0.120) +
        0.07 * component('nose_chin_axis_diff', 0.045, 0.130) +
        0.06 * component('mouth_mirror_mean', 0.060, 0.160) +
        0.08 * component('mouth_ydiff_mean', 0.045, 0.135) +
        0.05 * component('eye_aperture_diff', 0.055, 0.140) +
        0.04 * component('brow_height_diff', 0.060, 0.160) +
        0.03 * component('mirror_mean', 0.060, 0.150) +
        0.03 * component('ydiff_mean', 0.045, 0.130);
    if (mouthVertical < 0.25 && mouthSlope < 0.25 && mouthCenter < 0.25) {
      score = math.min(score, 0.38);
    }
    return _clip(score);
  }

  Map<String, double> _modelFeatures(List<FacePoint> p) {
    final Map<String, double> features = <String, double>{};
    for (int i = 0; i < _pairs.length; i++) {
      final (int, int) pair = _pairs[i];
      final FacePoint left = p[pair.$1];
      final FacePoint right = p[pair.$2];
      final String prefix = 'lm68_pair_${i.toString().padLeft(2, '0')}';
      features['${prefix}_x_mirror_error'] = (left.x + right.x).abs();
      features['${prefix}_y_diff'] = (left.y - right.y).abs();
      features['${prefix}_euclidean'] =
          math.sqrt(math.pow(-left.x - right.x, 2) + math.pow(left.y - right.y, 2));
    }
    final FacePoint rightMouth = p[48];
    final FacePoint leftMouth = p[54];
    double avgY(List<int> indexes) =>
        indexes.map((int i) => p[i].y).reduce((double a, double b) => a + b) / indexes.length;
    final double rightEye =
        ((p[37].y - p[41].y).abs() + (p[38].y - p[40].y).abs()) / 2;
    final double leftEye =
        ((p[43].y - p[47].y).abs() + (p[44].y - p[46].y).abs()) / 2;
    features.addAll(<String, double>{
      'mouth_corner_vertical_diff': leftMouth.y - rightMouth.y,
      'mouth_corner_vertical_abs': (leftMouth.y - rightMouth.y).abs(),
      'mouth_slope': math.atan2(leftMouth.y - rightMouth.y, leftMouth.x - rightMouth.x + 1e-6),
      'mouth_width': _distance(rightMouth, leftMouth),
      'mouth_center_x': (rightMouth.x + leftMouth.x) / 2,
      'mouth_center_y': (rightMouth.y + leftMouth.y) / 2,
      'upper_lip_y_asym': (avgY(<int>[52, 53]) - avgY(<int>[49, 50])).abs(),
      'lower_lip_y_asym': (avgY(<int>[55, 56]) - avgY(<int>[58, 59])).abs(),
      'eye_aperture_diff_abs': (leftEye - rightEye).abs(),
      'eye_aperture_ratio': (leftEye + 1e-6) / (rightEye + 1e-6),
      'brow_height_diff_abs': (avgY(<int>[22, 23, 24, 25, 26]) - avgY(<int>[17, 18, 19, 20, 21])).abs(),
      'nose_tip_x_abs': p[30].x.abs(),
      'chin_x_abs': p[8].x.abs(),
      'nose_chin_axis_x_diff_abs': (p[30].x - p[8].x).abs(),
    });
    for (int i = 0; i < 68; i++) {
      final String prefix = 'lm68_${i.toString().padLeft(2, '0')}';
      features['${prefix}_x'] = p[i].x;
      features['${prefix}_y'] = p[i].y;
    }
    return features;
  }

  double _predict(Interpreter interpreter, List<String> columns, Map<String, double> features) {
    final List<double> vector = columns.map((String name) {
      final double? value = features[name];
      if (value == null) throw StateError('Feature facial faltante: $name');
      return value;
    }).toList(growable: false);
    final List<List<double>> output = <List<double>>[
      List<double>.filled(1, 0),
    ];
    interpreter.run(<List<double>>[vector], output);
    return _clip(output.first.first);
  }

  static double _distance(FacePoint a, FacePoint b) =>
      math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));

  static double _clip(double value) => value.clamp(0.0, 1.0).toDouble();

  void dispose() {
    _stage1?.close();
    _stage2?.close();
    _stage1 = null;
    _stage2 = null;
    _initialized = false;
  }
}
