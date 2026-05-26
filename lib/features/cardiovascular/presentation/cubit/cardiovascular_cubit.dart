import 'dart:developer';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/cardio_models.dart';
import '../../domain/repositories/cardio_repository.dart';
import '../../domain/services/cardio_rules_service.dart';

class CardiovascularState {
  CardiovascularState({this.history = const <CardioMeasurement>[], required this.settings});
  final List<CardioMeasurement> history;
  final CardioSettings settings;
  CardiovascularState copyWith({List<CardioMeasurement>? history, CardioSettings? settings}) =>
      CardiovascularState(history: history ?? this.history, settings: settings ?? this.settings);
}

class CardiovascularCubit extends Cubit<CardiovascularState> {
  CardiovascularCubit(this._repo, this._rules) : super(CardiovascularState(settings: _repo.loadSettings())) { loadHistory(); }
  final CardioRepository _repo;
  final CardioRulesService _rules;

  void loadHistory() => emit(state.copyWith(history: _repo.loadHistory()));

  String? validateEntry({int? s1, int? d1, int? hr1, int? s2, int? d2, int? hr2, required bool skipSecond}) {
    bool inRange(int v, int min, int max) => v >= min && v <= max;
    if ((s1 == null) != (d1 == null)) return 'Ingresa sistólica y diastólica para registrar presión arterial.';
    if ((s2 == null) != (d2 == null) && !skipSecond) return 'Ingresa sistólica y diastólica para registrar presión arterial.';
    if (s1 != null && d1 != null && s1 <= d1) return 'La presión sistólica debe ser mayor que la diastólica.';
    if (!skipSecond && s2 != null && d2 != null && s2 <= d2) return 'La presión sistólica debe ser mayor que la diastólica.';
    if (s1 != null && !inRange(s1, 70, 260) || d1 != null && !inRange(d1, 40, 160) ||
        s2 != null && !inRange(s2, 70, 260) || d2 != null && !inRange(d2, 40, 160) ||
        hr1 != null && !inRange(hr1, 30, 220) || hr2 != null && !inRange(hr2, 30, 220)) return 'El valor ingresado está fuera del rango esperado.';
    return null;
  }

  Future<CardioMeasurement> submit({int? s1, int? d1, int? hr1, int? s2, int? d2, int? hr2, required bool skipSecond, required String source, required String notes}) async {
    final bool secondFull = !skipSecond && s2 != null && d2 != null;
    final int? avgS = (s1 != null && d1 != null) ? (secondFull ? ((s1 + s2!) / 2).round() : s1) : null;
    final int? avgD = (s1 != null && d1 != null) ? (secondFull ? ((d1 + d2!) / 2).round() : d1) : null;
    final int? avgHr = hr1 == null ? null : (hr2 != null ? ((hr1 + hr2) / 2).round() : hr1);
    final bp = _rules.classifyBp(avgS, avgD);
    final hr = _rules.classifyHr(avgHr);
    final eval = _rules.evaluateCardiovascularStatus(bp: bp, hr: hr);
    log('cardio_bp_classified:$bp'); log('cardio_hr_classified:$hr'); if (eval.fastRecommended) log('cardio_fast_recommended');
    final m = CardioMeasurement(
      id: DateTime.now().microsecondsSinceEpoch.toString(), createdAt: DateTime.now(), period: 'manual',
      systolic1: s1, diastolic1: d1, heartRate1: hr1, systolic2: skipSecond ? null : s2, diastolic2: skipSecond ? null : d2, heartRate2: skipSecond ? null : hr2,
      averageSystolic: avgS, averageDiastolic: avgD, averageHeartRate: avgHr,
      source: source, notes: notes, bloodPressureCategory: bp, heartRateCategory: hr, cardiovascularStatus: eval.status, alertLevel: eval.alertLevel,
      fastRecommended: eval.fastRecommended, qualityFlag: (s1 == null || d1 == null) ? 'missing_bp' : (secondFull ? 'two_readings' : 'single_reading'),
    );
    await _repo.saveMeasurement(m); log('cardio_entry_saved'); loadHistory(); return m;
  }

  Future<void> deleteEntry(String id) => _repo.deleteMeasurement(id).then((_) => loadHistory());
  Future<void> saveSettings(CardioSettings s) async { await _repo.saveSettings(s); emit(state.copyWith(settings: s)); }
}
