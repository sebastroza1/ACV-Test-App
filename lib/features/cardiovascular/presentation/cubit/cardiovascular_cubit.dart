import 'package:bloc/bloc.dart';

import '../../domain/entities/cardio_models.dart';
import '../../domain/repositories/cardio_repository.dart';
import '../../domain/services/cardio_rules_service.dart';

class CardiovascularState {
  const CardiovascularState({this.latest, this.history = const <CardioMeasurement>[], this.settings, this.error});
  final CardioMeasurement? latest;
  final List<CardioMeasurement> history;
  final CardioSettings? settings;
  final String? error;
}

class CardiovascularCubit extends Cubit<CardiovascularState> {
  CardiovascularCubit(this._repo, this._rules) : super(const CardiovascularState());
  final CardioRepository _repo;
  final CardioRulesService _rules;

  Future<void> load() async => emit(CardiovascularState(latest: await _repo.getLatestTodayMeasurement(), history: await _repo.loadHistory(), settings: await _repo.loadSettings()));

  Future<CardioMeasurement> saveMeasurement({required CardioMeasurementPeriod period, int? s1, int? d1, int? hr1, int? s2, int? d2, int? hr2, required String source, String notes = ''}) async {
    final avgS = (s1 != null && s2 != null) ? ((s1 + s2) / 2).round() : s1;
    final avgD = (d1 != null && d2 != null) ? ((d1 + d2) / 2).round() : d1;
    final avgHr = (hr1 != null && hr2 != null) ? ((hr1 + hr2) / 2).round() : hr1;
    final bp = _rules.classifyBloodPressure(avgS, avgD);
    final hr = _rules.classifyHeartRate(avgHr);
    final eval = _rules.evaluateCardiovascularStatus(bp: bp, hr: hr);
    final quality = s1 == null || d1 == null ? 'missing_bp' : ((s2 != null && d2 != null && hr2 != null) ? 'two_readings' : 'single_reading');
    final m = CardioMeasurement(id: DateTime.now().microsecondsSinceEpoch.toString(), createdAt: DateTime.now(), dateKey: _rules.dateKey(DateTime.now()), period: period, systolic1: s1, diastolic1: d1, heartRate1: hr1, systolic2: s2, diastolic2: d2, heartRate2: hr2, averageSystolic: avgS, averageDiastolic: avgD, averageHeartRate: avgHr, source: source, notes: notes, bloodPressureCategory: bp, heartRateCategory: hr, cardiovascularStatus: eval.status, alertLevel: eval.alertLevel, fastRecommended: eval.fastRecommended, skipped: false, qualityFlag: quality);
    await _repo.saveMeasurement(m);
    await load();
    return m;
  }
}
