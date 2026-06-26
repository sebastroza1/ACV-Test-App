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
    this.sessionId,
    this.internalScore,
    this.riskScore,
    this.qualityStatus,
    this.skipped = false,
    this.metadataJson,
  });

  final FastModule module;
  /// Backward-compatible FAST visual risk score. Higher means greater suspicion.
  final double score;
  final DateTime createdAt;
  final FastVisualStatus? visualStatus;
  final String? sessionId;
  final double? internalScore;
  final double? riskScore;
  final String? qualityStatus;
  final bool skipped;
  final Map<String, dynamic>? metadataJson;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'module': module.name,
        'score': score,
        'createdAt': createdAt.toIso8601String(),
        if (visualStatus != null) 'visualStatus': visualStatus!.name,
        if (sessionId != null) 'sessionId': sessionId,
        if (internalScore != null) 'internalScore': internalScore,
        'riskScore': riskScore ?? score,
        if (qualityStatus != null) 'qualityStatus': qualityStatus,
        'skipped': skipped,
        if (metadataJson != null) 'metadataJson': metadataJson,
      };

  static FastHistoryRecord fromJson(Map<String, dynamic> json) => FastHistoryRecord(
        module: FastModule.values.byName(json['module'] as String? ?? 'face'),
        score: (json['score'] as num? ?? 0).toDouble(),
        createdAt: DateTime.parse(json['createdAt'] as String),
        visualStatus: json['visualStatus'] == null ? null : FastVisualStatus.values.byName(json['visualStatus'] as String),
        sessionId: json['sessionId'] as String?,
        internalScore: (json['internalScore'] as num?)?.toDouble(),
        riskScore: (json['riskScore'] as num?)?.toDouble(),
        qualityStatus: json['qualityStatus'] as String?,
        skipped: json['skipped'] as bool? ?? false,
        metadataJson: json['metadataJson'] is Map<String, dynamic> ? json['metadataJson'] as Map<String, dynamic> : null,
      );
}

class FastFinalHistoryRecord {
  const FastFinalHistoryRecord({
    required this.finalScore,
    required this.category,
    required this.createdAt,
    this.fastAlertCount,
    this.alteredModules = const <String>[],
    this.alertAction,
    this.hasCardioContext = false,
    this.omittedModules = const <String>[],
    this.sessionId,
  });

  final double finalScore;
  final String category;
  final DateTime createdAt;
  final int? fastAlertCount;
  final List<String> alteredModules;
  final String? alertAction;
  final bool hasCardioContext;
  final List<String> omittedModules;
  final String? sessionId;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'finalScore': finalScore,
        'category': category,
        'createdAt': createdAt.toIso8601String(),
        if (fastAlertCount != null) 'fastAlertCount': fastAlertCount,
        'alteredModules': alteredModules,
        if (alertAction != null) 'alertAction': alertAction,
        'hasCardioContext': hasCardioContext,
        'omittedModules': omittedModules,
        if (sessionId != null) 'sessionId': sessionId,
      };

  static FastFinalHistoryRecord fromJson(Map<String, dynamic> json) => FastFinalHistoryRecord(
        finalScore: (json['finalScore'] as num? ?? 0).toDouble(),
        category: json['category'] as String? ?? 'result_low',
        createdAt: DateTime.parse(json['createdAt'] as String),
        fastAlertCount: json['fastAlertCount'] as int?,
        alteredModules: (json['alteredModules'] as List<dynamic>? ?? const <dynamic>[]).whereType<String>().toList(),
        alertAction: json['alertAction'] as String?,
        hasCardioContext: json['hasCardioContext'] as bool? ?? false,
        omittedModules: (json['omittedModules'] as List<dynamic>? ?? const <dynamic>[]).whereType<String>().toList(),
        sessionId: json['sessionId'] as String?,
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

  Future<void> recordScore(
    FastModule module,
    double score, {
    FastVisualStatus? visualStatus,
    String? sessionId,
    double? internalScore,
    double? riskScore,
    String? qualityStatus,
    bool skipped = false,
    Map<String, dynamic>? metadataJson,
  }) async {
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
      sessionId: sessionId,
      internalScore: internalScore?.clamp(0, 100).toDouble(),
      riskScore: (riskScore ?? score).clamp(0, 100).toDouble(),
      qualityStatus: qualityStatus,
      skipped: skipped,
      metadataJson: metadataJson,
    ));
  }


  Future<void> recordCompleteFastResult({
    required Map<FastModule, FastHistoryRecord> moduleRecords,
    required double finalScore,
    required String category,
    int? fastAlertCount,
    List<String> alteredModules = const <String>[],
    String? alertAction,
    bool hasCardioContext = false,
    List<String> omittedModules = const <String>[],
    String? sessionId,
  }) async {
    _resetIfNewDay();
    final DateTime now = DateTime.now();
    final List<String> recordSessionIds = moduleRecords.values.map((FastHistoryRecord item) => item.sessionId).whereType<String>().toList();
    final String? effectiveSessionId = sessionId ?? (recordSessionIds.isEmpty ? null : recordSessionIds.first);
    final List<FastHistoryRecord> history = loadHistory();
    for (final FastHistoryRecord source in moduleRecords.values) {
      final FastVisualStatus next = source.visualStatus ?? statusForScore(source.score);
      if (!source.skipped) {
        final FastVisualStatus current = _read(source.module);
        if (next.index > current.index) {
          await _preferences.setInt('$_prefix${source.module.name}', next.index);
        }
      }
      history.add(FastHistoryRecord(
        module: source.module,
        score: source.score.clamp(0, 100).toDouble(),
        createdAt: now,
        visualStatus: next,
        sessionId: source.sessionId ?? effectiveSessionId,
        internalScore: source.internalScore?.clamp(0, 100).toDouble(),
        riskScore: (source.riskScore ?? source.score).clamp(0, 100).toDouble(),
        qualityStatus: source.qualityStatus,
        skipped: source.skipped,
        metadataJson: source.metadataJson,
      ));
    }
    await _preferences.setStringList(
      _historyKey,
      history.map((FastHistoryRecord item) => jsonEncode(item.toJson())).toList(),
    );
    await recordFinalResult(
      finalScore: finalScore,
      category: category,
      fastAlertCount: fastAlertCount,
      alteredModules: alteredModules,
      alertAction: alertAction,
      hasCardioContext: hasCardioContext,
      omittedModules: omittedModules,
      sessionId: effectiveSessionId,
    );
  }

  List<FastHistoryRecord> loadHistory({int? limit, DateTime? since}) {
    final List<String> raw = _preferences.getStringList(_historyKey) ?? <String>[];
    final List<FastHistoryRecord> records = raw
        .map((String item) => FastHistoryRecord.fromJson(jsonDecode(item) as Map<String, dynamic>))
        .where((FastHistoryRecord record) => since == null || !record.createdAt.isBefore(since))
        .toList()
      ..sort((FastHistoryRecord a, FastHistoryRecord b) => a.createdAt.compareTo(b.createdAt));
    if (limit == null || records.length <= limit) return records;
    return records.sublist(records.length - limit);
  }

  List<FastFinalHistoryRecord> loadFinalHistory({int? limit, DateTime? since}) {
    final List<String> raw = _preferences.getStringList(_finalHistoryKey) ?? <String>[];
    final List<FastFinalHistoryRecord> records = raw
        .map((String item) => FastFinalHistoryRecord.fromJson(jsonDecode(item) as Map<String, dynamic>))
        .where((FastFinalHistoryRecord record) => since == null || !record.createdAt.isBefore(since))
        .toList()
      ..sort((FastFinalHistoryRecord a, FastFinalHistoryRecord b) => a.createdAt.compareTo(b.createdAt));
    if (limit == null || records.length <= limit) return records;
    return records.sublist(records.length - limit);
  }

  Future<void> recordFinalResult({
    required double finalScore,
    required String category,
    int? fastAlertCount,
    List<String> alteredModules = const <String>[],
    String? alertAction,
    bool hasCardioContext = false,
    List<String> omittedModules = const <String>[],
    String? sessionId,
  }) async {
    final FastFinalHistoryRecord record = FastFinalHistoryRecord(
      finalScore: finalScore.clamp(0, 100).toDouble(),
      category: category,
      createdAt: DateTime.now(),
      fastAlertCount: fastAlertCount,
      alteredModules: alteredModules,
      alertAction: alertAction,
      hasCardioContext: hasCardioContext,
      omittedModules: omittedModules,
      sessionId: sessionId,
    );
    final List<FastFinalHistoryRecord> history = loadFinalHistory();
    if (history.any((FastFinalHistoryRecord item) =>
        item.category == record.category &&
        item.finalScore == record.finalScore &&
        item.sessionId == record.sessionId &&
        record.createdAt.difference(item.createdAt).abs() < const Duration(minutes: 1))) {
      return;
    }
    history.add(record);
    await _preferences.setStringList(
      _finalHistoryKey,
      history.map((FastFinalHistoryRecord item) => jsonEncode(item.toJson())).toList(),
    );
  }

  Future<void> updateLatestFinalAlertAction({
    required double finalScore,
    required String category,
    required String alertAction,
  }) async {
    final List<FastFinalHistoryRecord> history = loadFinalHistory();
    if (history.isEmpty) return;
    int? matchIndex;
    for (int index = history.length - 1; index >= 0; index--) {
      final FastFinalHistoryRecord item = history[index];
      if (item.category == category && item.finalScore == finalScore.clamp(0, 100).toDouble()) {
        matchIndex = index;
        break;
      }
    }
    matchIndex ??= history.length - 1;
    final FastFinalHistoryRecord current = history[matchIndex];
    history[matchIndex] = FastFinalHistoryRecord(
      finalScore: current.finalScore,
      category: current.category,
      createdAt: current.createdAt,
      fastAlertCount: current.fastAlertCount,
      alteredModules: current.alteredModules,
      alertAction: alertAction,
      hasCardioContext: current.hasCardioContext,
      omittedModules: current.omittedModules,
      sessionId: current.sessionId,
    );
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
