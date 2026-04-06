import 'dart:math' as math;

import 'package:google_mlkit_face_mesh_detection/google_mlkit_face_mesh_detection.dart';

class FaceFeatureBuilderException implements Exception {
  const FaceFeatureBuilderException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FeatureBuildOutput {
  const FeatureBuildOutput({required this.vector, required this.blocks, required this.landmarksRaw});

  final List<double> vector;
  final Map<String, List<double>> blocks;
  final List<List<double>> landmarksRaw;
}

class FaceFeatureBuilder {
  const FaceFeatureBuilder();

  static const List<List<int>> _symmetryPairs = <List<int>>[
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
  }) {
    if (points.length != 468) {
      throw const FaceFeatureBuilderException('Se esperaban 468 landmarks FaceMesh.');
    }

    final List<List<double>> landmarksRaw = points
        .map((FaceMeshPoint p) => <double>[p.x.toDouble(), p.y.toDouble(), p.z.toDouble()])
        .toList(growable: false);

    if (expectedLength == 1404) {
      final List<double> vector = points
          .expand(
            (FaceMeshPoint p) => <double>[p.x.toDouble(), p.y.toDouble(), p.z.toDouble()],
          )
          .toList(growable: false);
      return FeatureBuildOutput(
        vector: vector,
        blocks: <String, List<double>>{
          'legacy_xyz': vector,
        },
        landmarksRaw: landmarksRaw,
      );
    }

    if (expectedLength != 1001) {
      throw FaceFeatureBuilderException(
        'Longitud de features no soportada: $expectedLength (solo 1001 o 1404).',
      );
    }

    final List<double> blockLandmarksXY = <double>[];
    for (final FaceMeshPoint point in points) {
      final _Vec3 p = _vec(point);
      blockLandmarksXY
        ..add(p.x)
        ..add(p.y);
    }

    final List<double> blockAsymmetry = <double>[];
    for (final List<int> pair in _symmetryPairs) {
      final _Vec3 left = _vec(points[pair.first]);
      final _Vec3 right = _vec(points[pair.last]);
      blockAsymmetry
        ..add((left.y - right.y).abs())
        ..add((left.z - right.z).abs());
    }

    final _Vec3 mouthLeft = _vec(points[61]);
    final _Vec3 mouthRight = _vec(points[291]);
    final List<double> blockMouthAngle = <double>[
      math.atan2(mouthRight.y - mouthLeft.y, mouthRight.x - mouthLeft.x),
    ];

    final List<double> vector = <double>[
      ...blockLandmarksXY,
      ...blockAsymmetry,
      ...blockMouthAngle,
    ];

    if (vector.length != expectedLength) {
      throw FaceFeatureBuilderException(
        'Longitud de features generada inválida: ${vector.length}, esperada: $expectedLength.',
      );
    }

    return FeatureBuildOutput(
      vector: vector,
      blocks: <String, List<double>>{
        'landmarks_xy': blockLandmarksXY,
        'symmetry_yz': blockAsymmetry,
        'mouth_angle': blockMouthAngle,
      },
      landmarksRaw: landmarksRaw,
    );
  }

  _Vec3 _vec(FaceMeshPoint p) => _Vec3(p.x.toDouble(), p.y.toDouble(), p.z.toDouble());
}

class _Vec3 {
  const _Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;
}
