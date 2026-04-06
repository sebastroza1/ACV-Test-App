import 'dart:math' as math;

import 'package:google_mlkit_face_mesh_detection/google_mlkit_face_mesh_detection.dart';

class FaceFeatureBuilderException implements Exception {
  const FaceFeatureBuilderException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FaceFeatureBuilder {
  const FaceFeatureBuilder();

  // Pares simétricos izquierda/derecha en FaceMesh para rasgos faciales.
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

  List<double> buildFeatures({
    required List<FaceMeshPoint> points,
    required int expectedLength,
  }) {
    if (points.length != 468) {
      throw const FaceFeatureBuilderException('Se esperaban 468 landmarks FaceMesh.');
    }

    if (expectedLength == 1404) {
      return points
          .expand(
            (FaceMeshPoint p) => <double>[p.x.toDouble(), p.y.toDouble(), p.z.toDouble()],
          )
          .toList(growable: false);
    }

    if (expectedLength != 1001) {
      throw FaceFeatureBuilderException(
        'Longitud de features no soportada: $expectedLength (solo 1001 o 1404).',
      );
    }

    final _Vec3 leftEye = _vec(points[33]);
    final _Vec3 rightEye = _vec(points[263]);
    final _Vec3 eyeCenter = _Vec3(
      (leftEye.x + rightEye.x) / 2,
      (leftEye.y + rightEye.y) / 2,
      (leftEye.z + rightEye.z) / 2,
    );
    final double eyeDistance = (leftEye - rightEye).norm;
    if (eyeDistance <= 1e-6) {
      throw const FaceFeatureBuilderException('Escala inválida: distancia entre ojos ~0.');
    }

    final List<double> features = <double>[];

    // 936 = 468 * 2: coordenadas x/y centradas y escaladas.
    for (final FaceMeshPoint point in points) {
      final _Vec3 p = (_vec(point) - eyeCenter) / eyeDistance;
      features
        ..add(p.x)
        ..add(p.y);
    }

    // 64 + 1 = 65 features geométricas de asimetría para llegar a 1001.
    for (final List<int> pair in _symmetryPairs) {
      final _Vec3 left = (_vec(points[pair.first]) - eyeCenter) / eyeDistance;
      final _Vec3 right = (_vec(points[pair.last]) - eyeCenter) / eyeDistance;
      features
        ..add((left.y - right.y).abs())
        ..add((left.z - right.z).abs());
    }

    final _Vec3 mouthLeft = (_vec(points[61]) - eyeCenter) / eyeDistance;
    final _Vec3 mouthRight = (_vec(points[291]) - eyeCenter) / eyeDistance;
    features.add(math.atan2(mouthRight.y - mouthLeft.y, mouthRight.x - mouthLeft.x));

    if (features.length != expectedLength) {
      throw FaceFeatureBuilderException(
        'Longitud de features generada inválida: ${features.length}, esperada: $expectedLength.',
      );
    }

    return features;
  }

  _Vec3 _vec(FaceMeshPoint p) => _Vec3(p.x.toDouble(), p.y.toDouble(), p.z.toDouble());
}

class _Vec3 {
  const _Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  _Vec3 operator -(_Vec3 other) => _Vec3(x - other.x, y - other.y, z - other.z);

  _Vec3 operator /(double value) => _Vec3(x / value, y / value, z / value);

  double get norm => math.sqrt(x * x + y * y + z * z);
}
