import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../../../core/widgets/soft_ui.dart';
import '../../../goals/domain/goal.dart' show Goal;
import '../../../goals/presentation/goal_providers.dart';
import '../../domain/calendar.dart';
import '../../domain/reschedule.dart';
import '../../domain/task.dart';
import '../providers/task_providers.dart';
import 'task_quick_actions.dart' show rescheduleTask;

/// Hold and drag a task onto a day or an hour of the calendar. Done and
/// repeating tasks stay put (a repeating task is moved in its editor).
class PlanDraggable extends StatelessWidget {
  const PlanDraggable({super.key, required this.task, required this.child});

  final Task task;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (task.isDone || task.isRecurring) return child;
    final t = Theme.of(context);
    return LongPressDraggable<Task>(
      data: task,
      delay: const Duration(milliseconds: 300),
      // The finger is the point that counts; the label floats above it.
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: FractionalTranslation(
        translation: const Offset(-0.5, -1.3),
        child: Material(
          elevation: 6,
          color: t.colorScheme.primary,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(
                task.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.textTheme.labelLarge?.copyWith(
                  color: t.colorScheme.onPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: child),
      child: child,
    );
  }
}

/// How many tasks still need a day.
final toPlanProvider = Provider.autoDispose<List<Task>>(
  (ref) => tasksToPlan(
    ref.watch(allTasksProvider).value ?? const [],
    ref.watch(todayProvider),
  ),
);

/// "To plan": missed tasks, goal steps and other tasks without a day. "+"
/// puts one on [day], or drag it onto the calendar.
class PlanList extends ConsumerStatefulWidget {
  const PlanList({super.key, required this.day, this.canDrag = true});

  final DateTime day;

  /// False in a sheet that covers the calendar.
  final bool canDrag;

  @override
  ConsumerState<PlanList> createState() => _PlanListState();
}

class _PlanListState extends ConsumerState<PlanList> {
  static const _short = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final muted = t.colorScheme.onSurfaceVariant;
    final today = ref.watch(todayProvider);
    // Nothing is planned into the past.
    final day = widget.day.isBefore(today) ? today : widget.day;
    final list = [
      for (final x in ref.watch(toPlanProvider))
        // Already in the list of the chosen day.
        if (x.dueAt == null || dateOnly(x.dueAt!.toLocal()) != widget.day) x,
    ];
    if (list.isEmpty) return const SizedBox.shrink();
    final goals = {
      for (final g in ref.watch(goalsProvider).value ?? const <Goal>[])
        g.id: g.title,
    };
    final label = day == today ? 'today' : DateFormat.MMMEd().format(day);

    return InnerCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(20, 16, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'To plan (${list.length})',
            style: t.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            widget.canDrag
                ? 'Tap + for $label, or hold and drag onto the calendar'
                : 'Tap + for $label',
            style: t.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 6),
          for (final x in _all ? list : list.take(_short))
            _wrap(
              x,
              Row(
                children: [
                  Icon(
                    x.dueAt != null
                        ? CupertinoIcons.exclamationmark_circle
                        : x.goalId != null
                        ? CupertinoIcons.flag
                        : CupertinoIcons.circle,
                    size: 18,
                    color: x.dueAt != null ? t.colorScheme.error : muted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => context.push('/tasks/${x.id}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              x.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.titleSmall,
                            ),
                            Text(
                              x.dueAt != null
                                  ? 'Missed ${DateFormat.MMMd().format(x.dueAt!.toLocal())}'
                                  : goals[x.goalId] ?? 'No date',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.bodySmall?.copyWith(
                                color: x.dueAt != null
                                    ? t.colorScheme.error
                                    : muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Plan for $label',
                    icon: const Icon(CupertinoIcons.plus, size: 18),
                    onPressed: () =>
                        rescheduleTask(context, ref, x, moveToDay(x, day)),
                  ),
                ],
              ),
            ),
          if (list.length > _short)
            TextButton(
              onPressed: () => setState(() => _all = !_all),
              child: Text(_all ? 'Show less' : 'Show all ${list.length}'),
            ),
        ],
      ),
    );
  }

  Widget _wrap(Task task, Widget row) => widget.canDrag
      ? PlanDraggable(
          key: ValueKey(task.id),
          task: task,
          child: Material(type: MaterialType.transparency, child: row),
        )
      : Material(
          key: ValueKey(task.id),
          type: MaterialType.transparency,
          child: row,
        );
}
