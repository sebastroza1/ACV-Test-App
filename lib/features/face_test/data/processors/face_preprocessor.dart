import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../datasources/face_capture_data_source.dart';

class FacePreprocessor {
  const FacePreprocessor();

  Future<FaceFrame> preprocess(FaceFrame frame) async {
    if (!frame.hasImageData) {
      return frame;
    }

    final img.Image? decoded = img.decodeImage(Uint8List.fromList(frame.bytes));
    if (decoded == null) {
      return frame;
    }

    final img.Image claheLike = _applyAdaptiveEqualization(decoded);
    final List<int> encoded = img.encodeJpg(claheLike, quality: 90);

    return FaceFrame(
      bytes: encoded,
      width: claheLike.width,
      height: claheLike.height,
      rotationDegrees: frame.rotationDegrees,
    );
  }

  img.Image _applyAdaptiveEqualization(img.Image image) {
    final img.Image gray = img.grayscale(image);
    return img.adjustColor(gray, contrast: 1.1, gamma: 0.95);
  }
}
