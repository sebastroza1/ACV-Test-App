import '../entities/cardio_models.dart';

abstract class CardioRepository {
  List<CardioMeasurement> loadHistory({int? limit, DateTime? since});
  Future<void> saveMeasurement(CardioMeasurement measurement);
  Future<void> deleteMeasurement(String id);
  CardioSettings loadSettings();
  Future<void> saveSettings(CardioSettings settings);
}
