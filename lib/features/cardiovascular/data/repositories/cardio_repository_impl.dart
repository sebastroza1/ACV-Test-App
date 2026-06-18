import '../../domain/entities/cardio_models.dart';
import '../../domain/repositories/cardio_repository.dart';
import '../datasources/cardio_local_data_source.dart';

class CardioRepositoryImpl implements CardioRepository {
  CardioRepositoryImpl(this._local);
  final CardioLocalDataSource _local;

  @override
  Future<void> deleteMeasurement(String id) async {
    final List<CardioMeasurement> data = _local.loadHistory()..removeWhere((e) => e.id == id);
    await _local.saveHistory(data);
  }

  @override
  List<CardioMeasurement> loadHistory() => _local.loadHistory()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  List<FastHistoryEntry> loadFastHistory() => _local.loadFastHistory()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  CardioSettings loadSettings() => _local.loadSettings();

  @override
  Future<void> saveMeasurement(CardioMeasurement measurement) async {
    final List<CardioMeasurement> data = _local.loadHistory()..add(measurement);
    await _local.saveHistory(data);
  }

  @override
  Future<void> saveFastHistoryEntry(FastHistoryEntry entry) async {
    final List<FastHistoryEntry> data = _local.loadFastHistory()..add(entry);
    await _local.saveFastHistory(data);
  }

  @override
  Future<void> saveSettings(CardioSettings settings) => _local.saveSettings(settings);
}
