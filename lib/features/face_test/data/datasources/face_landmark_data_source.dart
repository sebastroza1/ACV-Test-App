import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import '../../../../core/utils/app_config.dart';
import '../models/feature_spec.dart';
import 'face_capture_data_source.dart';

abstract class FaceLandmarkDataSource {
  Future<AppResult<List<double>>> extractLandmarks(FaceFrame frame);
}

class MockFaceLandmarkDataSource implements FaceLandmarkDataSource {
  MockFaceLandmarkDataSource(this._config);

  final FaceConfig _config;

  @override
  Future<AppResult<List<double>>> extractLandmarks(FaceFrame frame) async {
    final FeatureSpec spec = await _loadFeatureSpec(_config.featureSpecAssetPath);
    return Success<List<double>>(
      List<double>.generate(
        spec.vectorLength,
        (int index) => (index % 9) / 10,
        growable: false,
      ),
    );
  }
}

class MlKitFaceLandmarkDataSource implements FaceLandmarkDataSource {
  MlKitFaceLandmarkDataSource(this._config);

  final FaceConfig _config;

  @override
  Future<AppResult<List<double>>> extractLandmarks(FaceFrame frame) async {
    if (!frame.hasImageData) {
      return const Failure<List<double>>(
        AppError(
          message: 'Camera frame is empty',
          code: 'face_frame_empty',
        ),
      );
    }

    final FeatureSpec spec = await _loadFeatureSpec(_config.featureSpecAssetPath);
    if (!spec.isConsistent || spec.vectorLength != _config.expectedVectorLength) {
      return const Failure<List<double>>(
        AppError(
          message: 'Feature specification is inconsistent',
          code: 'face_feature_spec_invalid',
        ),
      );
    }

    return const Failure<List<double>>(
      AppError(
        message: 'MediaPipe/ML Kit facemesh bridge is pending native wiring',
        code: 'face_landmarks_unavailable',
      ),
    );
  }
}

Future<FeatureSpec> _loadFeatureSpec(String assetPath) async {
  final String rawSpec = await rootBundle.loadString(assetPath);
  return FeatureSpec.fromJson(json.decode(rawSpec) as Map<String, dynamic>);
}
