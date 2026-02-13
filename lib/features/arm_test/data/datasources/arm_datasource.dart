/// Interfaz preparada para EventChannel + wearable bridge.
abstract class WearableMotionDataSource {
  Future<Map<String, dynamic>> readMotion();
}

abstract class ArmDataSource {
  Future<Map<String, dynamic>> run();
}

class ArmDataSourceMock implements ArmDataSource, WearableMotionDataSource {
  @override
  Future<Map<String, dynamic>> readMotion() async {
    return {'symmetry': 0.81, 'delayMs': 350.0, 'stability': 0.74};
  }

  @override
  Future<Map<String, dynamic>> run() async {
    final motion = await readMotion();
    return {...motion, 'score': 58.0};
  }
}
