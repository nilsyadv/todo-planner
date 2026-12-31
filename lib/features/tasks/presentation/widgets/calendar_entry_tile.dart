import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/wallpaper.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../domain/calendar.dart';
import '../../domain/task.dart';
import '../providers/task_providers.dart';
import 'plan_list.dart';

/// Ticks or unticks an entry; for a repeating task only that occurrence.
Future<void> setEntryDone(WidgetRef ref, DayEntry entry, bool done) {
  final repo = ref.read(taskRepositoryProvider);
  final id = entry.task.id;
  if (!entry.task.isRecurring) return repo.setDone(id, done);
  return done
      ? repo.completeOccurrence(id, entry.at)
      : repo.clearOccurrence(id, entry.at);
}

/// One task (or one occurrence of a repeating task) on a calendar day.
/// The checkbox completes just that occurrence.
class CalendarEntryTile extends ConsumerWidget {
  const CalendarEntryTile({super.key, required this.entry, this.inset = 16});

  final DayEntry entry;

  /// Side margin; smaller when tiles sit side by side in a grid.
  final double inset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(taskRepositoryProvider);
    final today = ref.watch(todayProvider);
    final scheme = Theme.of(context).colorScheme;
    final task = entry.task;
    final status = entry.status;
    final overdue =
        status == OccurrenceStatus.open &&
        (task.hasDueTime
            ? entry.at.isBefore(DateTime.now())
            : entry.day.isBefore(today));

    final details = [
      if (task.hasDueTime) 'time',
      if (task.isRecurring) 'repeat',
      if (status == OccurrenceStatus.skipped) 'skipped',
      if (overdue) 'overdue',
    ];

    final skipped = status == OccurrenceStatus.skipped;
    final done = status == OccurrenceStatus.done;
    final subtasks = task.subtasks;
    final subtasksDone = subtasks.where((x) => x.isDone).length;

    final barColor = switch (task.priority) {
      Priority.high => scheme.error,
      Priority.medium => scheme.tertiary,
      Priority.low => scheme.secondary,
      Priority.none => scheme.primary,
    };
    final muted = scheme.onSurfaceVariant;

    Widget meta(IconData icon, [String? text, Color? color]) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color ?? muted),
        if (text != null) ...[
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: color ?? muted),
            ),
          ),
        ],
      ],
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: inset, vertical: 5),
      child: PlanDraggable(
        task: task,
        child: Material(
          color: cardSurface(context),
          shape: cardShape(context),
          // Inside a card (no side margin) it lies flat.
          elevation: inset == 0 ? 0 : 6,
          shadowColor: cardShadow(context),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push('/tasks/${task.id}'),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(width: 6),
                  if (skipped)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(Icons.skip_next, semanticLabel: 'Skipped'),
                    )
                  else
                    Checkbox(
                      shape: const CircleBorder(),
                      value: done,
                      side: BorderSide(
                        color: skipped ? scheme.outline : barColor,
                        width: 2,
                      ),
                      onChanged: (v) => setEntryDone(ref, entry, v ?? false),
                    ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  decoration: done
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: done || skipped ? muted : null,
                                ),
                          ),
                          if (details.isNotEmpty || task.reminders.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Wrap(
                                spacing: 10,
                                runSpacing: 2,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (task.hasDueTime)
                                    meta(
                                      Icons.schedule,
                                      DateFormat.jm().format(entry.at),
                                      overdue ? scheme.error : null,
                                    ),
                                  if (task.reminders.isNotEmpty)
                                    meta(Icons.notifications_none),
                                  if (task.isRecurring) meta(Icons.repeat),
                                  if (subtasks.isNotEmpty)
                                    meta(Icons.checklist),
                                  if (skipped) meta(Icons.skip_next, 'Skipped'),
                                  if (overdue)
                                    meta(
                                      Icons.error_outline,
                                      'Overdue',
                                      scheme.error,
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (skipped)
                    TextButton(
                      onPressed: () => repo.clearOccurrence(task.id, entry.at),
                      child: const Text('Restore'),
                    )
                  else if (subtasks.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Semantics(
                        label: '$subtasksDone of ${subtasks.length} subtasks',
                        child: ExcludeSemantics(
                          child: CircleAvatar(
                            radius: 13,
                            backgroundColor: scheme.primary,
                            foregroundColor: scheme.onPrimary,
                            child: Text(
                              '${subtasks.length - subtasksDone}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ),
                    )
                  else if (task.isStarred || task.priority == Priority.high)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Icon(
                        Icons.flag,
                        size: 20,
                        color: task.priority == Priority.high
                            ? scheme.error
                            : scheme.tertiary,
                        semanticLabel: task.isStarred
                            ? 'Starred'
                            : 'High priority',
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
