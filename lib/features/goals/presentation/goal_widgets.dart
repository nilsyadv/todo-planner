import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/popup.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../habits/domain/habit.dart' show dayKey;
import '../../habits/presentation/habit_providers.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../../tasks/presentation/widgets/status_colors.dart'
    show doneColor, lateColor, upcomingColor;
import '../domain/goal.dart';
import 'goal_providers.dart';

const behindColor = Color(0xFFE8A13A);

IconData goalIcon(GoalKind k) => switch (k) {
  GoalKind.steps => CupertinoIcons.flag,
  GoalKind.habit => CupertinoIcons.flame,
  GoalKind.number => CupertinoIcons.chart_bar,
};

(String, Color) paceLabel(GoalPace p) => switch (p) {
  GoalPace.empty => ('No steps yet', upcomingColor),
  GoalPace.upcoming => ('Planned', upcomingColor),
  GoalPace.onTrack => ('On track', upcomingColor),
  GoalPace.behind => ('Behind', behindColor),
  GoalPace.reached => ('Reached', doneColor),
  GoalPace.missed => ('Missed', lateColor),
};

/// How far a goal is; the small line marks where an even pace would be.
class GoalBar extends StatelessWidget {
  const GoalBar(this.status, {super.key, this.height = 10});

  final GoalStatus status;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (_, color) = paceLabel(status.pace);
    final showMark =
        (status.pace == GoalPace.onTrack || status.pace == GoalPace.behind) &&
        status.expected > 0;
    return Semantics(
      label: '${(status.ratio * 100).round()} percent',
      child: CustomPaint(
        size: Size(double.infinity, height + 6),
        painter: _BarPainter(
          ratio: status.ratio,
          mark: showMark ? status.expectedRatio : null,
          color: color,
          track: scheme.primary.withValues(alpha: 0.08),
          ink: scheme.primary,
          height: height,
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.ratio,
    required this.mark,
    required this.color,
    required this.track,
    required this.ink,
    required this.height,
  });

  final double ratio, height;
  final double? mark;
  final Color color, track, ink;

  @override
  void paint(Canvas canvas, Size s) {
    final top = (s.height - height) / 2;
    final r = Radius.circular(height / 2);
    canvas.drawRRect(
      RRect.fromLTRBR(0, top, s.width, top + height, r),
      Paint()..color = track,
    );
    if (ratio > 0) {
      final w = (s.width * ratio).clamp(height, s.width);
      canvas.drawRRect(
        RRect.fromLTRBR(0, top, w, top + height, r),
        Paint()..color = color,
      );
    }
    final m = mark;
    if (m != null) {
      final x = (s.width * m).clamp(1.5, s.width - 1.5);
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, s.height),
        Paint()
          ..color = ink
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_BarPainter o) =>
      o.ratio != ratio ||
      o.mark != mark ||
      o.color != color ||
      o.track != track;
}

/// Gives every open step without a day one, spread over the month, with undo.
Future<void> planSteps(
  BuildContext context,
  WidgetRef ref,
  Map<Task, DateTime> plan,
) async {
  final repo = ref.read(taskRepositoryProvider);
  final host = Navigator.of(context, rootNavigator: true).context;
  final before = {for (final t in plan.keys) t.id: TaskDraft.fromTask(t)};
  for (final e in plan.entries) {
    await repo.updateTask(e.key.id, before[e.key.id]!.copyWith(dueAt: e.value));
  }
  if (!host.mounted) return;
  await showUndoPopup(
    host,
    message: 'Planned ${plan.length} steps',
    onUndo: () async {
      for (final e in before.entries) {
        await repo.updateTask(e.key, e.value);
      }
    },
  );
}

/// Puts a step on today (keeps its time of day), with undo.
Future<void> doToday(
  BuildContext context,
  WidgetRef ref,
  List<Task> steps,
) async {
  if (steps.isEmpty) return;
  final repo = ref.read(taskRepositoryProvider);
  final today = ref.read(todayProvider);
  final host = Navigator.of(context, rootNavigator: true).context;
  final before = [for (final t in steps) TaskDraft.fromTask(t)];
  for (final (i, t) in steps.indexed) {
    final due = t.hasDueTime ? t.dueAt?.toLocal() : null;
    await repo.updateTask(
      t.id,
      before[i].copyWith(
        dueAt: DateTime(
          today.year,
          today.month,
          today.day,
          due?.hour ?? 0,
          due?.minute ?? 0,
        ),
      ),
    );
  }
  if (!host.mounted) return;
  await showUndoPopup(
    host,
    message: steps.length == 1
        ? 'Added to today'
        : 'Added ${steps.length} steps to today',
    onUndo: () async {
      for (final (i, t) in steps.indexed) {
        await repo.updateTask(t.id, before[i]);
      }
    },
  );
}

/// Asks for an amount and logs it for today.
Future<void> logAmount(BuildContext context, WidgetRef ref, Goal goal) async {
  final v = await showPopup<double>(
    context,
    form: true,
    builder: (_) => _AmountDialog(goal),
  );
  if (v == null) return;
  await ref
      .read(goalRepositoryProvider)
      .addLog(goal.id, dayKey(ref.read(todayProvider)), v);
}

/// Reads "12", "12.5" or "12,5"; null when it is not a positive number.
double? parseAmount(String s) {
  final v = double.tryParse(s.trim().replaceAll(',', '.'));
  return v == null || !v.isFinite || v <= 0 || v > 1e9 ? null : v;
}

final amountFormatter = FilteringTextInputFormatter.allow(RegExp('[0-9.,]'));

class _AmountDialog extends StatefulWidget {
  const _AmountDialog(this.goal);

  final Goal goal;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  final _c = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _change(int by) {
    final v = (double.tryParse(_c.text.replaceAll(',', '.')) ?? 0) + by;
    setState(() {
      _c.text = v <= 0 ? '' : goalNumber(v);
      _error = null;
    });
  }

  void _save() {
    final v = parseAmount(_c.text);
    if (v == null) {
      setState(() => _error = 'Enter a number above 0');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final unit = widget.goal.unit;
    return Popup(
      title: widget.goal.title,
      subtitle: 'How much today?',
      main: FilledButton(onPressed: _save, child: const Text('Add')),
      children: [
        PopupStepper(
          value: TextField(
            controller: _c,
            autofocus: true,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [amountFormatter],
            onSubmitted: (_) => _save(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            style: t.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            decoration: const InputDecoration(hintText: '0'),
          ),
          note: unit.isEmpty ? 'Type it or tap plus' : unit,
          onLess: () => _change(-1),
          onMore: () => _change(1),
        ),
        if (_error != null)
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: t.colorScheme.error),
          ),
      ],
    );
  }
}

/// One goal on the month page: how far, whether that is enough, and the one
/// thing to do about it now.
class GoalCard extends ConsumerWidget {
  const GoalCard(this.status, {super.key});

  final GoalStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final g = status.goal;
    final (label, color) = paceLabel(status.pace);
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push('/goals/${g.id}'),
        child: InnerCard(
          radius: 24,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconBadge(goalIcon(g.kind), color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      g.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    status.pace == GoalPace.empty
                        ? 'What has to happen?'
                        : status.amountText,
                    style: t.textTheme.titleMedium,
                  ),
                  TagPill(label, color: color),
                ],
              ),
              const SizedBox(height: 8),
              GoalBar(status),
              const SizedBox(height: 8),
              GoalAdvice(status),
              const _ActionGap(),
              GoalAction(status),
            ],
          ),
        ),
      ),
    );
  }
}

/// This week's share first, then what it takes until the end of the month.
class GoalAdvice extends StatelessWidget {
  const GoalAdvice(this.status, {super.key});

  final GoalStatus status;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final week = status.weekText;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      runSpacing: 2,
      children: [
        if (week != null)
          Text(
            week,
            style: t.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        Text(
          status.advice,
          style: t.textTheme.bodyMedium?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Pushes the action to the bottom when cards of one row share a height; a
/// plain gap in a single column.
class _ActionGap extends StatelessWidget {
  const _ActionGap();

  @override
  Widget build(BuildContext context) => MediaQuery.sizeOf(context).width >= 700
      ? const Expanded(child: SizedBox(height: 14))
      : const SizedBox(height: 14);
}

/// The next move for a goal of this month: tick the habit, log an amount, or
/// put the next step on today.
class GoalAction extends ConsumerWidget {
  const GoalAction(this.status, {super.key});

  final GoalStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = status.goal;
    final today = ref.watch(todayProvider);
    if (g.month != monthKey(today)) return const SizedBox.shrink();
    switch (g.kind) {
      case GoalKind.habit:
        final habits = ref.watch(habitsProvider).value ?? const [];
        final id = g.habitId;
        if (id == null || !habits.any((h) => h.id == id)) {
          return const SizedBox.shrink();
        }
        void toggle() => ref
            .read(habitRepositoryProvider)
            .setDone(id, dayKey(today), !status.doneToday);
        return status.doneToday
            ? OutlinedButton.icon(
                onPressed: toggle,
                icon: const Icon(Icons.check, size: 18),
                label: const Text('Done today'),
              )
            : FilledButton(onPressed: toggle, child: const Text('Tick today'));
      case GoalKind.number:
        return status.pace == GoalPace.reached
            ? OutlinedButton(
                onPressed: () => logAmount(context, ref, g),
                child: const Text('Log more'),
              )
            : FilledButton(
                onPressed: () => logAmount(context, ref, g),
                child: const Text('Log today'),
              );
      case GoalKind.steps:
        if (status.pace == GoalPace.reached) return const SizedBox.shrink();
        if (status.steps.isEmpty) {
          return FilledButton(
            onPressed: () => context.push('/goals/${g.id}'),
            child: const Text('Add steps'),
          );
        }
        final next = stepsForToday([status], today);
        if (next.isEmpty) {
          final open = status.steps.where((s) => !s.isDone);
          final dated = open.where((s) => s.dueAt != null).toList()
            ..sort((a, b) => a.dueAt!.compareTo(b.dueAt!));
          final first = dated.firstOrNull ?? open.first;
          final due = first.dueAt?.toLocal();
          return Text(
            'Next: ${first.title}'
            '${due == null ? '' : ', ${DateFormat.MMMEd().format(due)}'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall,
          );
        }
        return Tooltip(
          message: 'Put this step on today',
          child: FilledButton(
            onPressed: () => doToday(context, ref, next),
            child: Text(
              'Do today: ${next.first.title}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
    }
  }
}

/// Which goal a task is a step of: chips on the task forms. Hidden when there
/// is nothing to choose, and for a repeating task: it never finishes, so it
/// would never count as a step (that is what habit goals are for).
class GoalPicker extends ConsumerWidget {
  const GoalPicker({super.key, required this.draft, required this.onChanged});

  final TaskDraft draft;
  final ValueChanged<TaskDraft> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = monthKey(ref.watch(todayProvider));
    final goals = [
      for (final g in ref.watch(goalsProvider).value ?? const <Goal>[])
        if (g.kind == GoalKind.steps &&
            (g.month.compareTo(now) >= 0 || g.id == draft.goalId))
          g,
    ];
    if (goals.isEmpty || (draft.repeat != null && draft.goalId == null)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Step of a goal', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final g in goals)
                ChoiceChip(
                  label: Text(g.title, overflow: TextOverflow.ellipsis),
                  selected: g.id == draft.goalId,
                  onSelected: (on) => onChanged(
                    on
                        ? draft.copyWith(goalId: g.id)
                        : draft.copyWith(clearGoal: true),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
