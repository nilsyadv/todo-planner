import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:timezone/timezone.dart' as tz;

import '../../features/tasks/domain/daily_summary.dart';
import '../time/zone_location.dart';
import '../../features/tasks/domain/reminder_planner.dart';
import '../../features/tasks/domain/task.dart' show Task;
import 'reminder_scheduler.dart';

class LocalNotificationScheduler implements ReminderScheduler {
  LocalNotificationScheduler({
    required String Function() localZoneId,
    FlutterLocalNotificationsPlugin? plugin,
    DateTime Function()? clock,
  }) : _zoneOf = localZoneId,
       _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _now = clock ?? DateTime.now;

  static const _channelId = 'reminders';

  final String Function() _zoneOf;
  final FlutterLocalNotificationsPlugin _plugin;
  final DateTime Function() _now;

  /// sync() calls run one after another so a slow one cannot overwrite a
  /// newer plan.
  Future<void> _queue = Future.value();

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> init({void Function(String taskId)? onTap}) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Permission is requested in context, not at launch.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final id = response.payload;
        if (id != null) onTap?.call(id);
      },
    );
    // Channel settings are frozen after first creation on Android, so any
    // change to sound/importance needs a new channel id.
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        'Task reminders',
        description: 'Alarm-style reminders for your tasks',
        importance: Importance.max,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );
  }

  @override
  Future<String?> launchTaskId() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp ?? false) {
      return details?.notificationResponse?.payload;
    }
    return null;
  }

  @override
  Future<void> sync(List<Task> tasks) {
    _queue = _queue.then((_) => _syncNow(tasks)).catchError((Object e) {
      debugPrint('Reminder sync failed: $e');
    });
    return _queue;
  }

  Future<void> _syncNow(List<Task> tasks) async {
    final plan = planNotifications(
      tasks: tasks,
      now: _now(),
      localZoneId: _zoneOf(),
    );

    // Only pending reminders (a reminder already on screen stays there), and
    // not the morning / evening summaries, which have their own sync.
    for (final p in await _plugin.pendingNotificationRequests()) {
      if (!isSummaryId(p.id)) await _plugin.cancel(id: p.id);
    }

    final canExact = await _android?.canScheduleExactNotifications() ?? true;
    for (final n in plan) {
      await _schedule(
        n,
        canExact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> _schedule(
    PlannedNotification n,
    AndroidScheduleMode mode,
  ) async {
    Future<void> go(AndroidScheduleMode m) => _plugin.zonedSchedule(
      id: n.id,
      title: n.title,
      body: n.body,
      scheduledDate: n.fireAt,
      notificationDetails: _details,
      androidScheduleMode: m,
      payload: n.taskId,
    );
    try {
      await go(mode);
    } on PlatformException catch (e) {
      // Exact alarm permission revoked between the check and the call.
      if (e.code == 'exact_alarms_not_permitted') {
        await go(AndroidScheduleMode.inexactAllowWhileIdle);
      } else {
        debugPrint('Could not schedule ${n.id}: $e');
      }
    }
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Task reminders',
      channelDescription: 'Alarm-style reminders for your tasks',
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
    ),
    iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
  );

  @override
  Future<void> syncSummaries(List<SummaryNotification> plan) {
    _queue = _queue.then((_) => _syncSummariesNow(plan)).catchError((Object e) {
      debugPrint('Summary sync failed: $e');
    });
    return _queue;
  }

  Future<void> _syncSummariesNow(List<SummaryNotification> plan) async {
    for (final p in await _plugin.pendingNotificationRequests()) {
      if (isSummaryId(p.id)) await _plugin.cancel(id: p.id);
    }
    if (plan.isEmpty) return;
    final canExact = await _android?.canScheduleExactNotifications() ?? true;
    final location = zoneLocation(_zoneOf());
    for (final n in plan) {
      try {
        await _plugin.zonedSchedule(
          id: n.id,
          title: n.title,
          body: n.body,
          scheduledDate: tz.TZDateTime.from(n.at, location),
          notificationDetails: _summaryDetails,
          androidScheduleMode: canExact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } on PlatformException catch (e) {
        debugPrint('Could not schedule summary ${n.id}: $e');
      }
    }
  }

  static const _summaryDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'daily_summary',
      'Daily summary',
      channelDescription: 'Your plan in the morning, a check-in in the evening',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(presentAlert: true, presentSound: false),
  );

  @override
  Future<ReminderPermissions> permissions() async {
    final android = _android;
    if (android != null) {
      return ReminderPermissions(
        notificationsEnabled: await android.areNotificationsEnabled() ?? false,
        exactAlarmsAllowed:
            await android.canScheduleExactNotifications() ?? false,
      );
    }
    final ios = _ios;
    if (ios != null) {
      final p = await ios.checkPermissions();
      return ReminderPermissions(
        notificationsEnabled: p?.isEnabled ?? false,
        exactAlarmsAllowed: true,
      );
    }
    return const ReminderPermissions(
      notificationsEnabled: true,
      exactAlarmsAllowed: true,
    );
  }

  @override
  Future<bool> requestNotificationPermission() async {
    final android = _android;
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    return await _ios?.requestPermissions(alert: true, sound: true) ?? true;
  }

  @override
  Future<void> requestExactAlarmPermission() async {
    await _android?.requestExactAlarmsPermission();
  }

  // Notifications do not ring: nothing to stop or snooze.
  @override
  Stream<List<RingingAlarm>> get ringing => const Stream.empty();

  @override
  Future<void> stopAlarm(int id) async {}

  @override
  Future<void> snoozeAlarm(int id, Duration by) async {}
}
