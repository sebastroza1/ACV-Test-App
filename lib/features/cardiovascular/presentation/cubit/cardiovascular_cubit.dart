import 'dart:developer';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/services/cardio_notification_service.dart';
import '../../domain/entities/cardio_models.dart';
import '../../domain/repositories/cardio_repository.dart';
import '../../domain/services/cardio_rules_service.dart';

class CardiovascularState {
  CardiovascularState({
    this.history = const <CardioMeasurement>[],
    this.fastHistory = const <FastHistoryEntry>[],
    required this.settings,
  });

  final List<CardioMeasurement> history;
  final List<FastHistoryEntry> fastHistory;
  final CardioSettings settings;

  CardiovascularState copyWith({
    List<CardioMeasurement>? history,
    List<FastHistoryEntry>? fastHistory,
    CardioSettings? settings,
  }) =>
      CardiovascularState(
        history: history ?? this.history,
        fastHistory: fastHistory ?? this.fastHistory,
        settings: settings ?? this.settings,
      );
}

class CardiovascularCubit extends Cubit<CardiovascularState> {
  CardiovascularCubit(this._repo, this._rules, [this._notificationService])
    : super(CardiovascularState(settings: _repo.loadSettings())) {
    loadHistory();
  }

  final CardioRepository _repo;
  final CardioRulesService _rules;
  final CardioNotificationService? _notificationService;

  void loadHistory() => emit(
    state.copyWith(
      history: _repo.loadHistory(),
      fastHistory: _repo.loadFastHistory(),
    ),
  );

  bool hasMeasurementToday({DateTime? now}) {
    final DateTime reference = now ?? DateTime.now();
    return state.history.any(
      (CardioMeasurement measurement) =>
          measurement.createdAt.year == reference.year &&
          measurement.createdAt.month == reference.month &&
          measurement.createdAt.day == reference.day,
    );
  }

  bool shouldShowHourlyEntryReminder({DateTime? now}) {
    if (hasMeasurementToday(now: now)) {
      return false;
    }
    final String? rawLastPrompt = state.settings.lastReminderPromptAtIso;
    if (rawLastPrompt == null) {
      return true;
    }
    final DateTime? lastPrompt = DateTime.tryParse(rawLastPrompt);
    if (lastPrompt == null) {
      return true;
    }
    final DateTime reference = now ?? DateTime.now();
    return reference.difference(lastPrompt).inMinutes >= 60;
  }

  Future<void> markEntryReminderShown({DateTime? now}) async {
    final CardioSettings updated = state.settings.copyWith(
      lastReminderPromptAtIso: (now ?? DateTime.now()).toIso8601String(),
    );
    await saveSettings(updated);
  }

  Future<void> ensureHourlyNotificationIfNeeded() async {
    if (hasMeasurementToday()) {
      await _notificationService?.cancelAll();
      return;
    }
    await _notificationService?.scheduleHourlyMissingEntryReminder();
  }

  String? validateEntry({
    int? s1,
    int? d1,
    int? hr1,
    int? s2,
    int? d2,
    int? hr2,
    required bool skipSecond,
  }) {
    bool inRange(int value, int min, int max) => value >= min && value <= max;

    if ((s1 == null) != (d1 == null)) {
      return 'cardio_error_bp_pair';
    }
    if ((s2 == null) != (d2 == null) && !skipSecond) {
      return 'cardio_error_bp_pair';
    }
    if (s1 != null && d1 != null && s1 <= d1) {
      return 'cardio_error_systolic_higher';
    }
    if (!skipSecond && s2 != null && d2 != null && s2 <= d2) {
      return 'cardio_error_systolic_higher';
    }

    if (s1 != null && !inRange(s1, 70, 260) ||
        d1 != null && !inRange(d1, 40, 160) ||
        s2 != null && !inRange(s2, 70, 260) ||
        d2 != null && !inRange(d2, 40, 160) ||
        hr1 != null && !inRange(hr1, 30, 220) ||
        hr2 != null && !inRange(hr2, 30, 220)) {
      return 'cardio_error_range';
    }

    return null;
  }

  Future<CardioMeasurement> submit({
    int? s1,
    int? d1,
    int? hr1,
    int? s2,
    int? d2,
    int? hr2,
    required bool skipSecond,
    required String source,
    required String notes,
  }) async {
    final bool secondComplete = !skipSecond && s2 != null && d2 != null;

    final int? averageSystolic =
        (s1 != null && d1 != null)
            ? (secondComplete ? ((s1 + s2!) / 2).round() : s1)
            : null;
    final int? averageDiastolic =
        (s1 != null && d1 != null)
            ? (secondComplete ? ((d1 + d2!) / 2).round() : d1)
            : null;
    final int? averageHeartRate =
        hr1 == null ? null : (hr2 != null ? ((hr1 + hr2) / 2).round() : hr1);

    final BloodPressureCategory bp = _rules.classifyBp(averageSystolic, averageDiastolic);
    final HeartRateCategory hr = _rules.classifyHr(averageHeartRate);
    final evaluation = _rules.evaluateCardiovascularStatus(bp: bp, hr: hr);

    log('cardio_bp_classified:$bp');
    log('cardio_hr_classified:$hr');
    if (evaluation.fastRecommended) {
      log('cardio_fast_recommended');
    }

    final CardioMeasurement measurement = CardioMeasurement(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      createdAt: DateTime.now(),
      period: 'manual',
      systolic1: s1,
      diastolic1: d1,
      heartRate1: hr1,
      systolic2: skipSecond ? null : s2,
      diastolic2: skipSecond ? null : d2,
      heartRate2: skipSecond ? null : hr2,
      averageSystolic: averageSystolic,
      averageDiastolic: averageDiastolic,
      averageHeartRate: averageHeartRate,
      source: source,
      notes: notes,
      bloodPressureCategory: bp,
      heartRateCategory: hr,
      cardiovascularStatus: evaluation.status,
      alertLevel: evaluation.alertLevel,
      fastRecommended: evaluation.fastRecommended,
      qualityFlag:
          (s1 == null || d1 == null)
              ? 'missing_bp'
              : (secondComplete ? 'two_readings' : 'single_reading'),
    );

    await _repo.saveMeasurement(measurement);
    await _notificationService?.cancelAll();
    log('cardio_entry_saved');
    loadHistory();
    return measurement;
  }

  Future<void> deleteEntry(String id) async {
    await _repo.deleteMeasurement(id);
    loadHistory();
  }

  Future<void> saveSettings(CardioSettings settings) async {
    await _repo.saveSettings(settings);
    emit(state.copyWith(settings: settings));
  }
}
