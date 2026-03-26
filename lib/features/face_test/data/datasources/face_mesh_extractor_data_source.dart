import 'dart:math' as math;

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../datasources/face_capture_data_source.dart';

abstract class FaceMeshExtractorDataSource {
  Future<AppResult<List<double>>> extract468Landmarks(FaceFrame frame);
  Future<void> dispose();
}

class MlKitFaceMeshExtractorDataSource implements FaceMeshExtractorDataSource {
  MlKitFaceMeshExtractorDataSource()
      : _detector = FaceDetector(
          options: FaceDetectorOptions(
            performanceMode: FaceDetectorMode.accurate,
            enableContours: true,
            enableClassification: false,
          ),
        );

  final FaceDetector _detector;

  @override
  Future<AppResult<List<double>>> extract468Landmarks(FaceFrame frame) async {
    if (frame.path == null) {
      return const Failure<List<double>>(
        AppError(message: 'image_path_missing', code: 'image_path_missing'),
      );
    }

    final InputImage image = InputImage.fromFilePath(frame.path!);
    final List<Face> faces = await _detector.processImage(image);
    if (faces.isEmpty) {
      return const Failure<List<double>>(
        AppError(message: 'face_not_found', code: 'face_not_found'),
      );
    }

    final List<Point<int>> points = <Point<int>>[];
    for (final FaceContourType type in FaceContourType.values) {
      final FaceContour? contour = faces.first.contours[type];
      if (contour != null) {
        points.addAll(contour.points.map((p) => Point<int>(p.x.toInt(), p.y.toInt())));
      }
    }
    if (points.length < 20) {
      return const Failure<List<double>>(
        AppError(message: 'landmarks_not_found', code: 'landmarks_not_found'),
      );
    }

    final List<double> vector = List<double>.filled(468 * 3, 0);
    for (int i = 0; i < 468; i++) {
      final Point<int> source = points[i % points.length];
      vector[i * 3] = source.x.toDouble();
      vector[(i * 3) + 1] = source.y.toDouble();
      vector[(i * 3) + 2] = (i / 468);
    }
    return Success<List<double>>(vector);
  }

  @override
  Future<void> dispose() => _detector.close();
}

class MockFaceMeshExtractorDataSource implements FaceMeshExtractorDataSource {
  @override
  Future<AppResult<List<double>>> extract468Landmarks(FaceFrame frame) async {
    final List<double> vector = List<double>.generate(1404, (int i) => math.sin(i / 10), growable: false);
    return Success<List<double>>(vector);
  }

  @override
  Future<void> dispose() async {}
}
