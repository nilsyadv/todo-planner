import '../../features/tasks/domain/daily_summary.dart';
import '../../features/tasks/domain/task.dart';

class ReminderPermissions {
  const ReminderPermissions({
    required this.notificationsEnabled,
    required this.exactAlarmsAllowed,
  });

  /// User can see notifications at all.
  final bool notificationsEnabled;

  /// Android 12+: reminders fire on time. When false they still fire, but
  /// the system may delay them by several minutes.
  final bool exactAlarmsAllowed;
}

/// An alarm that is ringing right now.
class RingingAlarm {
  const RingingAlarm({
    required this.id,
    required this.title,
    required this.body,
    this.taskId,
    this.occurrenceMs,
    this.recurring = false,
  });

  final int id;
  final String title;
  final String body;

  /// The task it is about. Null for alarms this app did not make.
  final String? taskId;

  /// Which occurrence (epoch millis of its due time), for repeating tasks.
  final int? occurrenceMs;
  final bool recurring;
}

abstract interface class ReminderScheduler {
  /// [onTap] receives the task id of a tapped notification.
  Future<void> init({void Function(String taskId)? onTap});

  /// Task id of the notification that cold-started the app, if any.
  Future<String?> launchTaskId();

  /// Replaces all pending reminders with the ones [tasks] call for.
  Future<void> sync(List<Task> tasks);

  /// Replaces the pending morning / evening summaries with [plan]. They
  /// never touch reminders, and a reminder sync never touches them.
  Future<void> syncSummaries(List<SummaryNotification> plan);

  Future<ReminderPermissions> permissions();
  Future<bool> requestNotificationPermission();

  /// Android: opens the system "alarms & reminders" screen.
  Future<void> requestExactAlarmPermission();

  /// Alarms ringing now (empty list = silence). Notification-style
  /// reminders never ring, so they never emit anything.
  Stream<List<RingingAlarm>> get ringing;

  /// Stops a ringing alarm.
  Future<void> stopAlarm(int id);

  /// Stops it and rings again after [by].
  Future<void> snoozeAlarm(int id, Duration by);
}
