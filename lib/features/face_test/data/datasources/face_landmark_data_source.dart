import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_face_mesh_detection/google_mlkit_face_mesh_detection.dart';
import 'package:image/image.dart' as img;

import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../../../core/utils/app_config.dart';
import '../models/feature_spec.dart';
import '../processors/face_preprocessor.dart';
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

  Future<void> dispose();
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

  @override
  Future<void> dispose() async {}
}

class MlKitFaceLandmarkDataSource implements FaceLandmarkDataSource {
  MlKitFaceLandmarkDataSource(this._config, this._preprocessor)
      : _faceDetector = FaceDetector(
          options: FaceDetectorOptions(
            performanceMode: FaceDetectorMode.fast,
            enableContours: false,
            enableLandmarks: false,
            enableClassification: false,
            minFaceSize: 0.12,
          ),
        ),
        _meshDetector = FaceMeshDetector(option: FaceMeshDetectorOptions.faceMesh);

  final FaceConfig _config;
  final FacePreprocessor _preprocessor;
  final FaceDetector _faceDetector;
  final FaceMeshDetector _meshDetector;

  FeatureSpec? _cachedSpec;

  @override
  Future<AppResult<FaceLandmarkExtractionResult>> extractLandmarks(FaceFrame frame) async {
    if (!frame.hasImageData) {
      return const Success<FaceLandmarkExtractionResult>(
        FaceLandmarkExtractionResult(faceDetected: false, landmarksAvailable: false, vector: <double>[]),
      );
    }

    final FeatureSpec spec;
    try {
      spec = await _loadFeatureSpec();
    } catch (_) {
      return const Failure<FaceLandmarkExtractionResult>(
        AppError(message: 'Feature spec inválido o no encontrado', code: 'face_feature_spec_invalid'),
      );
    }

    final img.Image? decoded = _preprocessor.decodeImage(frame.bytes);
    if (decoded == null) {
      return const Failure<FaceLandmarkExtractionResult>(
        AppError(message: 'Error de preprocesamiento de imagen', code: 'face_preprocess_failed'),
      );
    }

    File? tempFile;
    try {
      tempFile = File('${Directory.systemTemp.path}/face_full_${DateTime.now().microsecondsSinceEpoch}.jpg');
      await tempFile.writeAsBytes(_preprocessor.encodeJpg(decoded), flush: true);
      final InputImage fullInput = InputImage.fromFilePath(tempFile.path);
      final List<Face> faces = await _faceDetector.processImage(fullInput);
      if (faces.isEmpty) {
        debugPrint('[face_landmark] no_face_detected');
        return const Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(faceDetected: false, landmarksAvailable: false, vector: <double>[]),
        );
      }

      final Face largestFace = faces.reduce((Face a, Face b) {
        final double areaA = a.boundingBox.width * a.boundingBox.height;
        final double areaB = b.boundingBox.width * b.boundingBox.height;
        return areaA >= areaB ? a : b;
      });

      final img.Image? cropped = _preprocessor.cropSquareWithPadding(
        decoded,
        x: largestFace.boundingBox.left.floor(),
        y: largestFace.boundingBox.top.floor(),
        width: largestFace.boundingBox.width.floor(),
        height: largestFace.boundingBox.height.floor(),
        padRatio: 0.40,
      );

      if (cropped == null) {
        debugPrint('[face_landmark] bad_crop');
        return const Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(faceDetected: true, landmarksAvailable: false, vector: <double>[]),
        );
      }

      final img.Image clahe = _preprocessor.applyClaheLike(cropped);
      final img.Image resized = _preprocessor.resize(clahe, spec.imgSize);
      final double focus = _preprocessor.focusScore(resized);
      if (focus < 6.5) {
        debugPrint('[face_landmark] blurry_frame focus=$focus');
        return const Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(faceDetected: true, landmarksAvailable: false, vector: <double>[]),
        );
      }

      final File meshFile = File('${Directory.systemTemp.path}/face_mesh_${DateTime.now().microsecondsSinceEpoch}.jpg');
      await meshFile.writeAsBytes(_preprocessor.encodeJpg(resized), flush: true);

      final InputImage meshInput = InputImage.fromFilePath(meshFile.path);
      final List<FaceMesh> meshes = await _meshDetector.processImage(meshInput);
      await meshFile.delete();

      if (meshes.isEmpty) {
        debugPrint('[face_landmark] no_mesh');
        return const Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(faceDetected: true, landmarksAvailable: false, vector: <double>[]),
        );
      }

      final List<FaceMeshPoint> points = meshes.first.points;
      if (points.length != _config.expectedLandmarkCount) {
        debugPrint('[face_landmark] invalid_landmark_count=${points.length}');
        return const Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(faceDetected: true, landmarksAvailable: false, vector: <double>[]),
        );
      }

      final double size = spec.imgSize.toDouble();
      final List<double> vector = points
          .expand((FaceMeshPoint point) => <double>[
                _normalizeMaybePixel(point.x.toDouble(), size),
                _normalizeMaybePixel(point.y.toDouble(), size),
                _normalizeDepth(point.z.toDouble(), size),
              ])
          .toList(growable: false);

      if (vector.length != spec.vectorLength) {
        return const Failure<FaceLandmarkExtractionResult>(
          AppError(message: 'Dimensión de entrada inválida', code: 'face_invalid_input_dim'),
        );
      }

      return Success<FaceLandmarkExtractionResult>(
        FaceLandmarkExtractionResult(faceDetected: true, landmarksAvailable: true, vector: vector),
      );
    } catch (_) {
      return const Failure<FaceLandmarkExtractionResult>(
        AppError(message: 'Error al extraer FaceMesh', code: 'face_mesh_failed'),
      );
    } finally {
      if (tempFile != null && await tempFile.exists()) {
        await tempFile.delete();
      }
    }
  }

  Future<FeatureSpec> _loadFeatureSpec() async {
    if (_cachedSpec != null) {
      return _cachedSpec!;
    }
    final String rawSpec = await rootBundle.loadString(_config.featureSpecAssetPath);
    final FeatureSpec spec = FeatureSpec.fromJson(json.decode(rawSpec) as Map<String, dynamic>);
    if (!spec.isConsistent) {
      throw const FormatException('feature spec inconsistent');
    }
    _cachedSpec = spec;
    return spec;
  }

  @override
  Future<void> dispose() async {
    await _faceDetector.close();
    await _meshDetector.close();
  }

  double _normalizeMaybePixel(double value, double size) {
    // train_model.py usa coordenadas normalizadas [0..1] de MediaPipe.
    // ML Kit puede entregar píxeles o normalizado según plataforma/plugin.
    if (value.abs() <= 1.5) {
      return value;
    }
    return value / size;
  }

  double _normalizeDepth(double value, double size) {
    // Para z, preservamos escala ya-normalizada cuando corresponde.
    if (value.abs() <= 1.5) {
      return value;
    }
    return value / size;
  }
}
