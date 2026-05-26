import '../../domain/entities/cardio_models.dart';
import '../../domain/repositories/cardio_repository.dart';
import '../../domain/services/cardio_rules_service.dart';
import '../datasources/cardio_local_datasource.dart';

class CardioRepositoryImpl implements CardioRepository {
  CardioRepositoryImpl(this._ds, this._rules);
  final CardioLocalDataSource _ds;
  final CardioRulesService _rules;

  @override
  Future<void> saveMeasurement(CardioMeasurement measurement) async {
    final List<CardioMeasurement> all = await _ds.loadAll();
    all.removeWhere((e) => e.id == measurement.id);
    all.insert(0, measurement);
    await _ds.saveAll(all);
  }
  @override
  Future<List<CardioMeasurement>> loadHistory() => _ds.loadAll();
  @override
  Future<List<CardioMeasurement>> loadTodayMeasurements() async {
    final String key = _rules.dateKey(DateTime.now());
    return (await _ds.loadAll()).where((e) => e.dateKey == key).toList();
  }
  @override
  Future<CardioMeasurement?> getLatestTodayMeasurement() async {
    final today = await loadTodayMeasurements();
    return today.isEmpty ? null : today.first;
  }
  @override
  Future<CardioMeasurement?> getMeasurementForPeriod(String dateKey, CardioMeasurementPeriod period) async {
    final all = await _ds.loadAll();
    for (final m in all) {
      if (m.dateKey == dateKey && m.period == period) return m;
    }
    return null;
  }
  @override
  Future<void> saveSkippedPeriod(String dateKey, CardioMeasurementPeriod period) async {
    final skipped = CardioMeasurement(
      id: 'skip_${DateTime.now().microsecondsSinceEpoch}',
      createdAt: DateTime.now(),
      dateKey: dateKey,
      period: period,
      source: 'not_specified',
      notes: '',
      bloodPressureCategory: BloodPressureCategory.notRecorded,
      heartRateCategory: HeartRateCategory.notRecorded,
      cardiovascularStatus: CardiovascularStatus.notRecorded,
      alertLevel: AlertLevel.neutral,
      fastRecommended: false,
      skipped: true,
      qualityFlag: 'skipped',
    );
    await saveMeasurement(skipped);
  }
  @override
  Future<void> saveSettings(CardioSettings settings) => _ds.saveSettings(settings);
  @override
  Future<CardioSettings> loadSettings() => _ds.loadSettings();
  @override
  Future<void> deleteMeasurement(String id) async {
    final all = await _ds.loadAll();
    all.removeWhere((e) => e.id == id);
    await _ds.saveAll(all);
  }
}
