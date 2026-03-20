import '../datasources/face_capture_data_source.dart';

class FacePreprocessor {
  const FacePreprocessor();

  Future<FaceFrame> preprocess(FaceFrame frame) async {
    final FaceFrame cropped = await _cropFace(frame);
    return _applyClahe(cropped);
  }

  Future<FaceFrame> _cropFace(FaceFrame frame) async {
    if (!frame.hasImageData) {
      return frame;
    }
    return frame;
  }

  Future<FaceFrame> _applyClahe(FaceFrame frame) async {
    if (!frame.hasImageData) {
      return frame;
    }
    return frame;
  }
}
