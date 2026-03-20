class FaceFrame {
  const FaceFrame({required this.bytes});

  final List<int> bytes;
}

abstract class FaceCaptureDataSource {
  Future<FaceFrame> capture();
}

class MockFaceCaptureDataSource implements FaceCaptureDataSource {
  @override
  Future<FaceFrame> capture() async => const FaceFrame(bytes: <int>[]);
}

class CameraFaceCaptureDataSource implements FaceCaptureDataSource {
  @override
  Future<FaceFrame> capture() async => const FaceFrame(bytes: <int>[]);
}
