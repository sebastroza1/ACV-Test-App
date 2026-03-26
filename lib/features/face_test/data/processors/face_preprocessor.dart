import '../datasources/face_capture_data_source.dart';

class FacePreprocessingService {
  const FacePreprocessingService();

  Future<FaceFrame> cropFace(FaceFrame frame) async {
    return frame;
  }

  Future<FaceFrame> applyClahe(FaceFrame frame) async {
    return frame;
  }

  Future<FaceFrame> preprocess(FaceFrame frame) async {
    final FaceFrame cropped = await cropFace(frame);
    return applyClahe(cropped);
  }
}
