import '../../../../core/utils/fast_visual_preferences.dart';
import '../../../cardiovascular/domain/entities/cardio_models.dart';
import '../../../user_profile/domain/entities/user_profile.dart';

class HistoryReportData {
  const HistoryReportData({
    required this.generatedAt,
    required this.cardioMeasurements,
    required this.fastModuleRecords,
    required this.fastFinalRecords,
    required this.fastSessions,
    this.profile,
  });

  final DateTime generatedAt;
  final UserProfile? profile;
  final List<CardioMeasurement> cardioMeasurements;
  final List<FastHistoryRecord> fastModuleRecords;
  final List<FastFinalHistoryRecord> fastFinalRecords;
  final List<FastSessionReport> fastSessions;

  DateTime? get firstRecordAt {
    final List<DateTime> dates = <DateTime>[
      ...cardioMeasurements.map((CardioMeasurement item) => item.createdAt),
      ...fastModuleRecords.map((FastHistoryRecord item) => item.createdAt),
      ...fastFinalRecords.map((FastFinalHistoryRecord item) => item.createdAt),
    ]..sort();
    return dates.isEmpty ? null : dates.first;
  }

  DateTime? get lastRecordAt {
    final List<DateTime> dates = <DateTime>[
      ...cardioMeasurements.map((CardioMeasurement item) => item.createdAt),
      ...fastModuleRecords.map((FastHistoryRecord item) => item.createdAt),
      ...fastFinalRecords.map((FastFinalHistoryRecord item) => item.createdAt),
    ]..sort();
    return dates.isEmpty ? null : dates.last;
  }
}

class FastSessionReport {
  const FastSessionReport({
    required this.startedAt,
    required this.records,
    this.finalRecord,
    this.sessionId,
    this.isEstimated = false,
  });

  final DateTime startedAt;
  final String? sessionId;
  final bool isEstimated;
  final List<FastHistoryRecord> records;
  final FastFinalHistoryRecord? finalRecord;

  FastHistoryRecord? recordFor(FastModule module) {
    final List<FastHistoryRecord> matches = records.where((FastHistoryRecord item) => item.module == module).toList()
      ..sort((FastHistoryRecord a, FastHistoryRecord b) => b.createdAt.compareTo(a.createdAt));
    return matches.isEmpty ? null : matches.first;
  }
}
