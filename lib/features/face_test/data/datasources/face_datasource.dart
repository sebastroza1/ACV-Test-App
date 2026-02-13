/// Mock que simula landmarks de ML Kit para emulador.
abstract class FaceDataSource {
  Future<Map<String, dynamic>> run();
}

class FaceDataSourceMock implements FaceDataSource {
  @override
  Future<Map<String, dynamic>> run() async {
    return {'asymmetry': 0.22, 'score': 61.0};
  }
}
