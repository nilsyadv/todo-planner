import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/notification_providers.dart';
import '../domain/task.dart';

/// Called after saving a task that has reminders: asks for notification
/// permission in context, once, if it is still missing.
Future<void> ensureReminderPermission(WidgetRef ref, TaskDraft draft) async {
  if (draft.dueAt == null || draft.reminderOffsets.isEmpty) return;
  final scheduler = ref.read(reminderSchedulerProvider);
  final p = await scheduler.permissions();
  if (!p.notificationsEnabled) {
    await scheduler.requestNotificationPermission();
  }
  ref.invalidate(reminderPermissionsProvider);
}
