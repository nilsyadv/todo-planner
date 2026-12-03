import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/notifications/notification_providers.dart';
import '../providers/task_providers.dart';

/// Shown only when some open task has reminders but the system would stop
/// them from working properly.
class ReminderPermissionBanner extends ConsumerWidget {
  const ReminderPermissionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(allTasksProvider).value ?? const [];
    final needed = tasks.any((t) => !t.isDone && t.reminders.isNotEmpty);
    if (!needed) return const SizedBox.shrink();

    final perms = ref.watch(reminderPermissionsProvider).value;
    if (perms == null) return const SizedBox.shrink();
    final scheduler = ref.read(reminderSchedulerProvider);

    final String message;
    final String action;
    final Future<void> Function() onPressed;
    if (!perms.notificationsEnabled) {
      message = 'Notifications are off, so reminders will not show.';
      action = 'Turn on';
      onPressed = () async {
        await scheduler.requestNotificationPermission();
        ref.invalidate(reminderPermissionsProvider);
      };
    } else if (!perms.exactAlarmsAllowed) {
      message = 'Allow "Alarms & reminders" so reminders arrive on time.';
      action = 'Allow';
      onPressed = scheduler.requestExactAlarmPermission;
    } else {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.notifications_off_outlined,
            color: scheme.onTertiaryContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: scheme.onTertiaryContainer),
            ),
          ),
          TextButton(onPressed: onPressed, child: Text(action)),
        ],
      ),
    );
  }
}
