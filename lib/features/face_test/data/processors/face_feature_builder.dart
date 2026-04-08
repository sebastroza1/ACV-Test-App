import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_mesh_detection/google_mlkit_face_mesh_detection.dart';

class FaceFeatureBuilderException implements Exception {
  const FaceFeatureBuilderException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FeatureBuildOutput {
  const FeatureBuildOutput({
    required this.vector,
    required this.blocks,
    required this.landmarksRaw,
    required this.landmarksNormalized,
  });

  final List<double> vector;
  final Map<String, List<double>> blocks;
  final List<List<double>> landmarksRaw;
  final List<List<double>> landmarksNormalized;
}

class FaceFeatureBuilder {
  const FaceFeatureBuilder();
  static const int _trainingImageSize = 256;
  static const int _expectedLandmarkCount468 = 468;
  static const int _expectedLandmarkCount478 = 478;
  static const int _leftEyeOuter = 33;
  static const int _leftEyeInner = 133;
  static const int _rightEyeInner = 362;
  static const int _rightEyeOuter = 263;
  static const int _leftMouth = 61;
  static const int _rightMouth = 291;
  static const int _upperLip = 13;
  static const int _lowerLip = 14;
  static const int _noseTip = 1;
  static const int _chin = 152;
  static const int _forehead = 10;
  static const int _leftBrowOuter = 70;
  static const int _rightBrowOuter = 300;
  static const int _leftCheek = 234;
  static const int _rightCheek = 454;
  static const int _leftEyeTop = 159;
  static const int _leftEyeBottom = 145;
  static const int _rightEyeTop = 386;
  static const int _rightEyeBottom = 374;
  static const int _leftBrowMid = 105;
  static const int _rightBrowMid = 334;
  static const int _leftMouthUp = 40;
  static const int _leftMouthDown = 91;
  static const int _rightMouthUp = 270;
  static const int _rightMouthDown = 321;
  static const int _noseLeft = 98;
  static const int _noseRight = 327;
  static const int _jawLeft = 172;
  static const int _jawRight = 397;
  static const double _epsilon = 1e-6;
  static const List<List<int>> _legacySymmetryPairs468 = <List<int>>[
    <int>[33, 263],
    <int>[133, 362],
    <int>[159, 386],
    <int>[145, 374],
    <int>[70, 300],
    <int>[63, 293],
    <int>[105, 334],
    <int>[66, 296],
    <int>[55, 285],
    <int>[46, 276],
    <int>[50, 280],
    <int>[52, 282],
    <int>[61, 291],
    <int>[40, 270],
    <int>[39, 269],
    <int>[37, 267],
    <int>[0, 17],
    <int>[13, 14],
    <int>[78, 308],
    <int>[95, 324],
    <int>[88, 318],
    <int>[178, 402],
    <int>[87, 317],
    <int>[84, 314],
    <int>[181, 405],
    <int>[146, 375],
    <int>[91, 321],
    <int>[181, 405],
    <int>[172, 397],
    <int>[136, 365],
    <int>[150, 379],
    <int>[149, 378],
  ];

  FeatureBuildOutput buildFeaturesDetailed({
    required List<FaceMeshPoint> points,
    required int expectedLength,
    required int imageSize,
  }) {
    if (points.length != _expectedLandmarkCount468 && points.length != _expectedLandmarkCount478) {
      throw FaceFeatureBuilderException(
        'Se esperaban $_expectedLandmarkCount468 o $_expectedLandmarkCount478 landmarks FaceMesh.',
      );
    }

    final List<List<double>> landmarksRaw = points
        .map((FaceMeshPoint p) => <double>[p.x.toDouble(), p.y.toDouble(), p.z.toDouble()])
        .toList(growable: false);
    _debugLogRaw(landmarksRaw);
    final bool use478 = points.length == _expectedLandmarkCount478;
    final List<_Vec3> normalized = use478 ? normalizeLandmarks478(points) : normalizeLandmarks468(points, imageSize);
    _debugLogNormalized(normalized);
    _validateNormalizedScale(normalized);
    final List<List<double>> landmarksNormalized =
        normalized.map((final _Vec3 p) => <double>[p.x, p.y, p.z]).toList(growable: false);

    if (expectedLength != 1001) {
      throw FaceFeatureBuilderException(
        'Longitud de features no soportada: $expectedLength (solo 1001 para pipeline training-compatible).',
      );
    }

    final List<double> blockLandmarksXY = <double>[];
    for (final _Vec3 p in normalized) {
      blockLandmarksXY
        ..add(p.x)
        ..add(p.y);
    }

    final List<double> blockGeometryCurrent = use478 ? symmetryFeatures478(normalized) : symmetryFeatures468(normalized);
    final Map<String, List<double>> referenceBlocks = symmetryFeaturesReferenceBlocks(normalized);

    final List<double> vector = <double>[
      ...blockLandmarksXY,
      ...blockGeometryCurrent,
    ];

    if (vector.length != expectedLength) {
      throw FaceFeatureBuilderException(
        'Longitud de features generada inválida: ${vector.length}, esperada: $expectedLength.',
      );
    }

    return FeatureBuildOutput(
      vector: vector,
      blocks: <String, List<double>>{
        'xy_flatten': blockLandmarksXY,
        'geometry_current': blockGeometryCurrent,
        ...referenceBlocks,
      },
      landmarksRaw: landmarksRaw,
      landmarksNormalized: landmarksNormalized,
    );
  }

  List<double> _normalizePoint(FaceMeshPoint p, int imageSize) {
    final _Vec3 n = _normalizedVec(p, imageSize);
    return <double>[n.x, n.y, n.z];
  }

  _Vec3 _normalizedVec(FaceMeshPoint p, int imageSize) {
    final double s = imageSize.toDouble();
    if (s <= 0) {
      throw const FaceFeatureBuilderException('imageSize inválido para normalización');
    }
    final double x = (p.x.toDouble() / s) - 0.5;
    final double y = (p.y.toDouble() / s) - 0.5;
    final double z = p.z.toDouble() / s;
    return _Vec3(x, y, z);
  }

  _Vec3 _toVec(FaceMeshPoint p) => _Vec3(p.x.toDouble(), p.y.toDouble(), p.z.toDouble());

  double _distance2D(_Vec3 a, _Vec3 b) {
    final double dx = a.x - b.x;
    final double dy = a.y - b.y;
    return math.sqrt((dx * dx) + (dy * dy));
  }

  List<_Vec3> normalizeLandmarks478(List<FaceMeshPoint> points) {
    if (points.length != _expectedLandmarkCount478) {
      throw FaceFeatureBuilderException('Se esperaban $_expectedLandmarkCount478 landmarks FaceMesh.');
    }
    final List<_Vec3> raw = points.map(_toVec).toList(growable: false);
    final _Vec3 center = raw[_noseTip];
    final List<_Vec3> centered = raw
        .map((final _Vec3 p) => _Vec3(p.x - center.x, p.y - center.y, p.z - center.z))
        .toList(growable: false);
    final double scale = _distance2D(centered[_forehead], centered[_chin]) + _epsilon;
    return centered
        .map((final _Vec3 p) => _Vec3(p.x / scale, p.y / scale, p.z / scale))
        .toList(growable: false);
  }

  List<_Vec3> normalizeLandmarks468(List<FaceMeshPoint> points, int imageSize) {
    if (points.length != _expectedLandmarkCount468) {
      throw FaceFeatureBuilderException('Se esperaban $_expectedLandmarkCount468 landmarks FaceMesh.');
    }
    if (imageSize <= 0) {
      throw const FaceFeatureBuilderException('imageSize inválido para normalización 468');
    }
    if (imageSize != _trainingImageSize) {
      throw FaceFeatureBuilderException(
        'imageSize incompatible para 468: $imageSize (esperado $_trainingImageSize).',
      );
    }
    final double s = imageSize.toDouble();
    final List<_Vec3> raw = points.map(_toVec).toList(growable: false);
    return raw
        .map(
          (final _Vec3 p) => _Vec3(
            (p.x / s) - 0.5,
            (p.y / s) - 0.5,
            p.z / s,
          ),
        )
        .toList(growable: false);
  }

  double safeRatio(double numerator, double denominator, {double eps = _epsilon}) {
    return numerator / (denominator + eps);
  }

  double safeAngleDeg(_Vec3 a, _Vec3 b) {
    final double angleRad = math.atan2((b.y - a.y), (b.x - a.x));
    return angleRad * (180 / math.pi);
  }

  List<double> symmetryFeatures478(List<_Vec3> normalized478) {
    if (normalized478.length != _expectedLandmarkCount478) {
      throw FaceFeatureBuilderException('Se esperaban $_expectedLandmarkCount478 landmarks normalizados.');
    }
    double dist(int a, int b) => _distance2D(normalized478[a], normalized478[b]);
    double x(int i) => normalized478[i].x;
    double y(int i) => normalized478[i].y;

    final double interocular = dist(_leftEyeOuter, _rightEyeOuter);
    final double mouthWidth = dist(_leftMouth, _rightMouth);
    final double faceHeight = dist(_forehead, _chin);
    final double browWidth = dist(_leftBrowOuter, _rightBrowOuter);
    final double cheekWidth = dist(_leftCheek, _rightCheek);
    final double jawWidth = dist(_jawLeft, _jawRight);
    final double noseWidth = dist(_noseLeft, _noseRight);

    final double leftEyeWidth = dist(_leftEyeOuter, _leftEyeInner);
    final double rightEyeWidth = dist(_rightEyeOuter, _rightEyeInner);
    final double leftEyeOpen = dist(_leftEyeTop, _leftEyeBottom);
    final double rightEyeOpen = dist(_rightEyeTop, _rightEyeBottom);

    final double leftMouthOpen = dist(_leftMouthUp, _leftMouthDown);
    final double rightMouthOpen = dist(_rightMouthUp, _rightMouthDown);
    final double mouthLineAngle = safeAngleDeg(normalized478[_leftMouth], normalized478[_rightMouth]);

    final double leftMouthToNose = dist(_leftMouth, _noseTip);
    final double rightMouthToNose = dist(_rightMouth, _noseTip);

    final double leftBrowEye = dist(_leftBrowMid, _leftEyeTop);
    final double rightBrowEye = dist(_rightBrowMid, _rightEyeTop);

    final double leftCheekJaw = dist(_leftCheek, _jawLeft);
    final double rightCheekJaw = dist(_rightCheek, _jawRight);

    return <double>[
      interocular,
      mouthWidth,
      faceHeight,
      browWidth,
      cheekWidth,
      jawWidth,
      noseWidth,
      (y(_leftMouth) - y(_rightMouth)).abs(),
      (y(_leftEyeOuter) - y(_rightEyeOuter)).abs(),
      (y(_leftEyeInner) - y(_rightEyeInner)).abs(),
      (y(_leftBrowOuter) - y(_rightBrowOuter)).abs(),
      (y(_leftBrowMid) - y(_rightBrowMid)).abs(),
      (y(_leftCheek) - y(_rightCheek)).abs(),
      (x(_leftMouth).abs() - x(_rightMouth).abs()).abs(),
      (x(_leftEyeOuter).abs() - x(_rightEyeOuter).abs()).abs(),
      (x(_leftBrowOuter).abs() - x(_rightBrowOuter).abs()).abs(),
      (x(_leftCheek).abs() - x(_rightCheek).abs()).abs(),
      (x(_jawLeft).abs() - x(_jawRight).abs()).abs(),
      leftEyeWidth,
      rightEyeWidth,
      (leftEyeWidth - rightEyeWidth).abs(),
      leftEyeOpen,
      rightEyeOpen,
      (leftEyeOpen - rightEyeOpen).abs(),
      safeRatio(leftEyeOpen, leftEyeWidth),
      safeRatio(rightEyeOpen, rightEyeWidth),
      (safeRatio(leftEyeOpen, leftEyeWidth) - safeRatio(rightEyeOpen, rightEyeWidth)).abs(),
      leftMouthOpen,
      rightMouthOpen,
      (leftMouthOpen - rightMouthOpen).abs(),
      mouthLineAngle,
      y(_upperLip),
      y(_lowerLip),
      (y(_upperLip) - y(_lowerLip)).abs(),
      leftMouthToNose,
      rightMouthToNose,
      (leftMouthToNose - rightMouthToNose).abs(),
      safeRatio(leftMouthToNose, mouthWidth),
      safeRatio(rightMouthToNose, mouthWidth),
      leftBrowEye,
      rightBrowEye,
      (leftBrowEye - rightBrowEye).abs(),
      leftCheekJaw,
      rightCheekJaw,
      (leftCheekJaw - rightCheekJaw).abs(),
    ];
  }

  List<double> symmetryFeatures468(List<_Vec3> normalized468) {
    if (normalized468.length != _expectedLandmarkCount468) {
      throw FaceFeatureBuilderException('Se esperaban $_expectedLandmarkCount468 landmarks normalizados.');
    }
    final List<double> features = <double>[];
    for (final List<int> pair in _legacySymmetryPairs468) {
      final _Vec3 l = normalized468[pair.first];
      final _Vec3 r = normalized468[pair.last];
      features
        ..add(l.y - r.y)
        ..add(l.z - r.z);
    }
    final _Vec3 mouthLeft = normalized468[_leftMouth];
    final _Vec3 mouthRight = normalized468[_rightMouth];
    features.add(math.atan2(mouthRight.y - mouthLeft.y, mouthRight.x - mouthLeft.x));
    return features;
  }

  Map<String, List<double>> symmetryFeaturesReferenceBlocks(List<_Vec3> normalized) {
    final List<double> baseMeasures = <double>[];
    final List<double> verticalAsymmetry = <double>[];
    final List<double> horizontalAsymmetry = <double>[];
    final List<double> eyeLeftRight = <double>[];
    final List<double> mouthCommissures = <double>[];
    final List<double> noseMouth = <double>[];
    final List<double> browEye = <double>[];
    final List<double> cheekJaw = <double>[];

    double dist(int a, int b) => _distance2D(normalized[a], normalized[b]);
    double x(int i) => normalized[i].x;
    double y(int i) => normalized[i].y;

    final double interocular = dist(_leftEyeOuter, _rightEyeOuter);
    final double mouthWidth = dist(_leftMouth, _rightMouth);
    final double faceHeight = dist(_forehead, _chin);
    final double browWidth = dist(_leftBrowOuter, _rightBrowOuter);
    final double cheekWidth = dist(_leftCheek, _rightCheek);
    final double jawWidth = dist(_jawLeft, _jawRight);
    final double noseWidth = dist(_noseLeft, _noseRight);
    baseMeasures.addAll(<double>[interocular, mouthWidth, faceHeight, browWidth, cheekWidth, jawWidth, noseWidth]);

    verticalAsymmetry.addAll(<double>[
      (y(_leftMouth) - y(_rightMouth)).abs(),
      (y(_leftEyeOuter) - y(_rightEyeOuter)).abs(),
      (y(_leftEyeInner) - y(_rightEyeInner)).abs(),
      (y(_leftBrowOuter) - y(_rightBrowOuter)).abs(),
      (y(_leftBrowMid) - y(_rightBrowMid)).abs(),
      (y(_leftCheek) - y(_rightCheek)).abs(),
    ]);

    horizontalAsymmetry.addAll(<double>[
      (x(_leftMouth).abs() - x(_rightMouth).abs()).abs(),
      (x(_leftEyeOuter).abs() - x(_rightEyeOuter).abs()).abs(),
      (x(_leftBrowOuter).abs() - x(_rightBrowOuter).abs()).abs(),
      (x(_leftCheek).abs() - x(_rightCheek).abs()).abs(),
      (x(_jawLeft).abs() - x(_jawRight).abs()).abs(),
    ]);

    final double leftEyeWidth = dist(_leftEyeOuter, _leftEyeInner);
    final double rightEyeWidth = dist(_rightEyeOuter, _rightEyeInner);
    final double leftEyeOpen = dist(_leftEyeTop, _leftEyeBottom);
    final double rightEyeOpen = dist(_rightEyeTop, _rightEyeBottom);
    eyeLeftRight.addAll(<double>[
      leftEyeWidth,
      rightEyeWidth,
      (leftEyeWidth - rightEyeWidth).abs(),
      leftEyeOpen,
      rightEyeOpen,
      (leftEyeOpen - rightEyeOpen).abs(),
      safeRatio(leftEyeOpen, leftEyeWidth),
      safeRatio(rightEyeOpen, rightEyeWidth),
      (safeRatio(leftEyeOpen, leftEyeWidth) - safeRatio(rightEyeOpen, rightEyeWidth)).abs(),
    ]);

    final double leftMouthOpen = dist(_leftMouthUp, _leftMouthDown);
    final double rightMouthOpen = dist(_rightMouthUp, _rightMouthDown);
    final double mouthLineAngle = safeAngleDeg(normalized[_leftMouth], normalized[_rightMouth]);
    mouthCommissures.addAll(<double>[
      leftMouthOpen,
      rightMouthOpen,
      (leftMouthOpen - rightMouthOpen).abs(),
      mouthLineAngle,
      y(_upperLip),
      y(_lowerLip),
      (y(_upperLip) - y(_lowerLip)).abs(),
    ]);

    final double leftMouthToNose = dist(_leftMouth, _noseTip);
    final double rightMouthToNose = dist(_rightMouth, _noseTip);
    noseMouth.addAll(<double>[
      leftMouthToNose,
      rightMouthToNose,
      (leftMouthToNose - rightMouthToNose).abs(),
      safeRatio(leftMouthToNose, mouthWidth),
      safeRatio(rightMouthToNose, mouthWidth),
    ]);

    final double leftBrowEye = dist(_leftBrowMid, _leftEyeTop);
    final double rightBrowEye = dist(_rightBrowMid, _rightEyeTop);
    browEye.addAll(<double>[
      leftBrowEye,
      rightBrowEye,
      (leftBrowEye - rightBrowEye).abs(),
    ]);

    final double leftCheekJaw = dist(_leftCheek, _jawLeft);
    final double rightCheekJaw = dist(_rightCheek, _jawRight);
    cheekJaw.addAll(<double>[
      leftCheekJaw,
      rightCheekJaw,
      (leftCheekJaw - rightCheekJaw).abs(),
    ]);

    return <String, List<double>>{
      'reference_base_measures': baseMeasures,
      'reference_vertical_asymmetry': verticalAsymmetry,
      'reference_horizontal_asymmetry': horizontalAsymmetry,
      'reference_eye_left_right': eyeLeftRight,
      'reference_mouth_commissures': mouthCommissures,
      'reference_nose_mouth': noseMouth,
      'reference_brow_eye': browEye,
      'reference_cheek_jaw': cheekJaw,
    };
  }

  void _validateNormalizedScale(List<_Vec3> normalized) {
    double maxAbsXY = 0;
    for (final _Vec3 p in normalized) {
      final double absX = p.x.abs();
      final double absY = p.y.abs();
      if (absX > maxAbsXY) {
        maxAbsXY = absX;
      }
      if (absY > maxAbsXY) {
        maxAbsXY = absY;
      }
    }
    if (maxAbsXY > 2) {
      throw FaceFeatureBuilderException('feature_scale_invalid: max_abs_xy=$maxAbsXY');
    }
  }

  void _debugLogRaw(List<List<double>> raw) {
    if (!kDebugMode) {
      return;
    }
    final List<double> preview = <double>[];
    final int limit = raw.length < 5 ? raw.length : 5;
    for (int i = 0; i < limit; i++) {
      preview
        ..add(raw[i][0])
        ..add(raw[i][1]);
    }
    debugPrint('[FACE_DEBUG_RAW] first_10_xy=$preview');
  }

  void _debugLogNormalized(List<_Vec3> normalized) {
    if (!kDebugMode) {
      return;
    }
    final List<double> preview = <double>[];
    final int limit = normalized.length < 5 ? normalized.length : 5;
    for (int i = 0; i < limit; i++) {
      preview
        ..add(normalized[i].x)
        ..add(normalized[i].y);
    }
    debugPrint('[FACE_DEBUG_NORMALIZED] first_10_xy=$preview');
  }
}

class _Vec3 {
  const _Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;
}
