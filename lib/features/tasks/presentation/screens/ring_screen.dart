import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/notifications/notification_providers.dart';
import '../providers/task_providers.dart';

/// Shown while an alarm rings (also over the lock screen): Stop, Snooze or
/// mark the task Done. Closes by itself when the alarm stops, wherever it was
/// stopped (this screen, the notification, another alarm taking over).
class RingScreen extends ConsumerWidget {
  const RingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(ringingAlarmsProvider, (_, next) {
      if (next.value?.isEmpty ?? false) {
        if (context.canPop()) context.pop();
      }
    });

    final rings = ref.watch(ringingAlarmsProvider).value ?? const [];
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    if (rings.isEmpty) {
      // Opened with nothing ringing (e.g. a stale link): nothing to show.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && context.canPop()) context.pop();
      });
      return const Scaffold(body: SizedBox.shrink());
    }

    final alarm = rings.first;
    final scheduler = ref.read(reminderSchedulerProvider);

    Future<void> markDone() async {
      final repo = ref.read(taskRepositoryProvider);
      final id = alarm.taskId;
      if (id != null) {
        final occ = alarm.occurrenceMs;
        if (alarm.recurring && occ != null) {
          await repo.completeOccurrence(
            id,
            DateTime.fromMillisecondsSinceEpoch(occ),
          );
        } else {
          await repo.setDone(id, true);
        }
      }
      await scheduler.stopAlarm(alarm.id);
    }

    return PopScope(
      // Leaving without choosing would leave it ringing in the background.
      canPop: false,
      child: Scaffold(
        backgroundColor: scheme.primaryContainer,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                Icon(Icons.alarm, size: 72, color: scheme.onPrimaryContainer),
                const SizedBox(height: 16),
                Text(
                  DateFormat.jm().format(DateTime.now()),
                  style: theme.textTheme.displayMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  alarm.title,
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  alarm.body,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                if (rings.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${rings.length - 1} more waiting',
                      style: TextStyle(color: scheme.onPrimaryContainer),
                    ),
                  ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                    ),
                    icon: const Icon(Icons.alarm_off),
                    label: const Text('Stop'),
                    onPressed: () => scheduler.stopAlarm(alarm.id),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Snooze for',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (label, minutes) in const [
                      ('5 min', 5),
                      ('10 min', 10),
                      ('30 min', 30),
                      ('1 hour', 60),
                    ])
                      OutlinedButton.icon(
                        icon: const Icon(Icons.snooze),
                        label: Text(label),
                        onPressed: () => scheduler.snoozeAlarm(
                          alarm.id,
                          Duration(minutes: minutes),
                        ),
                      ),
                  ],
                ),
                if (alarm.taskId != null) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    icon: const Icon(Icons.check),
                    label: const Text('Mark task done'),
                    onPressed: markDone,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
