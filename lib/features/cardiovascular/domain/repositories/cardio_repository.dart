import '../entities/cardio_models.dart';

abstract class CardioRepository {
  Future<void> saveMeasurement(CardioMeasurement measurement);
  Future<List<CardioMeasurement>> loadHistory();
  Future<List<CardioMeasurement>> loadTodayMeasurements();
  Future<CardioMeasurement?> getLatestTodayMeasurement();
  Future<CardioMeasurement?> getMeasurementForPeriod(String dateKey, CardioMeasurementPeriod period);
  Future<void> saveSkippedPeriod(String dateKey, CardioMeasurementPeriod period);
  Future<void> saveSettings(CardioSettings settings);
  Future<CardioSettings> loadSettings();
  Future<void> deleteMeasurement(String id);
}
