import '../../../../core/errors/app_error.dart';
import '../../../../core/errors/app_result.dart';
import 'face_capture_data_source.dart';

abstract class FaceLandmarkDataSource {
  Future<AppResult<List<double>>> extractLandmarks(FaceFrame frame);
}

class MockFaceLandmarkDataSource implements FaceLandmarkDataSource {
  @override
  Future<AppResult<List<double>>> extractLandmarks(FaceFrame frame) async {
    return Success<List<double>>(List<double>.generate(1404, (int index) => index / 1404));
  }
}

class MlKitFaceLandmarkDataSource implements FaceLandmarkDataSource {
  @override
  Future<AppResult<List<double>>> extractLandmarks(FaceFrame frame) async {
    return const Failure<List<double>>(
      AppError(message: 'Landmarks not available in current runtime', code: 'face_landmarks_unavailable'),
    );
  }
}
