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
    this.debugFrameId,
  });

  final bool faceDetected;
  final bool landmarksAvailable;
  final List<double> vector;
  final String? debugFrameId;
}

class TrainingCompatiblePipelineDebug {
  const TrainingCompatiblePipelineDebug({
    required this.detectedLandmarkCountFirstPass,
    required this.detectedLandmarkCountSecondPass,
    required this.featureLength,
    required this.first20RawFeatures,
    required this.first20NormalizedFeatures,
    required this.outputScore,
    required this.thresholdUsed,
    required this.mismatchFlags,
  });

  final int detectedLandmarkCountFirstPass;
  final int detectedLandmarkCountSecondPass;
  final int featureLength;
  final List<double> first20RawFeatures;
  final List<double> first20NormalizedFeatures;
  final double? outputScore;
  final double thresholdUsed;
  final Map<String, bool> mismatchFlags;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'detected_landmark_count_first_pass': detectedLandmarkCountFirstPass,
    'detected_landmark_count_second_pass': detectedLandmarkCountSecondPass,
    'feature_length': featureLength,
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
        detectedLandmarkCountFirstPass: 468,
        detectedLandmarkCountSecondPass: 468,
        featureLength: 1001,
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
  static const int _trainingImageSize = 256;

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
    debugPrint('[FACE_MODEL] face_mesh_initialized refine_landmarks=false(contract_mobile)');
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
            debugFrameId: value.debugFrameId,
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
            detectedLandmarkCountFirstPass: value.detectedLandmarkCountFirstPass,
            detectedLandmarkCountSecondPass: value.detectedLandmarkCountSecondPass,
            featureLength: value.rawVector.length,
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
    _debugLog(
      '[FACE_FRAME_DIAG] capture_source=still_capture image_width=${frame.width ?? 0} image_height=${frame.height ?? 0} rotation_applied=exif_bake',
    );
    if (!frame.hasImageData) {
      _debugLog('[FACE_FRAME_DIAG] rejection_reason=empty_capture_bytes');
      await _exportRejectedFrameDebug(rejectionReason: 'empty_capture_bytes');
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
          nanCount: 0,
          infCount: 0,
          debugFrameId: null,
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


    if (spec.vectorLength != _config.expectedVectorLength || _config.expectedVectorLength != 1001) {
      debugPrint('[FACE_ERROR] pipeline_mismatch expected_vector=${_config.expectedVectorLength} spec_vector=${spec.vectorLength} required=1001');
      return const Failure<_PipelineArtifacts>(
        AppError(message: 'Vector length mismatch entre config/spec (se requiere 1001).', code: 'face_pipeline_mismatch'),
      );
    }
    if (spec.landmarkCount != _config.expectedLandmarkCount || _config.expectedLandmarkCount != 468) {
      debugPrint('[FACE_ERROR] pipeline_mismatch expected_landmarks=${_config.expectedLandmarkCount} spec_landmarks=${spec.landmarkCount} required=468');
      return const Failure<_PipelineArtifacts>(
        AppError(message: 'Landmark count mismatch entre config/spec (se requiere 468).', code: 'face_pipeline_mismatch'),
      );
    }

    final img.Image? decoded = _preprocessor.decodeImage(frame.bytes);
    if (decoded == null) {
      _debugLog('[FACE_FRAME_DIAG] rejection_reason=decode_failed');
      await _exportRejectedFrameDebug(rejectionReason: 'decode_failed');
      return const Failure<_PipelineArtifacts>(
        AppError(message: 'Error de preprocesamiento de imagen', code: 'face_preprocess_failed'),
      );
    }

    try {
      final img.Image oriented = _preprocessor.applyExifOrientation(decoded);
      final img.Image clahe = _preprocessor.applyClaheLike(oriented);
      _debugLog(
        '[FACE_FRAME_DIAG] preprocess_applied=clahe_like_luma image_width=${clahe.width} image_height=${clahe.height}',
      );
      final _FirstPassResult firstPass = await _firstPassLandmarks(clahe);
      _debugLog('[FACE_DIAG] expected_landmark_count=${_config.expectedLandmarkCount}');
      _debugLog('[FACE_DIAG] layout_expected=mobile468_936plus65 layout_spec=${spec.layout}');
      _debugLog('[FACE_FRAME_DIAG] first_pass_landmarks_count=${firstPass.landmarkCount}');

      if (!firstPass.faceDetected) {
        _debugLog('[FACE_FRAME_DIAG] rejection_reason=no_face_detected_first_pass');
        await _exportRejectedFrameDebug(rejectionReason: 'no_face_detected_first_pass');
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
            nanCount: 0,
            infCount: 0,
            debugFrameId: null,
          ),
        );
      }

      if (!firstPass.landmarksAvailable || firstPass.points == null) {
        _debugLog('[FACE_FRAME_DIAG] rejection_reason=landmarks_missing_first_pass');
        await _exportRejectedFrameDebug(rejectionReason: 'landmarks_missing_first_pass');
        return Failure<_PipelineArtifacts>(
          AppError(
            message: 'No fue posible extraer landmarks en primera pasada (${firstPass.landmarkCount}).',
            code: 'face_pipeline_mismatch',
          ),
        );
      }

      _CropWithMeta cropMeta = _cropByLandmarkBoxWithMargin(clahe, firstPass.points!, marginRatio: 0.20);
      if (cropMeta.image == null) {
        _debugLog('[FACE_FRAME_DIAG] rejection_reason=invalid_crop_box');
        await _exportRejectedFrameDebug(rejectionReason: 'invalid_crop_box');
        return const Failure<_PipelineArtifacts>(
          AppError(
            message: 'No fue posible recortar rostro por landmarks.',
            code: 'face_pipeline_mismatch',
          ),
        );
      }
      if (cropMeta.touchesCriticalEdge) {
        final _CropWithMeta relaxedCrop = _cropByLandmarkBoxWithMargin(
          clahe,
          firstPass.points!,
          marginRatio: 0.30,
        );
        if (relaxedCrop.image != null) {
          cropMeta = relaxedCrop;
        }
      }

      _debugLog(
        '[FACE_FRAME_DIAG] crop_box=${cropMeta.x},${cropMeta.y},${cropMeta.width},${cropMeta.height} '
        'crop_size_before_resize=${cropMeta.width}x${cropMeta.height} '
        'crop_face_coverage_pct=${cropMeta.faceCoveragePct.toStringAsFixed(2)} '
        'crop_touches_edges=${cropMeta.touchesAnyImageEdge} '
        'crop_touches_critical_edges=${cropMeta.touchesCriticalEdge} '
        'crop_auto_expanded=${cropMeta.autoExpanded} '
        'crop_expand_iterations=${cropMeta.expandIterations}',
      );
      if (spec.imgSize != _trainingImageSize) {
        _debugLog(
          '[FACE_PIPELINE_DEBUG] spec_img_size_mismatch got=${spec.imgSize} expected=$_trainingImageSize forcing_training_size=true',
        );
      }
      final _ResizeWithPaddingResult resizeResult = _resizeWithPadding(cropMeta.image!, _trainingImageSize);
      final img.Image resized = resizeResult.image;
      final bool resizedTo256 = resized.width == 256 && resized.height == 256;
      _debugLog(
        '[FACE_FRAME_DIAG] resized_to_256=$resizedTo256 resized_input_size=${resized.width}x${resized.height} '
        'resize_mode=proportional_with_padding '
        'padding=${resizeResult.padLeft},${resizeResult.padTop},${resizeResult.padRight},${resizeResult.padBottom}',
      );
      await _exportCropDebugImages(
        preprocessed: clahe,
        cropMeta: cropMeta,
        resized: resized,
      );

      _SecondPassResult secondPass = await _secondPassLandmarks(resized);
      String finalLandmarkSource = 'second_pass_crop';
      _debugLog('[FACE_FRAME_DIAG] second_pass_landmarks_count=${secondPass.landmarkCount}');
      _debugLog('[FACE_DIAG] actual_landmark_count=${secondPass.landmarkCount}');
      const int expectedLandmarkCountBySpec = 468;
      _debugLog('[FACE_DIAG] expected_landmark_count_by_spec=$expectedLandmarkCountBySpec');
      debugPrint('[FACE_RUNTIME] expected_landmarks=$expectedLandmarkCountBySpec actual_landmarks=${secondPass.landmarkCount}');

      if (!secondPass.landmarksAvailable || secondPass.points == null || secondPass.landmarkCount == 0) {
        _debugLog('[FACE_FRAME_DIAG] fallback_attempt=expanded_crop');
        _debugLog('[FACE_FRAME_DIAG] second_pass_retry=expanded_crop');
        final double expandedMarginRatio = (cropMeta.touchesCriticalEdge ? 0.30 : 0.20) * 1.30;
        final _CropWithMeta expandedCrop = _cropByLandmarkBoxWithMargin(
          clahe,
          firstPass.points!,
          marginRatio: expandedMarginRatio,
        );
        if (expandedCrop.image != null) {
          final _ResizeWithPaddingResult expandedResize = _resizeWithPadding(expandedCrop.image!, _trainingImageSize);
          final _SecondPassResult expandedPass = await _secondPassLandmarks(expandedResize.image);
          _debugLog('[FACE_FRAME_DIAG] second_pass_landmarks_count=${expandedPass.landmarkCount}');
          if (expandedPass.landmarksAvailable && expandedPass.points != null && expandedPass.landmarkCount > 0) {
            secondPass = expandedPass;
          } else {
            _debugLog('[FACE_FRAME_DIAG] fallback_attempt=full_frame_resize');
            _debugLog('[FACE_FRAME_DIAG] second_pass_retry=full_frame_resize');
            final _ResizeWithPaddingResult fullFrameResize = _resizeWithPadding(clahe, _trainingImageSize);
            final _SecondPassResult fullFramePass = await _secondPassLandmarks(fullFrameResize.image);
            _debugLog('[FACE_FRAME_DIAG] second_pass_landmarks_count=${fullFramePass.landmarkCount}');
            secondPass = fullFramePass;
            if (fullFramePass.landmarksAvailable && fullFramePass.points != null && fullFramePass.landmarkCount > 0) {
              finalLandmarkSource = 'full_frame_fallback';
            }
          }
        } else {
          _debugLog('[FACE_FRAME_DIAG] fallback_attempt=full_frame_resize');
          _debugLog('[FACE_FRAME_DIAG] second_pass_retry=full_frame_resize');
          final _ResizeWithPaddingResult fullFrameResize = _resizeWithPadding(clahe, _trainingImageSize);
          final _SecondPassResult fullFramePass = await _secondPassLandmarks(fullFrameResize.image);
          _debugLog('[FACE_FRAME_DIAG] second_pass_landmarks_count=${fullFramePass.landmarkCount}');
          secondPass = fullFramePass;
          if (fullFramePass.landmarksAvailable && fullFramePass.points != null && fullFramePass.landmarkCount > 0) {
            finalLandmarkSource = 'full_frame_fallback';
          }
        }
      }

      if (!secondPass.landmarksAvailable || secondPass.points == null || secondPass.landmarkCount == 0) {
        _debugLog('[FACE_FRAME_DIAG] rejection_reason=landmarks_missing_second_pass');
        await _exportRejectedFrameDebug(rejectionReason: 'landmarks_missing_second_pass');
        return Failure<_PipelineArtifacts>(
          AppError(
            message: 'No fue posible extraer landmarks en segunda pasada (${secondPass.landmarkCount}).',
            code: 'face_pipeline_mismatch',
          ),
        );
      }
      _debugLog('[FACE_FRAME_DIAG] final_landmark_source=$finalLandmarkSource');

      if (secondPass.landmarkCount != expectedLandmarkCountBySpec) {
        const String mismatchReason = 'landmark_count_mismatch_runtime_vs_spec';
        _debugLog('[FACE_FRAME_DIAG] rejection_reason=$mismatchReason');
        _debugLog('[FACE_DIAG] mismatch_reason_exact=$mismatchReason');
        _debugLog(
          '[FACE_PIPELINE_ERROR] code=face_pipeline_mismatch message=landmark_count_mismatch '
          'rejection_reason=$mismatchReason first_pass_landmarks_count=${firstPass.landmarkCount} '
              'second_pass_landmarks_count=${secondPass.landmarkCount} expected_landmark_count_by_spec=$expectedLandmarkCountBySpec feature_vector_length=unknown',
        );
        await _exportRejectedFrameDebug(rejectionReason: mismatchReason);
        return Failure<_PipelineArtifacts>(
          AppError(
            message:
                'Landmark count mismatch: got=${secondPass.landmarkCount} expected_by_spec=$expectedLandmarkCountBySpec '
                'config_expected=${_config.expectedLandmarkCount}. reason=$mismatchReason',
            code: 'face_pipeline_mismatch',
          ),
        );
      }

      _debugLog('[FACE_DIAG] expected_vector_length=${spec.vectorLength}');
      final FeatureBuildOutput built = _featureBuilder.buildFeaturesDetailed(
        points: secondPass.points!,
        expectedLength: spec.vectorLength,
        imageWidth: _trainingImageSize,
        imageHeight: _trainingImageSize,
      );
      final List<double> vector = built.vector;
      _debugLog('[FACE_DIAG] actual_vector_length_before_validation=${vector.length}');
      _debugLog('[FACE_FRAME_DIAG] feature_vector_length=${vector.length}');
      debugPrint('[FACE_RUNTIME] expected_feature_dim=${spec.vectorLength} actual_feature_dim=${vector.length}');

      if (vector.length != 1001 || vector.length != spec.vectorLength) {
        _debugLog('[FACE_FRAME_DIAG] rejection_reason=feature_vector_length_mismatch');
        _debugLog('[FACE_DIAG] mismatch_reason_exact=feature_vector_length_mismatch');
        _debugLog(
          '[FACE_PIPELINE_ERROR] code=face_pipeline_mismatch message=feature_vector_length_mismatch '
          'rejection_reason=feature_vector_length_mismatch feature_vector_length=${vector.length} '
          'first_pass_landmarks_count=${firstPass.landmarkCount} second_pass_landmarks_count=${secondPass.landmarkCount}',
        );
        await _exportRejectedFrameDebug(rejectionReason: 'feature_vector_length_mismatch');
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

      _debugLog('[FACE_FRAME_DIAG] normalized_min=${normalizedStats.min}');
      _debugLog('[FACE_FRAME_DIAG] normalized_max=${normalizedStats.max}');
      _debugLog('[FACE_FRAME_DIAG] normalized_mean=${normalizedStats.mean}');
      _debugLog('[FACE_DIAG] normalized_vector_mean_abs=${normalizedStats.meanAbs}');
      _debugLog('[FACE_FRAME_DIAG] nan_count=$nanCount');
      _debugLog('[FACE_FRAME_DIAG] inf_count=$infCount');
      _debugLog('[FACE_FRAME_DIAG] threshold_used=${spec.resolvedThreshold}');

      if (nanCount > 0 || infCount > 0) {
        _debugLog('[FACE_FRAME_DIAG] rejection_reason=normalized_vector_has_nan_or_inf');
        _debugLog('[FACE_DIAG] mismatch_reason_exact=normalized_vector_has_nan_or_inf');
        _debugLog(
          '[FACE_PIPELINE_ERROR] code=face_pipeline_mismatch message=normalized_vector_invalid '
          'rejection_reason=normalized_vector_has_nan_or_inf normalized_min=${normalizedStats.min} '
          'normalized_max=${normalizedStats.max} normalized_mean=${normalizedStats.mean} '
          'nan_count=$nanCount inf_count=$infCount threshold_used=${spec.resolvedThreshold} '
          'feature_vector_length=${vector.length} first_pass_landmarks_count=${firstPass.landmarkCount} '
          'second_pass_landmarks_count=${secondPass.landmarkCount}',
        );
        await _exportRejectedFrameDebug(rejectionReason: 'normalized_vector_has_nan_or_inf');
        return const Failure<_PipelineArtifacts>(
          AppError(message: 'Features normalizados inválidos (NaN/Inf).', code: 'face_pipeline_mismatch'),
        );
      }

      await _exportDebugFeatureBlocks(built);
      final String debugFrameId = await _exportFrameDebugPayload(
        inferenceImage: resized,
        finalLandmarks: secondPass.points!,
        featureBlocks: built.blocks,
        featuresRaw: vector,
        featuresNormalized: normalized,
        thresholdUsed: spec.resolvedThreshold,
        firstPassLandmarksCount: firstPass.landmarkCount,
        secondPassLandmarksCount: secondPass.landmarkCount,
        nanCount: nanCount,
        infCount: infCount,
        normalizedStats: normalizedStats,
      );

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
          thresholdUsed: spec.resolvedThreshold,
          nanCount: nanCount,
          infCount: infCount,
          debugFrameId: debugFrameId,
        ),
      );
    } on FaceFeatureBuilderException catch (error) {
      _debugLog('[FACE_FRAME_DIAG] rejection_reason=feature_builder_failed');
      _debugLog('[FACE_ERROR] feature_builder_failed error=$error');
      await _exportRejectedFrameDebug(rejectionReason: 'feature_builder_failed');
      final String code = error.message.startsWith('feature_scale_invalid') ? 'feature_scale_invalid' : 'face_pipeline_mismatch';
      return Failure<_PipelineArtifacts>(
        AppError(message: error.message, code: code),
      );
    } catch (error) {
      _debugLog('[FACE_FRAME_DIAG] rejection_reason=extract_landmarks_failed');
      _debugLog('[FACE_ERROR] extract_landmarks_failed error=$error');
      await _exportRejectedFrameDebug(rejectionReason: 'extract_landmarks_failed');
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

    final double faceWidth = (maxX - minX).abs();
    final double faceHeight = (maxY - minY).abs();
    final double faceArea = faceWidth * faceHeight;
    if (faceWidth <= 1 || faceHeight <= 1) {
      return const _CropWithMeta(
        image: null,
        x: 0,
        y: 0,
        width: 0,
        height: 0,
        faceCoveragePct: 0,
        touchesAnyImageEdge: false,
        touchesCriticalEdge: false,
        autoExpanded: false,
        expandIterations: 0,
      );
    }

    final double cx = (minX + maxX) / 2.0;
    final double cy = (minY + maxY) / 2.0;

    final double baseW = faceWidth * (1.0 + (marginRatio * 2.0) + 0.25);
    final double baseH = faceHeight * (1.0 + (marginRatio * 2.0) + 0.40);
    final double targetSide = (baseW > baseH ? baseW : baseH) * 1.05;
    final double topShift = faceHeight * 0.08;

    int expandIterations = 0;
    bool autoExpanded = false;
    int x1 = (cx - (targetSide / 2.0)).floor();
    int y1 = ((cy - topShift) - (targetSide / 2.0)).floor();
    int x2 = (cx + (targetSide / 2.0)).ceil();
    int y2 = ((cy - topShift) + (targetSide / 2.0)).ceil();

    ({int x1, int y1, int x2, int y2}) clampBox(int bx1, int by1, int bx2, int by2) {
      final int clampedX1 = bx1.clamp(0, source.width - 1);
      final int clampedY1 = by1.clamp(0, source.height - 1);
      final int clampedX2 = bx2.clamp(1, source.width);
      final int clampedY2 = by2.clamp(1, source.height);
      return (x1: clampedX1, y1: clampedY1, x2: clampedX2, y2: clampedY2);
    }

    ({int x1, int y1, int x2, int y2}) clamped = clampBox(x1, y1, x2, y2);
    x1 = clamped.x1;
    y1 = clamped.y1;
    x2 = clamped.x2;
    y2 = clamped.y2;

    double coveragePct() {
      final double cWidth = (x2 - x1).toDouble();
      final double cHeight = (y2 - y1).toDouble();
      if (cWidth <= 0 || cHeight <= 0) {
        return 100.0;
      }
      final double cropArea = cWidth * cHeight;
      return (faceArea / cropArea) * 100.0;
    }

    bool touchesCriticalEdge() => x1 <= 0 || y1 <= 0 || x2 >= source.width || y2 >= source.height;

    while ((touchesCriticalEdge() || coveragePct() > 72.0) && expandIterations < 2) {
      autoExpanded = true;
      expandIterations++;
      final double grow = 1.18 + (expandIterations * 0.04);
      final double halfW = ((x2 - x1) * grow) / 2.0;
      final double halfH = ((y2 - y1) * grow) / 2.0;
      final int nx1 = (cx - halfW).floor();
      final int ny1 = ((cy - topShift) - halfH).floor();
      final int nx2 = (cx + halfW).ceil();
      final int ny2 = ((cy - topShift) + halfH).ceil();
      clamped = clampBox(nx1, ny1, nx2, ny2);
      x1 = clamped.x1;
      y1 = clamped.y1;
      x2 = clamped.x2;
      y2 = clamped.y2;
    }

    final int cropWidth = x2 - x1;
    final int cropHeight = y2 - y1;
    if (cropWidth <= 1 || cropHeight <= 1) {
      return const _CropWithMeta(
        image: null,
        x: 0,
        y: 0,
        width: 0,
        height: 0,
        faceCoveragePct: 0,
        touchesAnyImageEdge: false,
        touchesCriticalEdge: false,
        autoExpanded: false,
        expandIterations: 0,
      );
    }

    return _CropWithMeta(
      image: img.copyCrop(source, x: x1, y: y1, width: cropWidth, height: cropHeight),
      x: x1,
      y: y1,
      width: cropWidth,
      height: cropHeight,
      faceCoveragePct: coveragePct(),
      touchesAnyImageEdge: touchesCriticalEdge(),
      touchesCriticalEdge: touchesCriticalEdge(),
      autoExpanded: autoExpanded,
      expandIterations: expandIterations,
    );
  }

  Future<void> _exportCropDebugImages({
    required img.Image preprocessed,
    required _CropWithMeta cropMeta,
    required img.Image resized,
  }) async {
    if (!kDebugMode) {
      return;
    }
    try {
      final Directory outDir = Directory('/storage/emulated/0/Download');
      if (!await outDir.exists()) {
        return;
      }
      final String frameId = DateTime.now().microsecondsSinceEpoch.toString();
      final img.Image overlay = preprocessed.clone();
      img.drawRect(
        overlay,
        x1: cropMeta.x,
        y1: cropMeta.y,
        x2: cropMeta.x + cropMeta.width - 1,
        y2: cropMeta.y + cropMeta.height - 1,
        color: img.ColorRgb8(255, 0, 0),
        thickness: 3,
      );
      await File('${outDir.path}/face_preprocessed_$frameId.jpg').writeAsBytes(_preprocessor.encodeJpg(preprocessed), flush: true);
      await File('${outDir.path}/face_crop_before_resize_$frameId.jpg').writeAsBytes(_preprocessor.encodeJpg(cropMeta.image!), flush: true);
      await File('${outDir.path}/face_crop_256_$frameId.jpg').writeAsBytes(_preprocessor.encodeJpg(resized), flush: true);
      await File('${outDir.path}/face_crop_overlay_$frameId.jpg').writeAsBytes(_preprocessor.encodeJpg(overlay), flush: true);
      _debugLog(
        '[FACE_FRAME_DIAG] crop_debug_export frame=$frameId preprocessed=face_preprocessed_$frameId.jpg '
        'crop_before_resize=face_crop_before_resize_$frameId.jpg crop_256=face_crop_256_$frameId.jpg '
        'overlay=face_crop_overlay_$frameId.jpg',
      );
    } catch (error) {
      debugPrint('[FACE_ERROR] crop_debug_export_failed error=$error');
    }
  }

  _ResizeWithPaddingResult _resizeWithPadding(img.Image source, int targetSize) {
    if (targetSize <= 0) {
      return _ResizeWithPaddingResult(
        image: source.clone(),
        padLeft: 0,
        padTop: 0,
        padRight: 0,
        padBottom: 0,
      );
    }
    if (source.width == targetSize && source.height == targetSize) {
      return _ResizeWithPaddingResult(
        image: source.clone(),
        padLeft: 0,
        padTop: 0,
        padRight: 0,
        padBottom: 0,
      );
    }

    final double scaleW = targetSize / source.width;
    final double scaleH = targetSize / source.height;
    final double scale = scaleW < scaleH ? scaleW : scaleH;
    final int resizedWidth = ((source.width * scale).round()).clamp(1, targetSize);
    final int resizedHeight = ((source.height * scale).round()).clamp(1, targetSize);
    final img.Image resized = img.copyResize(
      source,
      width: resizedWidth,
      height: resizedHeight,
      interpolation: img.Interpolation.average,
    );

    final int padLeft = ((targetSize - resizedWidth) / 2).floor();
    final int padTop = ((targetSize - resizedHeight) / 2).floor();
    final int padRight = targetSize - resizedWidth - padLeft;
    final int padBottom = targetSize - resizedHeight - padTop;

    final img.Image canvas = img.Image(width: targetSize, height: targetSize, numChannels: 3);
    img.fill(canvas, color: img.ColorRgb8(0, 0, 0));
    img.compositeImage(canvas, resized, dstX: padLeft, dstY: padTop);
    return _ResizeWithPaddingResult(
      image: canvas,
      padLeft: padLeft,
      padTop: padTop,
      padRight: padRight,
      padBottom: padBottom,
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
    double sum = 0;
    double sumAbs = 0;
    for (final double v in values) {
      if (v < min) min = v;
      if (v > max) max = v;
      sum += v;
      sumAbs += v.abs();
    }
    return _VectorStats(
      min: min,
      max: max,
      mean: values.isEmpty ? 0 : sum / values.length,
      meanAbs: values.isEmpty ? 0 : sumAbs / values.length,
    );
  }



  Future<void> _exportDebugFeatureBlocks(FeatureBuildOutput built) async {
    if (!kDebugMode) {
      return;
    }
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

  Future<void> _exportRejectedFrameDebug({required String rejectionReason}) async {
    if (!kDebugMode) {
      return;
    }
    try {
      final Directory outDir = Directory('/storage/emulated/0/Download');
      if (!await outDir.exists()) {
        return;
      }
      final String frameId = DateTime.now().microsecondsSinceEpoch.toString();
      final File file = File('${outDir.path}/face_frame_debug_$frameId.json');
      await file.writeAsString(
        jsonEncode(<String, dynamic>{
          'schema_version': 1,
          'frame_id': frameId,
          'inference_image_path': null,
          'first_pass_landmarks_count': null,
          'second_pass_landmarks_count': null,
          'feature_vector_length': null,
          'landmarks_final_used': null,
          'feature_blocks': null,
          'feature_vector_raw': null,
          'feature_vector_normalized': null,
          'nan_count': null,
          'inf_count': null,
          'normalized_min': null,
          'normalized_max': null,
          'normalized_mean': null,
          'threshold_used': null,
          'raw_output_tensor': null,
          'final_score': null,
          'final_label': null,
          'rejection_reason': rejectionReason,
        }),
        flush: true,
      );
    } catch (_) {}
  }

  Future<String> _exportFrameDebugPayload({
    required img.Image inferenceImage,
    required List<FaceMeshPoint> finalLandmarks,
    required Map<String, List<double>> featureBlocks,
    required List<double> featuresRaw,
    required List<double> featuresNormalized,
    required double thresholdUsed,
    required int firstPassLandmarksCount,
    required int secondPassLandmarksCount,
    required int nanCount,
    required int infCount,
    required _VectorStats normalizedStats,
  }) async {
    if (!kDebugMode) {
      return '';
    }
    try {
      final Directory outDir = Directory('/storage/emulated/0/Download');
      if (!await outDir.exists()) {
        return '';
      }
      final String frameId = DateTime.now().microsecondsSinceEpoch.toString();
      final String imagePath = '/storage/emulated/0/Download/face_frame_inference_$frameId.jpg';
      await File(imagePath).writeAsBytes(_preprocessor.encodeJpg(inferenceImage), flush: true);
      final File file = File('${outDir.path}/face_frame_debug_$frameId.json');
      final List<List<double>> landmarks = finalLandmarks
          .map((FaceMeshPoint p) => <double>[p.x.toDouble(), p.y.toDouble(), p.z.toDouble()])
          .toList(growable: false);
      await file.writeAsString(
        jsonEncode(<String, dynamic>{
          'schema_version': 1,
          'frame_id': frameId,
          'first_pass_landmarks_count': firstPassLandmarksCount,
          'second_pass_landmarks_count': secondPassLandmarksCount,
          'feature_vector_length': featuresRaw.length,
          'inference_image_path': imagePath,
          'landmarks_final_used': landmarks,
          'feature_blocks': featureBlocks,
          'feature_vector_raw': featuresRaw,
          'feature_vector_normalized': featuresNormalized,
          'nan_count': nanCount,
          'inf_count': infCount,
          'normalized_min': normalizedStats.min,
          'normalized_max': normalizedStats.max,
          'normalized_mean': normalizedStats.mean,
          'threshold_used': thresholdUsed,
          'raw_output_tensor': null,
          'final_score': null,
          'final_label': null,
          'rejection_reason': null,
        }),
        flush: true,
      );
      return frameId;
    } catch (_) {
      return '';
    }
  }

  void _debugLog(String message) {
    if (!kDebugMode) {
      return;
    }
    debugPrint(message);
  }

  Future<FeatureSpec> _loadFeatureSpec() async {
    if (_cachedSpec != null) {
      return _cachedSpec!;
    }
    debugPrint('[FACE_RUNTIME] spec_load_attempt path=${_config.featureSpecAssetPath}');
    FeatureSpec spec;
    try {
      final String rawSpec = await rootBundle.loadString(_config.featureSpecAssetPath);
      spec = FeatureSpec.fromJson(json.decode(rawSpec) as Map<String, dynamic>);
      debugPrint('[FACE_RUNTIME] spec_loaded path=${_config.featureSpecAssetPath} expected_landmarks=${spec.landmarkCount} expected_feature_dim=${spec.vectorLength} threshold_mobile=${spec.classifierThresholdMobile} layout=${spec.layout}');
    } catch (error) {
      debugPrint('[FACE_RUNTIME] spec_load_failed error=$error');
      rethrow;
    }
    if (!spec.isConsistent) {
      throw FormatException(
        'feature spec mobile contract mismatch: dim=${spec.vectorLength} layout=${spec.layout} '
        'landmarks=${spec.landmarkCount} refine=${spec.refineLandmarks} blocks=${spec.xyFlattenDim}+${spec.geometryDim}',
      );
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
    required this.nanCount,
    required this.infCount,
    required this.debugFrameId,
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
  final int nanCount;
  final int infCount;
  final String? debugFrameId;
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
  const _CropWithMeta({
    required this.image,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.faceCoveragePct,
    required this.touchesAnyImageEdge,
    required this.touchesCriticalEdge,
    required this.autoExpanded,
    required this.expandIterations,
  });

  final img.Image? image;
  final int x;
  final int y;
  final int width;
  final int height;
  final double faceCoveragePct;
  final bool touchesAnyImageEdge;
  final bool touchesCriticalEdge;
  final bool autoExpanded;
  final int expandIterations;
}

class _ResizeWithPaddingResult {
  const _ResizeWithPaddingResult({
    required this.image,
    required this.padLeft,
    required this.padTop,
    required this.padRight,
    required this.padBottom,
  });

  final img.Image image;
  final int padLeft;
  final int padTop;
  final int padRight;
  final int padBottom;
}

class _VectorStats {
  const _VectorStats({required this.min, required this.max, required this.mean, required this.meanAbs});

  final double min;
  final double max;
  final double mean;
  final double meanAbs;
}
