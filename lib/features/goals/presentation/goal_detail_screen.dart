import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../habits/domain/habit.dart' show dayKey;
import '../../habits/presentation/habit_providers.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../../tasks/presentation/widgets/status_colors.dart' show doneColor;
import '../domain/goal.dart';
import 'goal_form.dart';
import 'goal_providers.dart';
import 'goal_widgets.dart';

/// One goal: progress, and its steps, days or amounts.
class GoalDetailScreen extends ConsumerWidget {
  const GoalDetailScreen({super.key, required this.goalId});

  final String goalId;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(goalRepositoryProvider);
    final host = Navigator.of(context, rootNavigator: true).context;
    await repo.deleteGoal(goalId);
    if (context.mounted) context.pop();
    if (!host.mounted) return;
    await showUndoPopup(
      host,
      message: 'Goal deleted. Its tasks and habit stay.',
      onUndo: () => repo.restoreGoal(goalId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final all = ref.watch(goalStatusesProvider);
    final s = all?.where((g) => g.goal.id == goalId).firstOrNull;
    if (s == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Goal')),
        body: Center(
          child: all == null
              ? const CircularProgressIndicator()
              : const Text('This goal no longer exists.'),
        ),
      );
    }
    final g = s.goal;
    final (label, color) = paceLabel(s.pace);
    return Scaffold(
      appBar: AppBar(
        title: Text(DateFormat.yMMMM().format(g.monthStart)),
        actions: [
          IconButton(
            tooltip: 'Edit goal',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showGoalForm(context, month: g.month, goal: g),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Delete goal',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context, ref),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            InnerCard(
              radius: 24,
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    g.title,
                    style: t.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (s.pace != GoalPace.empty)
                        Text(s.amountText, style: t.textTheme.titleMedium),
                      TagPill(label, color: color),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GoalBar(s, height: 12),
                  const SizedBox(height: 8),
                  GoalAdvice(s),
                  if (g.kind != GoalKind.steps) ...[
                    const SizedBox(height: 14),
                    GoalAction(s),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            switch (g.kind) {
              GoalKind.steps => _Steps(s),
              GoalKind.habit => _Days(s),
              GoalKind.number => _Logs(s),
            },
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, {required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => InnerCard(
    radius: 24,
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
}

class _Steps extends ConsumerStatefulWidget {
  const _Steps(this.status);

  final GoalStatus status;

  @override
  ConsumerState<_Steps> createState() => _StepsState();
}

class _StepsState extends ConsumerState<_Steps> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final title = _text.text.trim();
    if (title.isEmpty) return;
    _text.clear();
    _focus.requestFocus();
    await ref
        .read(taskRepositoryProvider)
        .createTask(TaskDraft(title: title, goalId: widget.status.goal.id));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final today = ref.watch(todayProvider);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    final repo = ref.read(taskRepositoryProvider);
    // Big fonts: the button goes under the title.
    final big = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    final plan = spreadSteps(widget.status, today);
    return _Section(
      'Steps',
      children: [
        for (final s in widget.status.steps)
          Builder(
            key: ValueKey(s.id),
            builder: (context) {
              final due = s.dueAt?.toLocal();
              final isToday =
                  due != null && !due.isBefore(today) && due.isBefore(tomorrow);
              final late = due != null && due.isBefore(today) && !s.isDone;
              final canMove = !s.isDone && !isToday && !s.isRecurring;
              final move = TextButton(
                onPressed: () => doToday(context, ref, [s]),
                child: const Text('Do today'),
              );
              return Row(
                children: [
                  Checkbox(
                    semanticLabel: s.title,
                    value: s.isDone,
                    onChanged: (v) => repo.setDone(s.id, v ?? false),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => context.push('/tasks/${s.id}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.titleSmall?.copyWith(
                                decoration: s.isDone
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: s.isDone
                                    ? t.colorScheme.onSurfaceVariant
                                    : null,
                              ),
                            ),
                            if (due != null && !s.isDone)
                              Text(
                                isToday
                                    ? 'Today'
                                    : DateFormat.MMMEd().format(due),
                                style: t.textTheme.bodySmall?.copyWith(
                                  color: late
                                      ? t.colorScheme.error
                                      : t.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            if (canMove && big) move,
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (canMove && !big) move,
                ],
              );
            },
          ),
        if (plan.length > 1) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => planSteps(context, ref, plan),
            icon: const Icon(Icons.event_available_outlined, size: 18),
            label: Text(
              'Spread ${plan.length} steps over the month',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
        const SizedBox(height: 8),
        TextField(
          controller: _text,
          focusNode: _focus,
          autofocus: widget.status.steps.isEmpty,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _add(),
          decoration: InputDecoration(
            hintText: widget.status.steps.isEmpty
                ? 'First small step'
                : 'Add a step',
            counterText: '',
            suffixIcon: IconButton(
              tooltip: 'Add step',
              icon: const Icon(Icons.add),
              onPressed: _add,
            ),
          ),
        ),
      ],
    );
  }
}

/// Every day of the month; tap to tick or untick a day up to today.
class _Days extends ConsumerWidget {
  const _Days(this.status);

  final GoalStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final today = ref.watch(todayProvider);
    final g = status.goal;
    final start = g.monthStart;
    final length = DateTime(start.year, start.month + 1, 0).day;
    final habit = (ref.watch(habitsProvider).value ?? const [])
        .where((h) => h.id == g.habitId)
        .firstOrNull;
    final done =
        ref.watch(habitDoneDaysProvider).value?[g.habitId] ?? const <String>{};
    final lead = start.weekday - 1; // Monday first
    final rows = ((lead + length) / 7).ceil();
    return _Section(
      habit == null ? 'Days (habit deleted)' : 'Days of ${habit.name}',
      children: [
        Row(
          children: [
            for (final w in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(
                child: Center(
                  child: Text(
                    w,
                    style: t.textTheme.labelMedium?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var r = 0; r < rows; r++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (var d = r * 7 - lead + 1; d <= r * 7 - lead + 7; d++)
                  Expanded(
                    child: d < 1 || d > length
                        ? const SizedBox.shrink()
                        : Center(
                            child: Builder(
                              builder: (context) {
                                final day = DateTime(
                                  start.year,
                                  start.month,
                                  d,
                                );
                                final on = done.contains(dayKey(day));
                                final future = day.isAfter(today);
                                return Semantics(
                                  button: true,
                                  checked: on,
                                  label: DateFormat.MMMMd().format(day),
                                  excludeSemantics: true,
                                  child: Material(
                                    color: on
                                        ? doneColor
                                        : t.colorScheme.primary.withValues(
                                            alpha: future ? 0.03 : 0.08,
                                          ),
                                    shape: CircleBorder(
                                      side: day == today
                                          ? BorderSide(
                                              color: t.colorScheme.primary,
                                              width: 2,
                                            )
                                          : BorderSide.none,
                                    ),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: future || habit == null
                                          ? null
                                          : () => ref
                                                .read(habitRepositoryProvider)
                                                .setDone(
                                                  habit.id,
                                                  dayKey(day),
                                                  !on,
                                                ),
                                      child: SizedBox(
                                        width: 46,
                                        height: 46,
                                        child: Center(
                                          child: FittedBox(
                                            child: Text(
                                              '$d',
                                              style: t.textTheme.labelLarge
                                                  ?.copyWith(
                                                    color: on
                                                        ? const Color(
                                                            0xFF151A3B,
                                                          )
                                                        : future
                                                        ? t
                                                              .colorScheme
                                                              .onSurfaceVariant
                                                        : null,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Logs extends ConsumerWidget {
  const _Logs(this.status);

  final GoalStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final g = status.goal;
    final logs = [
      for (final l in ref.watch(goalLogsProvider).value ?? const <GoalLog>[])
        if (l.goalId == g.id) l,
    ];
    return _Section(
      'What you logged',
      children: [
        if (logs.isEmpty)
          Text(
            'Nothing yet.',
            style: t.textTheme.bodyMedium?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
        for (final l in logs)
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat.MMMEd().format(DateTime.parse(l.day)),
                  style: t.textTheme.bodyLarge,
                ),
              ),
              Expanded(
                child: Text(
                  '${goalNumber(l.amount)} ${g.unit}'.trimRight(),
                  textAlign: TextAlign.end,
                  style: t.textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Remove entry',
                icon: const Icon(Icons.close, size: 18),
                onPressed: () =>
                    ref.read(goalRepositoryProvider).deleteLog(l.id),
              ),
            ],
          ),
      ],
    );
  }
}
