class FaceFrame {
  const FaceFrame({
    required this.bytes,
    this.width,
    this.height,
    this.rotationDegrees = 0,
  });

  final List<int> bytes;
  final int? width;
  final int? height;
  final int rotationDegrees;

  bool get hasImageData => bytes.isNotEmpty;
}

abstract class FaceCaptureDataSource {
  Future<FaceFrame> capture();
}

class MockFaceCaptureDataSource implements FaceCaptureDataSource {
  @override
  Future<FaceFrame> capture() async => const FaceFrame(
        bytes: <int>[0, 1, 2, 3],
        width: 640,
        height: 480,
      );
}

class CameraFaceCaptureDataSource implements FaceCaptureDataSource {
  @override
  Future<FaceFrame> capture() async {
    return const FaceFrame(bytes: <int>[]);
  }
}
