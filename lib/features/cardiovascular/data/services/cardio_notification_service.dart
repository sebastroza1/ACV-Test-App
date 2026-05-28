import 'dart:developer';

/// Pending integration: real local notifications are not wired yet in this repository.
/// TODO: integrate flutter_local_notifications + timezone + runtime permissions.
class CardioNotificationService {
  Future<void> initialize() async {
    log('cardio_notification_pending_integration_initialize');
  }

  Future<bool> requestPermissions() async {
    log('cardio_notification_permission_denied');
    return false;
  }

  Future<int> scheduleNormalMode() async {
    log('cardio_notification_pending_integration_schedule_normal');
    return 0;
  }

  Future<int> scheduleFollowUpMode() async {
    log('cardio_notification_pending_integration_schedule_followup');
    return 0;
  }

  Future<int> scheduleIntensive7DayMode() async {
    log('cardio_notification_pending_integration_schedule_intensive');
    return 0;
  }

  Future<void> cancelAll() async {
    log('cardio_notification_cancelled');
  }

  Future<void> snooze15Minutes() async {
    log('cardio_notification_pending_integration_snooze');
  }

  void openEntryFromNotification() {
    log('cardio_notification_opened');
  }
}
