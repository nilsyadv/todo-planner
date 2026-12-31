import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../../../core/theme/wallpaper.dart';
import '../../../../core/widgets/undo_popup.dart';
import '../../domain/reschedule.dart';
import '../../domain/task.dart';
import '../providers/task_providers.dart';

/// "3 tasks slipped. Move them?" Shown on Today when open tasks are
/// past their day. One tap spreads them over today and the next days (5 a
/// day at most), and Undo puts every date back.
class MissedTasksBanner extends ConsumerWidget {
  const MissedTasksBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(allTasksProvider).value ?? const <Task>[];
    final today = ref.watch(todayProvider);
    final missed = missedTasks(tasks, today);
    if (missed.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);

    Future<void> move() async {
      // The banner disappears once the tasks moved, so the popup needs a
      // context that stays: the app's navigator.
      final host = Navigator.of(context, rootNavigator: true).context;
      final plan = planReschedule(tasks, DateTime.now());
      final repo = ref.read(taskRepositoryProvider);
      final before = <String, TaskDraft>{};
      for (final r in plan) {
        final draft = TaskDraft.fromTask(r.task);
        before[r.task.id] = draft;
        await repo.updateTask(r.task.id, draft.copyWith(dueAt: r.to));
      }
      if (!host.mounted) return;
      showUndoPopup(
        host,
        message: plan.length == 1
            ? 'Moved 1 task'
            : 'Moved ${plan.length} tasks',
        onUndo: () async {
          for (final e in before.entries) {
            await repo.updateTask(e.key, e.value);
          }
        },
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: ShapeDecoration(
          color: cardSurface(context),
          shape: cardShape(context),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 8,
          spacing: 12,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.event_busy, color: theme.colorScheme.error),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    missed.length == 1
                        ? '1 task slipped past its day'
                        : '${missed.length} tasks slipped past their day',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            FilledButton.tonal(
              onPressed: move,
              child: const Text('Move to today'),
            ),
          ],
        ),
      ),
    );
  }
}
