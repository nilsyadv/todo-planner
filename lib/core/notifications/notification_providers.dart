import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../features/auth/presentation/auth_providers.dart';
import '../../features/settings/presentation/settings_providers.dart';
import '../../features/tasks/presentation/providers/task_providers.dart';
import '../providers/clock_provider.dart';
import '../providers/local_zone_provider.dart';
import '../router/app_router.dart';
import 'alarm_gateway.dart';
import 'alarm_reminder_scheduler.dart';
import 'local_notification_scheduler.dart';
import 'mode_switching_scheduler.dart';
import 'reminder_scheduler.dart';

part 'notification_providers.g.dart';

@Riverpod(keepAlive: true)
AlarmGateway alarmGateway(Ref ref) => PackageAlarmGateway();

/// Reminders ring (alarm) or notify, by the user's setting. See
/// [ModeSwitchingReminderScheduler].
@Riverpod(keepAlive: true)
ReminderScheduler reminderScheduler(Ref ref) {
  final zone = ref.watch(localZoneProvider);
  final notification = LocalNotificationScheduler(localZoneId: () => zone.id);
  final alarm = AlarmReminderScheduler(
    ref.watch(alarmGatewayProvider),
    notification,
    localZoneId: () => zone.id,
    nagMinutes: () =>
        ref.read(appSettingsControllerProvider).value?.nagMinutes ?? 0,
  );
  return ModeSwitchingReminderScheduler(
    alarm: alarm,
    notification: notification,
    // Read when needed, so the setting can change at any time.
    alarmMode: () =>
        ref.read(appSettingsControllerProvider).value?.alarmMode ?? true,
  );
}

/// Alarms ringing right now.
@Riverpod(keepAlive: true)
Stream<List<RingingAlarm>> ringingAlarms(Ref ref) =>
    ref.watch(reminderSchedulerProvider).ringing;

@riverpod
Future<ReminderPermissions> reminderPermissions(Ref ref) =>
    ref.watch(reminderSchedulerProvider).permissions();

/// Keeps scheduled notifications in line with the tasks. Watched once at the
/// app root.
///
/// Rebuilds the plan when: any task changes, the app starts, and the app is
/// resumed (covers zone changes and permission changes made in system
/// settings). Reboots and app updates are handled natively by the plugin's
/// boot receiver.
@Riverpod(keepAlive: true)
Future<void> reminderSync(Ref ref) async {
  final scheduler = ref.watch(reminderSchedulerProvider);
  final zone = ref.watch(localZoneProvider);
  final router = ref.watch(appRouterProvider);

  await scheduler.init(onTap: (id) => router.push('/tasks/$id'));

  // Reminders belong to the user on screen: while nobody is signed in there
  // is no task list to plan from, and signing out removes the alarms so the
  // next person on the device does not hear someone else's.
  bool signedIn() => ref.read(authControllerProvider).value != null;

  ref.listen(allTasksProvider, (_, next) {
    final tasks = next.value;
    if (tasks != null && signedIn()) unawaited(scheduler.sync(tasks));
  }, fireImmediately: true);

  ref.listen(authControllerProvider, (prev, next) {
    if (next.hasValue && next.value == null) {
      unawaited(scheduler.sync(const []));
    }
  });

  // Switching between alarm and notification (or the repeat interval)
  // re-plans everything.
  ref.listen(appSettingsControllerProvider, (prev, next) {
    if (prev?.value?.alarmMode == next.value?.alarmMode &&
        prev?.value?.nagMinutes == next.value?.nagMinutes) {
      return;
    }
    final tasks = ref.read(allTasksProvider).value;
    if (tasks != null && signedIn()) unawaited(scheduler.sync(tasks));
  });

  // An alarm starts ringing: show the ring screen (stop / snooze / done).
  var ringScreenOpen = false;
  final ringSub = scheduler.ringing.listen((alarms) {
    if (alarms.isEmpty) {
      ringScreenOpen = false; // the screen closes itself
    } else if (!ringScreenOpen) {
      ringScreenOpen = true;
      router.push('/ring');
    }
  });
  ref.onDispose(ringSub.cancel);

  final lifecycle = AppLifecycleListener(
    onResume: () async {
      await zone.refresh();
      ref.invalidate(todayProvider);
      ref.invalidate(reminderPermissionsProvider);
      final tasks = ref.read(allTasksProvider).value;
      if (tasks != null && signedIn()) unawaited(scheduler.sync(tasks));
    },
  );
  ref.onDispose(lifecycle.dispose);

  final launchId = await scheduler.launchTaskId();
  if (launchId != null) {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => router.push('/tasks/$launchId'),
    );
  }
}
