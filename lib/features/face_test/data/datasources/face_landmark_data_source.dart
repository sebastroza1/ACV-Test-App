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
import '../../domain/entities/face_assessment.dart';
import '../models/feature_spec.dart';
import '../processors/face_preprocessor.dart';
import 'face_capture_data_source.dart';

class FaceLandmarkExtractionResult {
  const FaceLandmarkExtractionResult({
    required this.faceDetected,
    required this.landmarksAvailable,
    required this.vector,
    this.boundingBox,
    this.cropSize,
    this.focusScore = 0,
    this.blurPassed = false,
    this.landmarkCount = 0,
    this.vectorLengthValid = false,
    this.errorMessage,
    this.diagnostics = const <FaceCaptureDiagnostic>[],
  });

  final bool faceDetected;
  final bool landmarksAvailable;
  final List<double> vector;
  final RectMetrics? boundingBox;
  final SizeMetrics? cropSize;
  final double focusScore;
  final bool blurPassed;
  final int landmarkCount;
  final bool vectorLengthValid;
  final String? errorMessage;
  final List<FaceCaptureDiagnostic> diagnostics;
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
    final Stopwatch stopwatch = Stopwatch()..start();
    final List<FaceCaptureDiagnostic> diagnostics = <FaceCaptureDiagnostic>[];
    void addDiagnostic({
      required String stage,
      required bool success,
      required String message,
      required Map<String, Object?> extraData,
    }) {
      final FaceCaptureDiagnostic diagnostic = FaceCaptureDiagnostic(
        stage: stage,
        success: success,
        message: message,
        expressionType: FaceGestureType.neutral,
        captureIndex: 0,
        elapsedMs: stopwatch.elapsedMilliseconds,
        extraData: extraData,
      );
      diagnostics.add(diagnostic);
      debugPrint('[face_trace][$stage] success=$success message=$message extra=$extraData');
    }

    if (!frame.hasImageData) {
      addDiagnostic(
        stage: 'decode_failed',
        success: false,
        message: 'bytes vacíos',
        extraData: <String, Object?>{},
      );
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
      addDiagnostic(
        stage: 'decode_failed',
        success: false,
        message: 'Error de preprocesamiento de imagen',
        extraData: <String, Object?>{},
      );
      return const Failure<FaceLandmarkExtractionResult>(
        AppError(message: 'Error de preprocesamiento de imagen', code: 'face_preprocess_failed'),
      );
    }
    final img.Image oriented = _preprocessor.normalizeOrientation(decoded);
    addDiagnostic(
      stage: 'decode_success',
      success: true,
      message: 'Imagen decodificada y orientada',
      extraData: <String, Object?>{'width': oriented.width, 'height': oriented.height, 'rotationDegrees': frame.rotationDegrees},
    );

    File? tempFile;
    try {
      tempFile = File('${Directory.systemTemp.path}/face_full_${DateTime.now().microsecondsSinceEpoch}.jpg');
      await tempFile.writeAsBytes(_preprocessor.encodeJpg(oriented), flush: true);
      final InputImage fullInput = InputImage.fromFilePath(tempFile.path);
      final List<Face> faces = await _faceDetector.processImage(fullInput);
      if (faces.isEmpty) {
        debugPrint('[face_landmark] no_face_detected');
        addDiagnostic(
          stage: 'no_face_in_still',
          success: false,
          message: 'No se detectó rostro en still',
          extraData: <String, Object?>{},
        );
        return Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(
            faceDetected: false,
            landmarksAvailable: false,
            vector: const <double>[],
            errorMessage: 'No se detectó rostro en la imagen capturada',
            diagnostics: diagnostics,
          ),
        );
      }

      final Face largestFace = faces.reduce((Face a, Face b) {
        final double areaA = a.boundingBox.width * a.boundingBox.height;
        final double areaB = b.boundingBox.width * b.boundingBox.height;
        return areaA >= areaB ? a : b;
      });

      addDiagnostic(
        stage: 'face_detected_still',
        success: true,
        message: 'Rostro detectado',
        extraData: <String, Object?>{
          'left': largestFace.boundingBox.left,
          'top': largestFace.boundingBox.top,
          'width': largestFace.boundingBox.width,
          'height': largestFace.boundingBox.height,
        },
      );

      final img.Image? cropped = _preprocessor.cropSquareWithPadding(
        oriented,
        x: largestFace.boundingBox.left.floor(),
        y: largestFace.boundingBox.top.floor(),
        width: largestFace.boundingBox.width.floor(),
        height: largestFace.boundingBox.height.floor(),
        padRatio: _config.faceCropPaddingRatio,
      );

      if (cropped == null) {
        debugPrint('[face_landmark] bad_crop');
        addDiagnostic(
          stage: 'crop_failed',
          success: false,
          message: 'No se pudo recortar el rostro',
          extraData: <String, Object?>{},
        );
        return Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(
            faceDetected: true,
            landmarksAvailable: false,
            vector: const <double>[],
            errorMessage: 'No se pudo recortar el rostro',
            diagnostics: diagnostics,
          ),
        );
      }
      addDiagnostic(
        stage: 'crop_success',
        success: true,
        message: 'Recorte OK',
        extraData: <String, Object?>{'cropWidth': cropped.width, 'cropHeight': cropped.height},
      );

      final img.Image clahe = _preprocessor.applyClaheLike(cropped);
      addDiagnostic(
        stage: 'clahe_success',
        success: true,
        message: 'CLAHE-like aplicado',
        extraData: <String, Object?>{},
      );
      final img.Image resized = _preprocessor.resize(clahe, spec.imgSize);
      addDiagnostic(
        stage: 'resize_success',
        success: true,
        message: 'Resize aplicado',
        extraData: <String, Object?>{'imgSize': spec.imgSize},
      );
      final double focus = _preprocessor.focusScore(resized);
      addDiagnostic(
        stage: 'blur_score',
        success: true,
        message: 'Focus score calculado',
        extraData: <String, Object?>{'focusScore': focus, 'minFocus': _config.blurMinFocusScore},
      );
      if (focus < _config.blurMinFocusScore) {
        debugPrint('[face_landmark] blurry_frame focus=$focus');
        addDiagnostic(
          stage: 'blur_rejected',
          success: false,
          message: 'Imagen borrosa',
          extraData: <String, Object?>{'focusScore': focus},
        );
        return Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(
            faceDetected: true,
            landmarksAvailable: false,
            vector: const <double>[],
            cropSize: SizeMetrics(width: cropped.width, height: cropped.height),
            focusScore: focus,
            blurPassed: false,
            errorMessage: 'Imagen borrosa',
            diagnostics: diagnostics,
          ),
        );
      }

      final File meshFile = File('${Directory.systemTemp.path}/face_mesh_${DateTime.now().microsecondsSinceEpoch}.jpg');
      await meshFile.writeAsBytes(_preprocessor.encodeJpg(resized), flush: true);

      final InputImage meshInput = InputImage.fromFilePath(meshFile.path);
      addDiagnostic(
        stage: 'facemesh_started',
        success: true,
        message: 'FaceMesh iniciado',
        extraData: <String, Object?>{},
      );
      final List<FaceMesh> meshes = await _meshDetector.processImage(meshInput);
      await meshFile.delete();

      if (meshes.isEmpty) {
        debugPrint('[face_landmark] no_mesh');
        addDiagnostic(
          stage: 'facemesh_failed',
          success: false,
          message: 'Falló FaceMesh',
          extraData: <String, Object?>{},
        );
        return Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(
            faceDetected: true,
            landmarksAvailable: false,
            vector: const <double>[],
            cropSize: SizeMetrics(width: cropped.width, height: cropped.height),
            focusScore: focus,
            blurPassed: true,
            errorMessage: 'Falló FaceMesh',
            diagnostics: diagnostics,
          ),
        );
      }

      final List<FaceMeshPoint> points = meshes.first.points;
      if (points.length != _config.expectedLandmarkCount) {
        debugPrint('[face_landmark] invalid_landmark_count=${points.length}');
        addDiagnostic(
          stage: 'landmarks_invalid_count',
          success: false,
          message: 'Cantidad de landmarks inválida',
          extraData: <String, Object?>{'landmarkCount': points.length},
        );
        return Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(
            faceDetected: true,
            landmarksAvailable: false,
            vector: const <double>[],
            cropSize: SizeMetrics(width: cropped.width, height: cropped.height),
            focusScore: focus,
            blurPassed: true,
            landmarkCount: points.length,
            errorMessage: 'Cantidad de landmarks inválida',
            diagnostics: diagnostics,
          ),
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
        addDiagnostic(
          stage: 'vector_invalid_length',
          success: false,
          message: 'Vector inválido',
          extraData: <String, Object?>{'vectorLength': vector.length, 'expected': spec.vectorLength},
        );
        return const Failure<FaceLandmarkExtractionResult>(
          AppError(message: 'Dimensión de entrada inválida', code: 'face_invalid_input_dim'),
        );
      }

      addDiagnostic(
        stage: 'normalization_success',
        success: true,
        message: 'Vector 1404 listo',
        extraData: <String, Object?>{'vectorLength': vector.length},
      );
      return Success<FaceLandmarkExtractionResult>(
        FaceLandmarkExtractionResult(
          faceDetected: true,
          landmarksAvailable: true,
          vector: vector,
          boundingBox: RectMetrics(
            left: largestFace.boundingBox.left,
            top: largestFace.boundingBox.top,
            width: largestFace.boundingBox.width,
            height: largestFace.boundingBox.height,
          ),
          cropSize: SizeMetrics(width: cropped.width, height: cropped.height),
          focusScore: focus,
          blurPassed: true,
          landmarkCount: points.length,
          vectorLengthValid: true,
          diagnostics: diagnostics,
        ),
      );
    } catch (_) {
      addDiagnostic(
        stage: 'facemesh_failed',
        success: false,
        message: 'Error al extraer FaceMesh',
        extraData: <String, Object?>{},
      );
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
