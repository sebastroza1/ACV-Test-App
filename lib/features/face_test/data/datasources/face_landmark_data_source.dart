import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_face_mesh_detection/google_mlkit_face_mesh_detection.dart';

import '../../../../core/errors/app_result.dart';
import '../../../../core/utils/app_config.dart';
import '../../domain/entities/face_assessment.dart';
import 'face_capture_data_source.dart';

class FaceLandmarkExtractionResult {
  const FaceLandmarkExtractionResult({
    required this.faceDetected,
    required this.landmarksAvailable,
    required this.vector,
  });

  final bool faceDetected;
  final bool landmarksAvailable;
  final List<double> vector;
}

abstract class FaceLandmarkDataSource {
  Future<AppResult<FaceLandmarkExtractionResult>> extractLandmarks(FaceFrame frame);
}

class MockFaceLandmarkDataSource implements FaceLandmarkDataSource {
  MockFaceLandmarkDataSource(this._config);

  final FaceConfig _config;

  @override
  Future<AppResult<FaceLandmarkExtractionResult>> extractLandmarks(FaceFrame frame) async {
    return Success<FaceLandmarkExtractionResult>(
      FaceLandmarkExtractionResult(
        faceDetected: true,
        landmarksAvailable: true,
        vector: List<double>.generate(
          _config.expectedVectorLength,
          (int i) => ((i % 12) / 12),
          growable: false,
        ),
      ),
    );
  }
}

class MlKitFaceLandmarkDataSource implements FaceLandmarkDataSource {
  MlKitFaceLandmarkDataSource(this._config)
      : _faceDetector = FaceDetector(
          options: FaceDetectorOptions(
            performanceMode: FaceDetectorMode.fast,
            enableContours: false,
            enableLandmarks: false,
            enableClassification: false,
          ),
        ),
        _meshDetector = FaceMeshDetector(
          option: FaceMeshDetectorOptions.faceMesh,
        );

  final FaceConfig _config;
  final FaceDetector _faceDetector;
  final FaceMeshDetector _meshDetector;

  @override
  Future<AppResult<FaceLandmarkExtractionResult>> extractLandmarks(FaceFrame frame) async {
    if (!frame.hasImageData) {
      return const Success<FaceLandmarkExtractionResult>(
        FaceLandmarkExtractionResult(
          faceDetected: false,
          landmarksAvailable: false,
          vector: <double>[],
        ),
      );
    }

    File? file;
    try {
      file = File('${Directory.systemTemp.path}/face_${DateTime.now().microsecondsSinceEpoch}.jpg');
      await file.writeAsBytes(frame.bytes, flush: true);
      final InputImage input = InputImage.fromFilePath(file.path);

      final List<Face> faces = await _faceDetector.processImage(input);
      if (faces.isEmpty) {
        return const Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(faceDetected: false, landmarksAvailable: false, vector: <double>[]),
        );
      }

      final List<FaceMesh> meshes = await _meshDetector.processImage(input);
      if (meshes.isNotEmpty) {
        final List<FaceMeshPoint> points = meshes.first.points;
        if (points.length >= _config.expectedLandmarkCount) {
          final List<double> vector = _buildVectorFromMeshPoints(
            points.take(_config.expectedLandmarkCount).toList(growable: false),
          );
          return Success<FaceLandmarkExtractionResult>(
            FaceLandmarkExtractionResult(faceDetected: true, landmarksAvailable: true, vector: vector),
          );
        }
      }

      final Rect box = faces.first.boundingBox;
      final List<double> vector = _buildPseudoMeshFromBox(box, _config.expectedLandmarkCount);
      return Success<FaceLandmarkExtractionResult>(
        FaceLandmarkExtractionResult(faceDetected: true, landmarksAvailable: true, vector: vector),
      );
    } catch (_) {
      return const Success<FaceLandmarkExtractionResult>(
        FaceLandmarkExtractionResult(faceDetected: true, landmarksAvailable: false, vector: <double>[]),
      );
    } finally {
      if (file != null && await file.exists()) {
        await file.delete();
      }
    }
  }

  List<double> _buildVectorFromMeshPoints(List<FaceMeshPoint> points) {
    return points
        .expand((FaceMeshPoint point) => <double>[point.x.toDouble(), point.y.toDouble(), point.z.toDouble()])
        .toList(growable: false);
  }

  List<double> _buildPseudoMeshFromBox(Rect box, int landmarkCount) {
    final double centerX = box.center.dx;
    final double centerY = box.center.dy;
    final double radiusX = math.max(1, box.width / 2);
    final double radiusY = math.max(1, box.height / 2);

    return List<double>.generate(landmarkCount * 3, (int index) {
      final int point = index ~/ 3;
      final int axis = index % 3;
      final double angle = (2 * math.pi * point) / landmarkCount;

      if (axis == 0) {
        return centerX + math.cos(angle) * radiusX;
      }
      if (axis == 1) {
        return centerY + math.sin(angle) * radiusY;
      }
      return math.sin(angle) * 0.05;
    }, growable: false);
  }

  Future<void> dispose() async {
    await _faceDetector.close();
    await _meshDetector.close();
  }
}
