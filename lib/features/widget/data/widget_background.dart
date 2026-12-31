import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import '../../daylog/data/drift_day_log_repository.dart';
import '../../habits/domain/habit.dart' show dayKey;
import '../../../core/db/app_database.dart';
import '../../../core/notifications/alarm_gateway.dart';
import '../../../core/notifications/alarm_reminder_scheduler.dart';
import '../../../core/notifications/local_notification_scheduler.dart';
import '../../../core/notifications/mode_switching_scheduler.dart';
import '../../../core/notifications/notification_providers.dart'
    show syncNotifications;
import '../../../core/tenancy/tenant.dart';
import '../../../core/time/local_zone.dart';
import '../../settings/data/app_settings_store.dart';
import '../../tasks/data/drift_task_repository.dart';
import '../domain/widget_payload.dart';
import 'widget_actions.dart';
import 'widget_gateway.dart';

/// Registers [widgetBackgroundCallback] with the plugin. Call once from main.
Future<void> registerWidgetBackgroundCallback() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await HomeWidget.registerInteractivityCallback(widgetBackgroundCallback);
  } catch (e) {
    debugPrint('Could not register widget callback: $e');
  }
}

/// Runs in a headless Flutter engine when a checkbox on the widget is tapped,
/// usually with the app closed: no UI, no providers, so it builds what it
/// needs by hand.
@pragma('vm:entry-point')
Future<void> widgetBackgroundCallback(Uri? uri) async {
  tz_data.initializeTimeZones();
  // Whose widget is this? The app stores the user on screen; nobody signed in
  // means nothing to show or change.
  final active = await PrefsTenantRegistry.active();
  if (active == null) return;
  final db = AppDatabase(null, active.dbName);
  try {
    final repo = DriftTaskRepository(db);
    final changed = await handleWidgetComplete(uri, repo);

    final tasks = await repo.watchTasks().first;
    await HomeWidgetGateway().push(
      buildTodayWidgetPayload(tasks, DateTime.now()),
    );

    // A completed task must not still fire its reminder. When the app is
    // closed nobody else will rebuild the plan.
    if (changed) {
      try {
        final zone = await LocalZone.detect();
        final settings = await PrefsAppSettingsStore(prefix: active.prefix)
            .load();
        final notification = LocalNotificationScheduler(
          localZoneId: () => zone,
        );
        final scheduler = ModeSwitchingReminderScheduler(
          alarm: AlarmReminderScheduler(
            PackageAlarmGateway(),
            notification,
            localZoneId: () => zone,
            nagMinutes: () => settings.nagMinutes,
          ),
          notification: notification,
          alarmMode: () => settings.alarmMode,
        );
        await scheduler.init();
        final n = DateTime.now();
        final water = await DriftDayLogRepository(db).watchDay(dayKey(n)).first;
        await syncNotifications(scheduler, tasks, settings, water: water);
      } catch (e) {
        debugPrint('Reminder sync from widget failed: $e');
      }
    }
  } finally {
    await db.close();
  }
}
