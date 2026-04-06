import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_face_mesh_detection/google_mlkit_face_mesh_detection.dart';
import 'package:image/image.dart' as img;

import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../../../core/utils/app_config.dart';
import '../models/feature_spec.dart';
import '../processors/face_feature_builder.dart';
import '../processors/face_preprocessor.dart';
import 'face_capture_data_source.dart';
import 'face_preview_context.dart';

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
  MlKitFaceLandmarkDataSource(this._config, this._preprocessor, this._featureBuilder, this._previewContext)
      : _faceDetector = FaceDetector(
          options: FaceDetectorOptions(
            performanceMode: FaceDetectorMode.fast,
            enableContours: false,
            enableLandmarks: false,
            enableClassification: false,
            minFaceSize: 0.12,
          ),
        ),
        _meshDetector = FaceMeshDetector(option: FaceMeshDetectorOptions.faceMesh) {
    debugPrint('[FACE_MODEL] face_mesh_initialized');
  }

  final FaceConfig _config;
  final FacePreprocessor _preprocessor;
  final FaceFeatureBuilder _featureBuilder;
  final FacePreviewContext _previewContext;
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
    } catch (error) {
      debugPrint('[FACE_ERROR] feature_spec_load_failed error=$error');
      return const Failure<FaceLandmarkExtractionResult>(
        AppError(message: 'Error cargando feature_spec.json', code: 'face_feature_spec_invalid'),
      );
    }

    final img.Image? decoded = _preprocessor.decodeImage(frame.bytes);
    if (decoded == null) {
      debugPrint('[FACE_ERROR] image_preprocessing_failed');
      return const Failure<FaceLandmarkExtractionResult>(
        AppError(message: 'Error de preprocesamiento de imagen', code: 'face_preprocess_failed'),
      );
    }

    await _exportDebugImage(frame.bytes);

    try {
      _FaceDetectionAttemptResult first = await _attemptExtract(decoded, spec, tag: 'base');
      if (!first.faceDetected) {
        debugPrint('[FACE_MESH] retrying_still_detection');
        final img.Image recovered = _buildRecoveryImage(decoded);
        first = await _attemptExtract(recovered, spec, tag: 'retry');
      }

      if (!first.faceDetected || !first.landmarksAvailable) {
        return Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(
            faceDetected: first.faceDetected,
            landmarksAvailable: first.landmarksAvailable,
            vector: const <double>[],
          ),
        );
      }

      final FeatureBuildOutput built = _featureBuilder.buildFeaturesDetailed(
        points: first.points!,
        expectedLength: spec.vectorLength,
        imageSize: spec.imgSize,
      );
      final List<double> vector = built.vector;

      if (vector.length != spec.vectorLength) {
        debugPrint('[FACE_ERROR] feature_build_failed got=${vector.length} expected=${spec.vectorLength}');
        return const Failure<FaceLandmarkExtractionResult>(
          AppError(message: 'Error construyendo features faciales', code: 'face_invalid_input_dim'),
        );
      }

      debugPrint('[FACE_MESH] landmarks_ok');
      built.blocks.forEach((String name, List<double> values) {
        debugPrint('[FACE_FEATURES] feature_block=$name length=${values.length} first=${values.take(3).toList()}');
      });
      debugPrint('[FACE_FEATURES] features_ready length=${vector.length} first=${vector.take(5).toList()}');
      await _exportDebugFeatureBlocks(built);

      return Success<FaceLandmarkExtractionResult>(
        FaceLandmarkExtractionResult(faceDetected: true, landmarksAvailable: true, vector: vector),
      );
    } on FaceFeatureBuilderException catch (error) {
      debugPrint('[FACE_ERROR] feature_builder_failed error=$error');
      return Failure<FaceLandmarkExtractionResult>(
        AppError(message: error.message, code: 'face_feature_builder_failed'),
      );
    } catch (error) {
      debugPrint('[FACE_ERROR] extract_landmarks_failed error=$error');
      return const Failure<FaceLandmarkExtractionResult>(
        AppError(message: 'Error al extraer landmarks faciales', code: 'face_mesh_failed'),
      );
    }
  }

  img.Image _buildRecoveryImage(img.Image source) {
    final Rect? normalizedRect = _previewContext.normalizedFaceRect;
    if (normalizedRect == null) {
      return source;
    }

    final int x = (normalizedRect.left * source.width).floor().clamp(0, source.width - 1);
    final int y = (normalizedRect.top * source.height).floor().clamp(0, source.height - 1);
    final int w = (normalizedRect.width * source.width).floor().clamp(1, source.width - x);
    final int h = (normalizedRect.height * source.height).floor().clamp(1, source.height - y);

    final img.Image? cropped = _preprocessor.cropSquareWithPadding(
      source,
      x: x,
      y: y,
      width: w,
      height: h,
      padRatio: 0.45,
    );
    return cropped ?? source;
  }



  Future<void> _exportDebugFeatureBlocks(FeatureBuildOutput built) async {
    try {
      final Directory outDir = Directory('/storage/emulated/0/Download');
      if (!await outDir.exists()) {
        return;
      }
      final File file = File('${outDir.path}/debug_features.json');
      final Map<String, dynamic> payload = <String, dynamic>{
        'timestamp': DateTime.now().toIso8601String(),
        'landmarks_raw': built.landmarksRaw,
        'landmarks_normalized': built.landmarksNormalized,
        'feature_blocks': built.blocks,
        'features_raw': built.vector,
      };
      await file.writeAsString(jsonEncode(payload), flush: true);
      debugPrint('[FACE_FEATURES] exported_feature_blocks path=${file.path}');
    } catch (error) {
      debugPrint('[FACE_ERROR] export_feature_blocks_failed error=$error');
    }
  }

  Future<void> _exportDebugImage(List<int> imageBytes) async {
    try {
      final Directory outDir = Directory('/storage/emulated/0/Download');
      if (!await outDir.exists()) {
        return;
      }
      final File file = File('${outDir.path}/debug_face_image.jpg');
      await file.writeAsBytes(imageBytes, flush: true);
      debugPrint('[FACE_FEATURES] exported_debug_image path=${file.path}');
    } catch (error) {
      debugPrint('[FACE_ERROR] export_debug_image_failed error=$error');
    }
  }

  Future<_FaceDetectionAttemptResult> _attemptExtract(
    img.Image decoded,
    FeatureSpec spec, {
    required String tag,
  }) async {
    File? fullFile;
    File? meshFile;
    try {
      fullFile = File('${Directory.systemTemp.path}/face_full_${DateTime.now().microsecondsSinceEpoch}_$tag.jpg');
      await fullFile.writeAsBytes(_preprocessor.encodeJpg(decoded), flush: true);
      final InputImage fullInput = InputImage.fromFilePath(fullFile.path);
      final List<Face> faces = await _faceDetector.processImage(fullInput);
      if (faces.isEmpty) {
        debugPrint('[FACE_ERROR] no_face_detected_in_still tag=$tag');
        return const _FaceDetectionAttemptResult(faceDetected: false, landmarksAvailable: false);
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
        return const _FaceDetectionAttemptResult(faceDetected: true, landmarksAvailable: false);
      }

      final img.Image resized = _preprocessor.resize(cropped, spec.imgSize);
      meshFile = File('${Directory.systemTemp.path}/face_mesh_${DateTime.now().microsecondsSinceEpoch}_$tag.jpg');
      await meshFile.writeAsBytes(_preprocessor.encodeJpg(resized), flush: true);

      final InputImage meshInput = InputImage.fromFilePath(meshFile.path);
      final List<FaceMesh> meshes = await _meshDetector.processImage(meshInput);
      if (meshes.isEmpty) {
        return const _FaceDetectionAttemptResult(faceDetected: true, landmarksAvailable: false);
      }

      final List<FaceMeshPoint> points = meshes.first.points;
      if (points.length != _config.expectedLandmarkCount) {
        return const _FaceDetectionAttemptResult(faceDetected: true, landmarksAvailable: false);
      }

      return _FaceDetectionAttemptResult(faceDetected: true, landmarksAvailable: true, points: points);
    } finally {
      if (meshFile != null && await meshFile.exists()) {
        await meshFile.delete();
      }
      if (fullFile != null && await fullFile.exists()) {
        await fullFile.delete();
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
    debugPrint('[FACE_MODEL] face_mesh_disposed');
  }
}

class _FaceDetectionAttemptResult {
  const _FaceDetectionAttemptResult({
    required this.faceDetected,
    required this.landmarksAvailable,
    this.points,
  });

  final bool faceDetected;
  final bool landmarksAvailable;
  final List<FaceMeshPoint>? points;
}
