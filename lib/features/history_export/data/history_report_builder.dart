import '../../../../core/utils/fast_visual_preferences.dart';
import '../../../cardiovascular/domain/entities/cardio_models.dart';
import '../../../cardiovascular/domain/repositories/cardio_repository.dart';
import '../../../user_profile/domain/entities/user_profile.dart';
import '../../../user_profile/domain/repositories/user_profile_repository.dart';
import '../domain/entities/history_report_data.dart';

class HistoryReportBuilder {
  HistoryReportBuilder({
    required CardioRepository cardioRepository,
    required FastVisualPreferences fastVisualPreferences,
    required UserProfileRepository userProfileRepository,
  })  : _cardioRepository = cardioRepository,
        _fastVisualPreferences = fastVisualPreferences,
        _userProfileRepository = userProfileRepository;

  final CardioRepository _cardioRepository;
  final FastVisualPreferences _fastVisualPreferences;
  final UserProfileRepository _userProfileRepository;

  Future<HistoryReportData> build() async {
    final List<CardioMeasurement> cardio = _cardioRepository.loadHistory()
      ..sort((CardioMeasurement a, CardioMeasurement b) => b.createdAt.compareTo(a.createdAt));
    final List<FastHistoryRecord> fast = _fastVisualPreferences.loadHistory()
      ..sort((FastHistoryRecord a, FastHistoryRecord b) => b.createdAt.compareTo(a.createdAt));
    final List<FastFinalHistoryRecord> finals = _fastVisualPreferences.loadFinalHistory()
      ..sort((FastFinalHistoryRecord a, FastFinalHistoryRecord b) => b.createdAt.compareTo(a.createdAt));
    final UserProfile? profile = await _userProfileRepository.getProfile();
    return HistoryReportData(
      generatedAt: DateTime.now(),
      profile: profile,
      cardioMeasurements: cardio,
      fastModuleRecords: fast,
      fastFinalRecords: finals,
      fastSessions: buildFastSessions(fast, finals),
    );
  }

  static List<FastSessionReport> buildFastSessions(
    List<FastHistoryRecord> moduleRecords,
    List<FastFinalHistoryRecord> finalRecords,
  ) {
    final List<FastSessionReport> sessions = <FastSessionReport>[];
    final Set<FastHistoryRecord> usedRecords = <FastHistoryRecord>{};

    final Map<String, List<FastHistoryRecord>> bySession = <String, List<FastHistoryRecord>>{};
    for (final FastHistoryRecord record in moduleRecords) {
      final String? sessionId = record.sessionId;
      if (sessionId == null || sessionId.isEmpty) continue;
      (bySession[sessionId] ??= <FastHistoryRecord>[]).add(record);
    }

    for (final FastFinalHistoryRecord finalRecord in finalRecords.where((FastFinalHistoryRecord item) => item.sessionId != null && item.sessionId!.isNotEmpty)) {
      final List<FastHistoryRecord> records = bySession[finalRecord.sessionId] ?? <FastHistoryRecord>[];
      usedRecords.addAll(records);
      sessions.add(FastSessionReport(
        startedAt: _earliest(records, fallback: finalRecord.createdAt),
        sessionId: finalRecord.sessionId,
        records: records,
        finalRecord: finalRecord,
      ));
    }

    for (final MapEntry<String, List<FastHistoryRecord>> entry in bySession.entries) {
      if (sessions.any((FastSessionReport item) => item.sessionId == entry.key)) continue;
      usedRecords.addAll(entry.value);
      sessions.add(FastSessionReport(
        startedAt: _earliest(entry.value),
        sessionId: entry.key,
        records: entry.value,
      ));
    }

    // Backward compatibility: old final FAST records do not have sessionId.
    // Pair them only with module records captured close in time and mark those
    // sessions as estimated so the UI/PDF do not claim false precision.
    final List<FastHistoryRecord> legacyRecords = moduleRecords.where((FastHistoryRecord item) => !usedRecords.contains(item)).toList()
      ..sort((FastHistoryRecord a, FastHistoryRecord b) => a.createdAt.compareTo(b.createdAt));
    final List<FastFinalHistoryRecord> legacyFinals = finalRecords.where((FastFinalHistoryRecord item) => item.sessionId == null || item.sessionId!.isEmpty).toList()
      ..sort((FastFinalHistoryRecord a, FastFinalHistoryRecord b) => a.createdAt.compareTo(b.createdAt));

    for (final FastFinalHistoryRecord finalRecord in legacyFinals) {
      final DateTime start = finalRecord.createdAt.subtract(const Duration(minutes: 5));
      final DateTime end = finalRecord.createdAt.add(const Duration(minutes: 5));
      final List<FastHistoryRecord> nearby = legacyRecords
          .where((FastHistoryRecord record) => !record.createdAt.isBefore(start) && !record.createdAt.isAfter(end))
          .toList();
      for (final FastHistoryRecord record in nearby) {
        legacyRecords.remove(record);
      }
      sessions.add(FastSessionReport(
        startedAt: _earliest(nearby, fallback: finalRecord.createdAt),
        records: nearby,
        finalRecord: finalRecord,
        isEstimated: true,
      ));
    }

    for (final FastHistoryRecord record in legacyRecords) {
      sessions.add(FastSessionReport(
        startedAt: record.createdAt,
        records: <FastHistoryRecord>[record],
        isEstimated: true,
      ));
    }

    sessions.sort((FastSessionReport a, FastSessionReport b) => b.startedAt.compareTo(a.startedAt));
    return sessions;
  }

  static DateTime _earliest(List<FastHistoryRecord> records, {DateTime? fallback}) {
    if (records.isEmpty) return fallback ?? DateTime.now();
    return records.map((FastHistoryRecord item) => item.createdAt).reduce((DateTime a, DateTime b) => a.isBefore(b) ? a : b);
  }
}
