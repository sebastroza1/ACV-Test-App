import 'dart:ui';

class FacePreviewContext {
  Rect? _normalizedFaceRect;
  bool _stable = false;

  Rect? get normalizedFaceRect => _normalizedFaceRect;
  bool get stable => _stable;

  void update({required Rect normalizedFaceRect, required bool stable}) {
    _normalizedFaceRect = normalizedFaceRect;
    _stable = stable;
  }

  void clear() {
    _normalizedFaceRect = null;
    _stable = false;
  }
}
