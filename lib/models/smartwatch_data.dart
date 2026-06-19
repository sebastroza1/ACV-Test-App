class SmartwatchData {
  const SmartwatchData({
    this.heartRateBpm,
    this.oxygenSaturation,
    this.systolicPressure,
    this.diastolicPressure,
    this.bodyTemperature,
    this.stepsToday,
    this.calories,
    this.distanceMeters,
    this.stressLevel,
    this.sleepSummary,
    this.accelerometerX,
    this.accelerometerY,
    this.accelerometerZ,
    this.gyroscopeX,
    this.gyroscopeY,
    this.gyroscopeZ,
    this.movementSource = 'No disponible',
    this.lastSync,
    this.lastUpdated,
    this.statusMessage,
  });

  final int? heartRateBpm;
  final double? oxygenSaturation;
  final int? systolicPressure;
  final int? diastolicPressure;
  final double? bodyTemperature;
  final int? stepsToday;
  final double? calories;
  final double? distanceMeters;
  final int? stressLevel;
  final String? sleepSummary;
  final double? accelerometerX;
  final double? accelerometerY;
  final double? accelerometerZ;
  final double? gyroscopeX;
  final double? gyroscopeY;
  final double? gyroscopeZ;
  final String movementSource;
  final DateTime? lastSync;
  final DateTime? lastUpdated;
  final String? statusMessage;

  SmartwatchData copyWith({
    int? heartRateBpm,
    double? oxygenSaturation,
    int? systolicPressure,
    int? diastolicPressure,
    double? bodyTemperature,
    int? stepsToday,
    double? calories,
    double? distanceMeters,
    int? stressLevel,
    String? sleepSummary,
    double? accelerometerX,
    double? accelerometerY,
    double? accelerometerZ,
    double? gyroscopeX,
    double? gyroscopeY,
    double? gyroscopeZ,
    String? movementSource,
    DateTime? lastSync,
    DateTime? lastUpdated,
    String? statusMessage,
  }) {
    return SmartwatchData(
      heartRateBpm: heartRateBpm ?? this.heartRateBpm,
      oxygenSaturation: oxygenSaturation ?? this.oxygenSaturation,
      systolicPressure: systolicPressure ?? this.systolicPressure,
      diastolicPressure: diastolicPressure ?? this.diastolicPressure,
      bodyTemperature: bodyTemperature ?? this.bodyTemperature,
      stepsToday: stepsToday ?? this.stepsToday,
      calories: calories ?? this.calories,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      stressLevel: stressLevel ?? this.stressLevel,
      sleepSummary: sleepSummary ?? this.sleepSummary,
      accelerometerX: accelerometerX ?? this.accelerometerX,
      accelerometerY: accelerometerY ?? this.accelerometerY,
      accelerometerZ: accelerometerZ ?? this.accelerometerZ,
      gyroscopeX: gyroscopeX ?? this.gyroscopeX,
      gyroscopeY: gyroscopeY ?? this.gyroscopeY,
      gyroscopeZ: gyroscopeZ ?? this.gyroscopeZ,
      movementSource: movementSource ?? this.movementSource,
      lastSync: lastSync ?? this.lastSync,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }
}
