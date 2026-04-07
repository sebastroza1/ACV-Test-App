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

class TrainingCompatiblePipelineDebug {
  const TrainingCompatiblePipelineDebug({
    required this.landmarkProvider,
    required this.expectedLandmarkCount,
    required this.detectedLandmarkCountFirstPass,
    required this.detectedLandmarkCountSecondPass,
    required this.expectedVectorLength,
    required this.featureLength,
    required this.normalizedVectorMin,
    required this.normalizedVectorMax,
    required this.normalizedVectorMeanAbs,
    required this.nanCount,
    required this.infCount,
    this.mismatchReasonExact,
    required this.first20RawFeatures,
    required this.first20NormalizedFeatures,
    required this.outputScore,
    required this.thresholdUsed,
    required this.mismatchFlags,
  });

  final String landmarkProvider;
  final int expectedLandmarkCount;
  final int detectedLandmarkCountFirstPass;
  final int detectedLandmarkCountSecondPass;
  final int expectedVectorLength;
  final int featureLength;
  final double normalizedVectorMin;
  final double normalizedVectorMax;
  final double normalizedVectorMeanAbs;
  final int nanCount;
  final int infCount;
  final String? mismatchReasonExact;
  final List<double> first20RawFeatures;
  final List<double> first20NormalizedFeatures;
  final double? outputScore;
  final double thresholdUsed;
  final Map<String, bool> mismatchFlags;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'landmark_provider': landmarkProvider,
    'expected_landmark_count': expectedLandmarkCount,
    'detected_landmark_count_first_pass': detectedLandmarkCountFirstPass,
    'detected_landmark_count_second_pass': detectedLandmarkCountSecondPass,
    'actual_landmark_count': detectedLandmarkCountSecondPass,
    'expected_vector_length': expectedVectorLength,
    'actual_vector_length_before_validation': featureLength,
    'feature_length': featureLength,
    'normalized_vector_min': normalizedVectorMin,
    'normalized_vector_max': normalizedVectorMax,
    'normalized_vector_mean_abs': normalizedVectorMeanAbs,
    'nan_count': nanCount,
    'inf_count': infCount,
    'mismatch_reason_exact': mismatchReasonExact,
    'first_20_features_raw': first20RawFeatures,
    'first_20_features_normalized': first20NormalizedFeatures,
    'output_score': outputScore,
    'threshold_used': thresholdUsed,
    'mismatch_flags': mismatchFlags,
  };
}

abstract class FaceLandmarkDataSource {
  Future<AppResult<FaceLandmarkExtractionResult>> extractLandmarks(FaceFrame frame);

  Future<AppResult<TrainingCompatiblePipelineDebug>> compareTrainingCompatiblePipeline(FaceFrame frame);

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
  Future<AppResult<TrainingCompatiblePipelineDebug>> compareTrainingCompatiblePipeline(FaceFrame frame) async {
    return const Success<TrainingCompatiblePipelineDebug>(
      TrainingCompatiblePipelineDebug(
        landmarkProvider: 'mock_landmarks',
        expectedLandmarkCount: 468,
        detectedLandmarkCountFirstPass: 478,
        detectedLandmarkCountSecondPass: 478,
        expectedVectorLength: 1001,
        featureLength: 1001,
        normalizedVectorMin: 0,
        normalizedVectorMax: 0,
        normalizedVectorMeanAbs: 0,
        nanCount: 0,
        infCount: 0,
        mismatchReasonExact: null,
        first20RawFeatures: <double>[],
        first20NormalizedFeatures: <double>[],
        outputScore: null,
        thresholdUsed: 0.37,
        mismatchFlags: <String, bool>{'mock': false},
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
    debugPrint('[FACE_DIAG] landmark_provider=google_mlkit_face_mesh_detection option=faceMesh');
    debugPrint('[FACE_MODEL] face_mesh_initialized refine_landmarks=true(expected_training)');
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
    final AppResult<_PipelineArtifacts> pipeline = await _runTrainingCompatiblePipeline(frame);
    return pipeline.when(
      success: (_PipelineArtifacts value) {
        return Success<FaceLandmarkExtractionResult>(
          FaceLandmarkExtractionResult(
            faceDetected: value.faceDetected,
            landmarksAvailable: value.landmarksAvailable,
            vector: value.vector,
          ),
        );
      },
      failure: (AppError error) => Failure<FaceLandmarkExtractionResult>(error),
    );
  }

  @override
  Future<AppResult<TrainingCompatiblePipelineDebug>> compareTrainingCompatiblePipeline(FaceFrame frame) async {
    final AppResult<_PipelineArtifacts> result = await _runTrainingCompatiblePipeline(frame);
    return result.when(
      success: (_PipelineArtifacts value) {
        final int previewRaw = value.rawVector.length < 20 ? value.rawVector.length : 20;
        final int previewNorm = value.normalizedVector.length < 20 ? value.normalizedVector.length : 20;
        return Success<TrainingCompatiblePipelineDebug>(
          TrainingCompatiblePipelineDebug(
            landmarkProvider: 'google_mlkit_face_mesh_detection',
            expectedLandmarkCount: _config.expectedLandmarkCount,
            detectedLandmarkCountFirstPass: value.detectedLandmarkCountFirstPass,
            detectedLandmarkCountSecondPass: value.detectedLandmarkCountSecondPass,
            expectedVectorLength: value.expectedFeatureLength,
            featureLength: value.rawVector.length,
            normalizedVectorMin: value.normalizedVectorMin,
            normalizedVectorMax: value.normalizedVectorMax,
            normalizedVectorMeanAbs: value.normalizedVectorMeanAbs,
            nanCount: value.nanCount,
            infCount: value.infCount,
            mismatchReasonExact: value.mismatchReasonExact,
            first20RawFeatures: value.rawVector.take(previewRaw).toList(growable: false),
            first20NormalizedFeatures: value.normalizedVector.take(previewNorm).toList(growable: false),
            outputScore: null,
            thresholdUsed: value.thresholdUsed,
            mismatchFlags: <String, bool>{
              'landmark_count_first_pass_mismatch': value.detectedLandmarkCountFirstPass != _config.expectedLandmarkCount,
              'landmark_count_second_pass_mismatch': value.detectedLandmarkCountSecondPass != _config.expectedLandmarkCount,
              'feature_length_mismatch': value.rawVector.length != value.expectedFeatureLength,
              'nan_detected': value.nanCount > 0,
              'inf_detected': value.infCount > 0,
            },
          ),
        );
      },
      failure: (AppError error) => Failure<TrainingCompatiblePipelineDebug>(error),
    );
  }

  Future<AppResult<_PipelineArtifacts>> _runTrainingCompatiblePipeline(FaceFrame frame) async {
    if (!frame.hasImageData) {
      return const Success<_PipelineArtifacts>(
        _PipelineArtifacts(
          faceDetected: false,
          landmarksAvailable: false,
          vector: <double>[],
          rawVector: <double>[],
          normalizedVector: <double>[],
          detectedLandmarkCountFirstPass: 0,
          detectedLandmarkCountSecondPass: 0,
          expectedFeatureLength: 0,
          thresholdUsed: 0.37,
          normalizedVectorMin: 0,
          normalizedVectorMax: 0,
          normalizedVectorMeanAbs: 0,
          nanCount: 0,
          infCount: 0,
          mismatchReasonExact: 'frame_without_image_data',
        ),
      );
    }

    final FeatureSpec spec;
    try {
      spec = await _loadFeatureSpec();
    } catch (error) {
      debugPrint('[FACE_ERROR] feature_spec_load_failed error=$error');
      return const Failure<_PipelineArtifacts>(
        AppError(message: 'Error cargando feature_spec.json', code: 'face_feature_spec_invalid'),
      );
    }

    final img.Image? decoded = _preprocessor.decodeImage(frame.bytes);
    if (decoded == null) {
      debugPrint('[FACE_ERROR] image_preprocessing_failed');
      return const Failure<_PipelineArtifacts>(
        AppError(message: 'Error de preprocesamiento de imagen', code: 'face_preprocess_failed'),
      );
    }

    await _exportDebugImage(frame.bytes);

    try {
      final img.Image clahe = _preprocessor.applyClaheLike(decoded);
      final _FirstPassResult firstPass = await _firstPassLandmarks(clahe);
      debugPrint('[FACE_DIAG] expected_landmark_count=${_config.expectedLandmarkCount}');
      debugPrint('[FACE_DIAG] detected_landmark_count_first_pass=${firstPass.landmarkCount}');

      if (!firstPass.faceDetected) {
        return const Success<_PipelineArtifacts>(
          _PipelineArtifacts(
            faceDetected: false,
            landmarksAvailable: false,
            vector: <double>[],
            rawVector: <double>[],
            normalizedVector: <double>[],
            detectedLandmarkCountFirstPass: 0,
            detectedLandmarkCountSecondPass: 0,
            expectedFeatureLength: 1001,
            thresholdUsed: 0.37,
            normalizedVectorMin: 0,
            normalizedVectorMax: 0,
            normalizedVectorMeanAbs: 0,
            nanCount: 0,
            infCount: 0,
            mismatchReasonExact: 'no_face_detected_first_pass',
          ),
        );
      }

      if (!firstPass.landmarksAvailable || firstPass.points == null) {
        return Failure<_PipelineArtifacts>(
          AppError(
            message: 'No fue posible extraer landmarks en primera pasada (${firstPass.landmarkCount}).',
            code: 'face_pipeline_mismatch',
          ),
        );
      }

      final _CropWithMeta cropMeta = _cropByLandmarkBoxWithMargin(clahe, firstPass.points!, marginRatio: 0.20);
      if (cropMeta.image == null) {
        return const Failure<_PipelineArtifacts>(
          AppError(
            message: 'No fue posible recortar rostro por landmarks.',
            code: 'face_pipeline_mismatch',
          ),
        );
      }

      debugPrint('[FACE_DIAG] crop_size_before_resize=${cropMeta.width}x${cropMeta.height}');
      final img.Image resized = _preprocessor.resize(cropMeta.image!, spec.imgSize);
      debugPrint('[FACE_DIAG] resized_input_size=${resized.width}x${resized.height}');

      final _SecondPassResult secondPass = await _secondPassLandmarks(resized);
      debugPrint('[FACE_DIAG] detected_landmark_count_second_pass=${secondPass.landmarkCount}');
      debugPrint('[FACE_DIAG] actual_landmark_count=${secondPass.landmarkCount}');

      if (!secondPass.landmarksAvailable || secondPass.points == null) {
        return Failure<_PipelineArtifacts>(
          AppError(
            message: 'No fue posible extraer landmarks en segunda pasada (${secondPass.landmarkCount}).',
            code: 'face_pipeline_mismatch',
          ),
        );
      }

      if (secondPass.landmarkCount != _config.expectedLandmarkCount) {
        final String mismatchReason = secondPass.landmarkCount == 468 && _config.expectedLandmarkCount == 478
            ? 'landmark_provider_returns_468_expected_478_mlkit_facemesh_limit'
            : 'landmark_count_mismatch_runtime_vs_expected';
        debugPrint('[FACE_DIAG] mismatch_reason_exact=$mismatchReason');
        return Failure<_PipelineArtifacts>(
          AppError(
            message: 'Landmark count mismatch: got=${secondPass.landmarkCount} expected=${_config.expectedLandmarkCount}. reason=$mismatchReason',
            code: 'face_pipeline_mismatch',
          ),
        );
      }

      debugPrint('[FACE_DIAG] expected_vector_length=${spec.vectorLength}');
      final FeatureBuildOutput built = _featureBuilder.buildFeaturesDetailed(
        points: secondPass.points!,
        expectedLength: spec.vectorLength,
        imageSize: spec.imgSize,
      );
      final List<double> vector = built.vector;
      debugPrint('[FACE_DIAG] actual_vector_length_before_validation=${vector.length}');
      debugPrint('[FACE_DIAG] feature_vector_length=${vector.length}');

      if (vector.length != 1001 || vector.length != spec.vectorLength) {
        debugPrint('[FACE_DIAG] mismatch_reason_exact=feature_vector_length_mismatch');
        return Failure<_PipelineArtifacts>(
          AppError(
            message: 'Vector length mismatch: got=${vector.length} expected=${spec.vectorLength} (training expected=1001).',
            code: 'face_pipeline_mismatch',
          ),
        );
      }

      final List<double> normalized = _normalizeVector(vector, spec.mean, spec.std);
      final int nanCount = normalized.where((double v) => v.isNaN).length;
      final int infCount = normalized.where((double v) => v.isInfinite).length;
      final _VectorStats normalizedStats = _vectorStats(normalized);

      debugPrint('[FACE_DIAG] normalized_vector_min=${normalizedStats.min}');
      debugPrint('[FACE_DIAG] normalized_vector_max=${normalizedStats.max}');
      debugPrint('[FACE_DIAG] normalized_vector_mean_abs=${normalizedStats.meanAbs}');
      debugPrint('[FACE_DIAG] nan_count=$nanCount');
      debugPrint('[FACE_DIAG] inf_count=$infCount');
      debugPrint('[FACE_DIAG] threshold_used=${spec.classifierThreshold}');

      if (nanCount > 0 || infCount > 0) {
        debugPrint('[FACE_DIAG] mismatch_reason_exact=normalized_vector_has_nan_or_inf');
        return const Failure<_PipelineArtifacts>(
          AppError(message: 'Features normalizados inválidos (NaN/Inf).', code: 'face_pipeline_mismatch'),
        );
      }

      await _exportDebugFeatureBlocks(built);

      return Success<_PipelineArtifacts>(
        _PipelineArtifacts(
          faceDetected: true,
          landmarksAvailable: true,
          vector: vector,
          rawVector: vector,
          normalizedVector: normalized,
          detectedLandmarkCountFirstPass: firstPass.landmarkCount,
          detectedLandmarkCountSecondPass: secondPass.landmarkCount,
          expectedFeatureLength: spec.vectorLength,
          thresholdUsed: spec.classifierThreshold,
          normalizedVectorMin: normalizedStats.min,
          normalizedVectorMax: normalizedStats.max,
          normalizedVectorMeanAbs: normalizedStats.meanAbs,
          nanCount: nanCount,
          infCount: infCount,
          mismatchReasonExact: null,
        ),
      );
    } on FaceFeatureBuilderException catch (error) {
      debugPrint('[FACE_ERROR] feature_builder_failed error=$error');
      return Failure<_PipelineArtifacts>(
        AppError(message: error.message, code: 'face_pipeline_mismatch'),
      );
    } on MissingPluginException catch (error) {
      debugPrint('[FACE_DIAG] mismatch_reason_exact=landmark_provider_missing_plugin_desktop');
      debugPrint('[FACE_ERROR] extract_landmarks_failed_missing_plugin error=$error');
      return Failure<_PipelineArtifacts>(
        AppError(
          message:
              'Provider de landmarks no disponible en este desktop (MissingPluginException: $error).',
          code: 'face_landmark_provider_unavailable',
        ),
      );
    } catch (error) {
      debugPrint('[FACE_ERROR] extract_landmarks_failed error=$error');
      return const Failure<_PipelineArtifacts>(
        AppError(message: 'Error al extraer landmarks faciales', code: 'face_mesh_failed'),
      );
    }
  }

  Future<_FirstPassResult> _firstPassLandmarks(img.Image source) async {
    final File file = File('${Directory.systemTemp.path}/face_full_${DateTime.now().microsecondsSinceEpoch}.jpg');
    try {
      await file.writeAsBytes(_preprocessor.encodeJpg(source), flush: true);
      final InputImage input = InputImage.fromFilePath(file.path);
      final List<Face> faces = await _faceDetector.processImage(input);
      if (faces.isEmpty) {
        return const _FirstPassResult(faceDetected: false, landmarksAvailable: false, landmarkCount: 0);
      }

      final List<FaceMesh> meshes = await _meshDetector.processImage(input);
      if (meshes.isEmpty) {
        return const _FirstPassResult(faceDetected: true, landmarksAvailable: false, landmarkCount: 0);
      }

      final List<FaceMeshPoint> points = meshes.first.points;
      return _FirstPassResult(
        faceDetected: true,
        landmarksAvailable: true,
        landmarkCount: points.length,
        points: points,
      );
    } finally {
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<_SecondPassResult> _secondPassLandmarks(img.Image source) async {
    final File file = File('${Directory.systemTemp.path}/face_crop_${DateTime.now().microsecondsSinceEpoch}.jpg');
    try {
      await file.writeAsBytes(_preprocessor.encodeJpg(source), flush: true);
      final InputImage input = InputImage.fromFilePath(file.path);
      final List<FaceMesh> meshes = await _meshDetector.processImage(input);
      if (meshes.isEmpty) {
        return const _SecondPassResult(landmarksAvailable: false, landmarkCount: 0);
      }
      final List<FaceMeshPoint> points = meshes.first.points;
      return _SecondPassResult(landmarksAvailable: true, landmarkCount: points.length, points: points);
    } finally {
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  _CropWithMeta _cropByLandmarkBoxWithMargin(img.Image source, List<FaceMeshPoint> points, {required double marginRatio}) {
    double minX = points.first.x.toDouble();
    double minY = points.first.y.toDouble();
    double maxX = points.first.x.toDouble();
    double maxY = points.first.y.toDouble();

    for (final FaceMeshPoint point in points) {
      final double x = point.x.toDouble();
      final double y = point.y.toDouble();
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }

    final double width = (maxX - minX).abs();
    final double height = (maxY - minY).abs();
    final double mx = width * marginRatio;
    final double my = height * marginRatio;

    final int x1 = (minX - mx).floor().clamp(0, source.width - 1);
    final int y1 = (minY - my).floor().clamp(0, source.height - 1);
    final int x2 = (maxX + mx).ceil().clamp(1, source.width);
    final int y2 = (maxY + my).ceil().clamp(1, source.height);

    final int cropWidth = x2 - x1;
    final int cropHeight = y2 - y1;
    if (cropWidth <= 1 || cropHeight <= 1) {
      return const _CropWithMeta(image: null, width: 0, height: 0);
    }

    return _CropWithMeta(
      image: img.copyCrop(source, x: x1, y: y1, width: cropWidth, height: cropHeight),
      width: cropWidth,
      height: cropHeight,
    );
  }

  List<double> _normalizeVector(List<double> inputVector, List<double> mean, List<double> std) {
    if (inputVector.length != mean.length || inputVector.length != std.length) {
      throw const FormatException('Vector/mean/std length mismatch.');
    }
    return List<double>.generate(
      inputVector.length,
      (int index) {
        final double divisor = std[index];
        if (divisor == 0) {
          throw const FormatException('std contains zero value');
        }
        return (inputVector[index] - mean[index]) / divisor;
      },
      growable: false,
    );
  }

  _VectorStats _vectorStats(List<double> values) {
    double min = values.first;
    double max = values.first;
    double sumAbs = 0;
    for (final double v in values) {
      if (v < min) min = v;
      if (v > max) max = v;
      sumAbs += v.abs();
    }
    return _VectorStats(min: min, max: max, meanAbs: values.isEmpty ? 0 : sumAbs / values.length);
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

class _PipelineArtifacts {
  const _PipelineArtifacts({
    required this.faceDetected,
    required this.landmarksAvailable,
    required this.vector,
    required this.rawVector,
    required this.normalizedVector,
    required this.detectedLandmarkCountFirstPass,
    required this.detectedLandmarkCountSecondPass,
    required this.expectedFeatureLength,
    required this.thresholdUsed,
    required this.normalizedVectorMin,
    required this.normalizedVectorMax,
    required this.normalizedVectorMeanAbs,
    required this.nanCount,
    required this.infCount,
    required this.mismatchReasonExact,
  });

  final bool faceDetected;
  final bool landmarksAvailable;
  final List<double> vector;
  final List<double> rawVector;
  final List<double> normalizedVector;
  final int detectedLandmarkCountFirstPass;
  final int detectedLandmarkCountSecondPass;
  final int expectedFeatureLength;
  final double thresholdUsed;
  final double normalizedVectorMin;
  final double normalizedVectorMax;
  final double normalizedVectorMeanAbs;
  final int nanCount;
  final int infCount;
  final String? mismatchReasonExact;
}

class _FirstPassResult {
  const _FirstPassResult({
    required this.faceDetected,
    required this.landmarksAvailable,
    required this.landmarkCount,
    this.points,
  });

  final bool faceDetected;
  final bool landmarksAvailable;
  final int landmarkCount;
  final List<FaceMeshPoint>? points;
}

class _SecondPassResult {
  const _SecondPassResult({required this.landmarksAvailable, required this.landmarkCount, this.points});

  final bool landmarksAvailable;
  final int landmarkCount;
  final List<FaceMeshPoint>? points;
}

class _CropWithMeta {
  const _CropWithMeta({required this.image, required this.width, required this.height});

  final img.Image? image;
  final int width;
  final int height;
}

class _VectorStats {
  const _VectorStats({required this.min, required this.max, required this.meanAbs});

  final double min;
  final double max;
  final double meanAbs;
}
