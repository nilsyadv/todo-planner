import 'dart:async';

import '../../features/tasks/domain/daily_summary.dart';
import '../../features/tasks/domain/task.dart' show Task;
import 'reminder_scheduler.dart';

/// Reminders ring (alarm) or just notify, by the user's setting.
///
/// The other kind is always emptied, so switching the setting never leaves
/// the old reminders behind (no doubles).
class ModeSwitchingReminderScheduler implements ReminderScheduler {
  ModeSwitchingReminderScheduler({
    required this.alarm,
    required this.notification,
    required this.alarmMode,
  });

  final ReminderScheduler alarm;
  final ReminderScheduler notification;
  final bool Function() alarmMode;

  @override
  Future<void> init({void Function(String taskId)? onTap}) async {
    // The alarm scheduler initializes the notification plugin too.
    await alarm.init(onTap: onTap);
  }

  @override
  Future<String?> launchTaskId() => notification.launchTaskId();

  @override
  Future<void> sync(List<Task> tasks) async {
    if (alarmMode()) {
      await notification.sync(const []);
      await alarm.sync(tasks);
    } else {
      await alarm.sync(const []);
      await notification.sync(tasks);
    }
  }

  // Summaries are quiet notifications whatever the reminder mode is.
  @override
  Future<void> syncSummaries(List<SummaryNotification> plan) =>
      notification.syncSummaries(plan);

  @override
  Future<ReminderPermissions> permissions() => notification.permissions();

  @override
  Future<bool> requestNotificationPermission() =>
      notification.requestNotificationPermission();

  @override
  Future<void> requestExactAlarmPermission() =>
      notification.requestExactAlarmPermission();

  @override
  Stream<List<RingingAlarm>> get ringing => alarm.ringing;

  @override
  Future<void> stopAlarm(int id) => alarm.stopAlarm(id);

  @override
  Future<void> snoozeAlarm(int id, Duration by) => alarm.snoozeAlarm(id, by);
}
