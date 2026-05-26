import 'package:acv_test_app/features/cardiovascular/data/datasources/cardio_local_datasource.dart';
import 'package:acv_test_app/features/cardiovascular/data/repositories/cardio_repository_impl.dart';
import 'package:acv_test_app/features/cardiovascular/domain/entities/cardio_models.dart';
import 'package:acv_test_app/features/cardiovascular/domain/services/cardio_rules_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('saveSkippedPeriod guarda skipped true', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = CardioRepositoryImpl(CardioLocalDataSource(await SharedPreferences.getInstance()), CardioRulesService());
    await repo.saveSkippedPeriod('2026-01-01', CardioMeasurementPeriod.morning);
    final m = await repo.getMeasurementForPeriod('2026-01-01', CardioMeasurementPeriod.morning);
    expect(m, isNotNull);
    expect(m!.skipped, true);
  });

  test('getMeasurementForPeriod encuentra correcto', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = CardioRepositoryImpl(CardioLocalDataSource(await SharedPreferences.getInstance()), CardioRulesService());
    await repo.saveMeasurement(CardioMeasurement(id:'1',createdAt:DateTime.now(),dateKey:'2026-01-01',period:CardioMeasurementPeriod.evening,source:'x',notes:'',bloodPressureCategory:BloodPressureCategory.notRecorded,heartRateCategory:HeartRateCategory.notRecorded,cardiovascularStatus:CardiovascularStatus.notRecorded,alertLevel:AlertLevel.neutral,fastRecommended:false,skipped:false,qualityFlag:'single_reading'));
    final m = await repo.getMeasurementForPeriod('2026-01-01', CardioMeasurementPeriod.evening);
    expect(m?.id, '1');
  });
}
