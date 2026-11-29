import 'dart:async';

import 'package:planner/core/notifications/reminder_scheduler.dart';
import 'package:planner/features/tasks/domain/daily_summary.dart';
import 'package:planner/features/tasks/domain/task.dart';

/// No-op scheduler for widget tests (the real one needs platform channels).
class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({this.notificationsEnabled = true});

  bool notificationsEnabled;
  List<Task>? lastSync;
  int syncCount = 0;
  int permissionRequests = 0;

  @override
  Future<void> init({void Function(String taskId)? onTap}) async {}

  @override
  Future<String?> launchTaskId() async => null;

  List<SummaryNotification> summaries = const [];
  int summarySyncCount = 0;

  @override
  Future<void> syncSummaries(List<SummaryNotification> plan) async {
    summaries = plan;
    summarySyncCount++;
  }

  @override
  Future<void> sync(List<Task> tasks) async {
    lastSync = tasks;
    syncCount++;
  }

  @override
  Future<ReminderPermissions> permissions() async => ReminderPermissions(
    notificationsEnabled: notificationsEnabled,
    exactAlarmsAllowed: true,
  );

  @override
  Future<bool> requestNotificationPermission() async {
    permissionRequests++;
    notificationsEnabled = true;
    return true;
  }

  @override
  Future<void> requestExactAlarmPermission() async {}

  // --- alarms ---
  final _ringing = StreamController<List<RingingAlarm>>.broadcast();
  final stopped = <int>[];
  final snoozed = <({int id, Duration by})>[];

  void ring(List<RingingAlarm> alarms) => _ringing.add(alarms);

  @override
  Stream<List<RingingAlarm>> get ringing => _ringing.stream;

  @override
  Future<void> stopAlarm(int id) async => stopped.add(id);

  @override
  Future<void> snoozeAlarm(int id, Duration by) async =>
      snoozed.add((id: id, by: by));
}
