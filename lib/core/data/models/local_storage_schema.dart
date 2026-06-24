/// Storage contract for the ACV FAST app.
///
/// Current implementation remains SharedPreferences-backed for compatibility,
/// but clinical/history data should be migrated behind repositories to a local
/// relational store (SQLite/Drift) using these entities and indexed by
/// userProfileId, createdAt, sessionId and module where applicable.
class LocalStorageSchema {
  const LocalStorageSchema._();

  static const String migrationV1CompletedKey = 'data_migration_v1_completed';
}

class UserProfileRecord {
  const UserProfileRecord({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.biologicalSex,
    required this.birthDate,
    this.runIdentifier,
    this.personalPhoneNumber,
    required this.habitsJson,
    required this.clinicalHistoryJson,
    this.medications,
    this.allergies,
    this.clinicalObservations,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String biologicalSex;
  final DateTime birthDate;
  final String? runIdentifier;
  final String? personalPhoneNumber;
  final String habitsJson;
  final String clinicalHistoryJson;
  final String? medications;
  final String? allergies;
  final String? clinicalObservations;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class EmergencyContactRecord {
  const EmergencyContactRecord({
    required this.id,
    required this.userProfileId,
    required this.name,
    required this.phoneNumber,
    this.relationship,
    required this.isPrimary,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userProfileId;
  final String name;
  final String phoneNumber;
  final String? relationship;
  final bool isPrimary;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class FastTestSessionRecord {
  const FastTestSessionRecord({
    required this.id,
    required this.userProfileId,
    required this.startedAt,
    this.completedAt,
    this.finalRiskScore,
    this.finalCategory,
    this.recommendationKey,
    required this.wasCompleted,
    required this.createdAt,
  });

  final String id;
  final String userProfileId;
  final DateTime startedAt;
  final DateTime? completedAt;
  final double? finalRiskScore;
  final String? finalCategory;
  final String? recommendationKey;
  final bool wasCompleted;
  final DateTime createdAt;
}

class FastModuleResultRecord {
  const FastModuleResultRecord({
    required this.id,
    required this.sessionId,
    required this.module,
    required this.internalScore,
    required this.riskScore,
    required this.visualStatus,
    this.qualityStatus,
    required this.skipped,
    required this.createdAt,
    this.metadataJson,
  });

  final String id;
  final String sessionId;
  final String module;
  final double internalScore;
  final double riskScore;
  final String visualStatus;
  final String? qualityStatus;
  final bool skipped;
  final DateTime createdAt;
  final String? metadataJson;
}

class AlertEventRecord {
  const AlertEventRecord({
    required this.id,
    required this.userProfileId,
    this.sessionId,
    this.cardioMeasurementId,
    required this.type,
    required this.severity,
    required this.message,
    this.locationText,
    required this.wasSmsSent,
    required this.wasNotificationShown,
    required this.createdAt,
  });

  final String id;
  final String userProfileId;
  final String? sessionId;
  final String? cardioMeasurementId;
  final String type;
  final String severity;
  final String message;
  final String? locationText;
  final bool wasSmsSent;
  final bool wasNotificationShown;
  final DateTime createdAt;
}
