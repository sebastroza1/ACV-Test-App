import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

enum FastModule { face, arm, speech }

enum FastVisualStatus { none, healthy, suspicion, highRisk }

class FastDailyVisualState {
  const FastDailyVisualState({
    this.face = FastVisualStatus.none,
    this.arm = FastVisualStatus.none,
    this.speech = FastVisualStatus.none,
  });

  final FastVisualStatus face;
  final FastVisualStatus arm;
  final FastVisualStatus speech;

  FastVisualStatus statusFor(FastModule module) => switch (module) {
        FastModule.face => face,
        FastModule.arm => arm,
        FastModule.speech => speech,
      };
}

class FastHistoryRecord {
  const FastHistoryRecord({
    required this.module,
    required this.score,
    required this.createdAt,
    this.visualStatus,
  });

  final FastModule module;
  final double score;
  final DateTime createdAt;
  final FastVisualStatus? visualStatus;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'module': module.name,
        'score': score,
        'createdAt': createdAt.toIso8601String(),
        if (visualStatus != null) 'visualStatus': visualStatus!.name,
      };

  static FastHistoryRecord fromJson(Map<String, dynamic> json) => FastHistoryRecord(
        module: FastModule.values.byName(json['module'] as String? ?? 'face'),
        score: (json['score'] as num? ?? 0).toDouble(),
        createdAt: DateTime.parse(json['createdAt'] as String),
        visualStatus: json['visualStatus'] == null ? null : FastVisualStatus.values.byName(json['visualStatus'] as String),
      );
}

class FastFinalHistoryRecord {
  const FastFinalHistoryRecord({
    required this.finalScore,
    required this.category,
    required this.createdAt,
  });

  final double finalScore;
  final String category;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'finalScore': finalScore,
        'category': category,
        'createdAt': createdAt.toIso8601String(),
      };

  static FastFinalHistoryRecord fromJson(Map<String, dynamic> json) => FastFinalHistoryRecord(
        finalScore: (json['finalScore'] as num? ?? 0).toDouble(),
        category: json['category'] as String? ?? 'result_low',
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class FastVisualPreferences {
  FastVisualPreferences(this._preferences);

  final SharedPreferences _preferences;

  static const String _consentKey = 'fast_consent_accepted';
  static const String _dateKey = 'fast_visual_state_date';
  static const String _prefix = 'fast_visual_status_';
  static const String _historyKey = 'fast_history_v1';
  static const String _finalHistoryKey = 'fast_final_history_v1';

  bool get hasConsent => _preferences.getBool(_consentKey) ?? false;

  Future<void> setConsent(bool value) => _preferences.setBool(_consentKey, value);

  FastDailyVisualState loadDailyState() {
    _resetIfNewDay();
    return FastDailyVisualState(
      face: _read(FastModule.face),
      arm: _read(FastModule.arm),
      speech: _read(FastModule.speech),
    );
  }

  Future<void> recordScore(FastModule module, double score, {FastVisualStatus? visualStatus}) async {
    _resetIfNewDay();
    final FastVisualStatus next = visualStatus ?? statusForScore(score);
    final FastVisualStatus current = _read(module);
    if (next.index > current.index) {
      await _preferences.setInt('$_prefix${module.name}', next.index);
    }
    await _appendHistory(FastHistoryRecord(
      module: module,
      score: score.clamp(0, 100).toDouble(),
      createdAt: DateTime.now(),
      visualStatus: next,
    ));
  }

  List<FastHistoryRecord> loadHistory() {
    final List<String> raw = _preferences.getStringList(_historyKey) ?? <String>[];
    return raw
        .map((String item) => FastHistoryRecord.fromJson(jsonDecode(item) as Map<String, dynamic>))
        .toList()
      ..sort((FastHistoryRecord a, FastHistoryRecord b) => a.createdAt.compareTo(b.createdAt));
  }

  List<FastFinalHistoryRecord> loadFinalHistory() {
    final List<String> raw = _preferences.getStringList(_finalHistoryKey) ?? <String>[];
    return raw
        .map((String item) => FastFinalHistoryRecord.fromJson(jsonDecode(item) as Map<String, dynamic>))
        .toList()
      ..sort((FastFinalHistoryRecord a, FastFinalHistoryRecord b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<void> recordFinalResult({required double finalScore, required String category}) async {
    final FastFinalHistoryRecord record = FastFinalHistoryRecord(
      finalScore: finalScore.clamp(0, 100).toDouble(),
      category: category,
      createdAt: DateTime.now(),
    );
    final List<FastFinalHistoryRecord> history = loadFinalHistory();
    if (history.any((FastFinalHistoryRecord item) =>
        item.category == record.category &&
        item.finalScore == record.finalScore &&
        record.createdAt.difference(item.createdAt).abs() < const Duration(minutes: 1))) {
      return;
    }
    history.add(record);
    await _preferences.setStringList(
      _finalHistoryKey,
      history.map((FastFinalHistoryRecord item) => jsonEncode(item.toJson())).toList(),
    );
  }

  Future<void> _appendHistory(FastHistoryRecord record) async {
    final List<FastHistoryRecord> history = loadHistory();
    if (history.any((FastHistoryRecord item) =>
        item.module == record.module &&
        item.score == record.score &&
        item.visualStatus == record.visualStatus &&
        record.createdAt.difference(item.createdAt).abs() < const Duration(minutes: 1))) {
      return;
    }
    history.add(record);
    await _preferences.setStringList(
      _historyKey,
      history.map((FastHistoryRecord item) => jsonEncode(item.toJson())).toList(),
    );
  }

  FastVisualStatus statusForScore(double score) {
    final double normalized = score.clamp(0, 100).toDouble();
    if (normalized >= 70) return FastVisualStatus.highRisk;
    if (normalized >= 40) return FastVisualStatus.suspicion;
    return FastVisualStatus.healthy;
  }

  FastVisualStatus _read(FastModule module) {
    final int value = _preferences.getInt('$_prefix${module.name}') ?? 0;
    return FastVisualStatus.values[value.clamp(0, FastVisualStatus.values.length - 1)];
  }

  void _resetIfNewDay() {
    final DateTime now = DateTime.now();
    final String today = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    if (_preferences.getString(_dateKey) == today) return;
    for (final FastModule module in FastModule.values) {
      _preferences.remove('$_prefix${module.name}');
    }
    _preferences.setString(_dateKey, today);
  }
}

enum FastFlowMode { complete, standalone }
