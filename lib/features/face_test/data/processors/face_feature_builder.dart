import 'dart:math' as math;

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
  static const int _expectedLandmarkCount = 478;
  static const int _noseTipIndex = 1;
  static const int _foreheadIndex = 10;
  static const int _chinIndex = 152;
  static const double _epsilon = 1e-6;

  // 45 distancias geométricas usadas por el pipeline mobile compatible.
  static const List<List<int>> _distancePairs45 = <List<int>>[
    <int>[33, 263], <int>[133, 362], <int>[159, 386], <int>[145, 374], <int>[70, 300],
    <int>[63, 293], <int>[105, 334], <int>[66, 296], <int>[55, 285], <int>[46, 276],
    <int>[50, 280], <int>[52, 282], <int>[61, 291], <int>[40, 270], <int>[39, 269],
    <int>[37, 267], <int>[0, 17], <int>[13, 14], <int>[78, 308], <int>[95, 324],
    <int>[88, 318], <int>[178, 402], <int>[87, 317], <int>[84, 314], <int>[181, 405],
    <int>[146, 375], <int>[91, 321], <int>[172, 397], <int>[136, 365], <int>[150, 379],
    <int>[149, 378], <int>[127, 356], <int>[234, 454], <int>[58, 288], <int>[93, 323],
    <int>[132, 361], <int>[152, 10], <int>[2, 152], <int>[4, 94], <int>[5, 195],
    <int>[61, 13], <int>[291, 14], <int>[159, 145], <int>[386, 374], <int>[468, 473],
  ];

  FeatureBuildOutput buildFeaturesDetailed({
    required List<FaceMeshPoint> points,
    required int expectedLength,
    required int imageSize,
  }) {
    if (points.length != _expectedLandmarkCount) {
      throw FaceFeatureBuilderException('Se esperaban $_expectedLandmarkCount landmarks FaceMesh.');
    }

    final List<List<double>> landmarksRaw = points
        .map((FaceMeshPoint p) => <double>[p.x.toDouble(), p.y.toDouble(), p.z.toDouble()])
        .toList(growable: false);
    final List<List<double>> landmarksNormalized = points
        .map((FaceMeshPoint p) => _normalizePoint(p, imageSize))
        .toList(growable: false);

    if (expectedLength != 1001) {
      throw FaceFeatureBuilderException(
        'Longitud de features no soportada: $expectedLength (solo 1001 para pipeline training-compatible).',
      );
    }

    final List<_Vec3> normalized478 = normalizeLandmarks(points);

    final List<double> blockLandmarksXY = <double>[];
    for (final _Vec3 p in normalized478) {
      blockLandmarksXY
        ..add(p.x)
        ..add(p.y);
    }

    final List<double> blockGeometry45 = symmetryFeatures(normalized478);

    final List<double> vector = <double>[
      ...blockLandmarksXY,
      ...blockGeometry45,
    ];

    if (vector.length != expectedLength) {
      throw FaceFeatureBuilderException(
        'Longitud de features generada inválida: ${vector.length}, esperada: $expectedLength.',
      );
    }

    return FeatureBuildOutput(
      vector: vector,
      blocks: <String, List<double>>{
        'landmarks_xy_478': blockLandmarksXY,
        'geometry_45': blockGeometry45,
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

  _Vec3 _normalizedTrainingPoint(FaceMeshPoint point, List<FaceMeshPoint> allPoints) {
    final _Vec3 nose = _toVec(allPoints[_noseTipIndex]);
    final _Vec3 forehead = _toVec(allPoints[_foreheadIndex]);
    final _Vec3 chin = _toVec(allPoints[_chinIndex]);

    final double scale = _distance2D(forehead, chin);
    if (scale <= _epsilon) {
      throw const FaceFeatureBuilderException('Escala inválida FOREHEAD-CHIN para normalización.');
    }

    final _Vec3 current = _toVec(point);
    return _Vec3(
      (current.x - nose.x) / scale,
      (current.y - nose.y) / scale,
      (current.z - nose.z) / scale,
    );
  }

  _Vec3 _toVec(FaceMeshPoint p) => _Vec3(p.x.toDouble(), p.y.toDouble(), p.z.toDouble());

  double _distance2D(_Vec3 a, _Vec3 b) {
    final double dx = a.x - b.x;
    final double dy = a.y - b.y;
    return math.sqrt((dx * dx) + (dy * dy));
  }

  List<_Vec3> normalizeLandmarks(List<FaceMeshPoint> points) {
    if (points.length != _expectedLandmarkCount) {
      throw FaceFeatureBuilderException('Se esperaban $_expectedLandmarkCount landmarks FaceMesh.');
    }
    return points.map((FaceMeshPoint p) => _normalizedTrainingPoint(p, points)).toList(growable: false);
  }

  double safeRatio(double numerator, double denominator, {double eps = _epsilon}) {
    final double den = denominator.abs() < eps ? (denominator.isNegative ? -eps : eps) : denominator;
    return numerator / den;
  }

  double safeAngleDeg(_Vec3 a, _Vec3 b) {
    final double angleRad = math.atan2((b.y - a.y), (b.x - a.x));
    return angleRad * (180 / math.pi);
  }

  List<double> symmetryFeatures(List<_Vec3> normalized478) {
    if (normalized478.length != _expectedLandmarkCount) {
      throw FaceFeatureBuilderException('Se esperaban $_expectedLandmarkCount landmarks normalizados.');
    }
    final List<double> features = <double>[];
    for (final List<int> pair in _distancePairs45) {
      final _Vec3 a = normalized478[pair.first];
      final _Vec3 b = normalized478[pair.last];
      final double dx = a.x - b.x;
      final double dy = a.y - b.y;
      features.add(math.sqrt((dx * dx) + (dy * dy)));
    }
    return features;
  }
}

class _Vec3 {
  const _Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;
}
