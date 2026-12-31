import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../habits/presentation/habit_providers.dart';
import '../../shell/presentation/top_nav.dart';
import '../../tasks/domain/calendar.dart';
import '../../tasks/presentation/providers/calendar_providers.dart';
import '../../tasks/presentation/widgets/status_colors.dart' show doneColor;
import '../domain/goal.dart';
import 'goal_form.dart';
import 'goal_providers.dart';
import 'goal_widgets.dart';

/// The month plan: what to reach this month and whether the pace is enough.
/// Past months show how they ended, the next month can be planned ahead.
class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  /// Months from the current one (-1 = last month).
  int _offset = 0;

  Future<void> _new(String month, [GoalIdea? idea]) async {
    final id = await showGoalForm(context, month: month, idea: idea);
    if (id == null || !mounted) return;
    // A steps goal needs its steps next.
    final goals = await ref.read(goalsProvider.future);
    final g = goals.where((g) => g.id == id).firstOrNull;
    if (mounted && (g == null || g.kind == GoalKind.steps)) {
      await context.push('/goals/$id');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final today = ref.watch(todayProvider);
    final start = DateTime(today.year, today.month + _offset);
    final month = monthKey(start);
    final goals = ref.watch(monthGoalsProvider(month));
    final before = ref.watch(
      monthGoalsProvider(monthKey(DateTime(start.year, start.month - 1))),
    );
    final carry = _offset == 0 && goals != null && before != null
        ? unfinishedGoals(before, goals)
        : const <GoalStatus>[];
    final width = MediaQuery.sizeOf(context).width;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final columns = width >= 1100 && scale < 1.4
        ? (goals?.length == 4 ? 2 : 3) // no lonely fourth card
        : width >= 700 && scale < 1.6
        ? 2
        : 1;
    final name = DateFormat.MMMM().format(start);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            MainPageHeader(
              left: Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => setState(() => _offset--),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      DateFormat.yMMMM().format(start),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Next month',
                    icon: const Icon(Icons.chevron_right),
                    // Plan one month ahead, no further.
                    onPressed: _offset >= 1
                        ? null
                        : () => setState(() => _offset++),
                  ),
                ],
              ),
              right: _offset < 0
                  ? const SizedBox.shrink()
                  : width >= 700
                  ? FilledButton.icon(
                      onPressed: () => _new(month),
                      icon: const Icon(Icons.add),
                      label: const Text('New goal'),
                    )
                  : IconButton(
                      tooltip: 'New goal',
                      style: IconButton.styleFrom(
                        backgroundColor: t.colorScheme.primary,
                        foregroundColor: t.colorScheme.onPrimary,
                      ),
                      icon: const Icon(CupertinoIcons.plus),
                      onPressed: () => _new(month),
                    ),
            ),
            const SizedBox(height: 14),
            if (goals == null)
              const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              _MonthCard(start: start, today: today, goals: goals),
              const SizedBox(height: 14),
              if (carry.isNotEmpty) ...[
                _CarryCard(goals: carry, month: month),
                const SizedBox(height: 14),
              ],
              if (goals.isEmpty)
                _offset < 0
                    ? InnerCard(
                        radius: 24,
                        child: Text('No goals were set for $name.'),
                      )
                    : _Empty(name: name, onIdea: (i) => _new(month, i))
              else
                TileRows(
                  columns: columns,
                  gap: 14,
                  children: [
                    for (final g in goals)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: GoalCard(g),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The whole month on one line (the big brother of the day line on Today),
/// with goals reached, tasks and habits so far.
class _MonthCard extends ConsumerWidget {
  const _MonthCard({
    required this.start,
    required this.today,
    required this.goals,
  });

  final DateTime start, today;
  final List<GoalStatus> goals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final on = t.colorScheme.onPrimary;
    final accent = on.computeLuminance() > 0.5 ? doneColor : on;
    final length = DateTime(start.year, start.month + 1, 0).day;
    final month = monthKey(start);
    final cmp = month.compareTo(monthKey(today));
    final day = cmp < 0 ? length : (cmp > 0 ? 0 : today.day);

    final entries =
        ref
            .watch(
              entriesForRangeProvider(
                start,
                DateTime(start.year, start.month, day + 1),
              ),
            )
            .value ??
        const <DayEntry>[];
    final planned = entries
        .where((e) => e.status != OccurrenceStatus.skipped)
        .length;
    final done = entries.where((e) => e.status == OccurrenceStatus.done).length;
    var ticks = 0;
    for (final days
        in (ref.watch(habitDoneDaysProvider).value ?? const {}).values) {
      ticks += days.where((d) => d.startsWith(month)).length;
    }

    final reached = goals.where((g) => g.pace == GoalPace.reached).length;
    final behind = goals.where((g) => g.pace == GoalPace.behind).length;
    final headline = goals.isEmpty
        ? (cmp < 0
              ? 'A month without goals'
              : 'What do you want to reach in '
                    '${DateFormat.MMMM().format(start)}?')
        : cmp > 0
        ? '${goals.length} ${goals.length == 1 ? 'goal' : 'goals'} planned'
        : '$reached of ${goals.length} '
              '${goals.length == 1 ? 'goal' : 'goals'} reached';
    final note = cmp > 0
        ? 'Starts ${DateFormat.MMMMd().format(start)}'
        : cmp < 0
        ? 'This month is over'
        : behind > 0
        ? '$behind ${behind == 1 ? 'needs' : 'need'} a push'
        : length == day
        ? 'Last day of the month'
        : '${length - day} ${length - day == 1 ? 'day' : 'days'} left';

    Widget stat(String value, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: t.textTheme.titleLarge?.copyWith(
            color: on,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: t.textTheme.bodyMedium?.copyWith(
            color: on.withValues(alpha: 0.80),
          ),
        ),
      ],
    );

    return Material(
      color: t.colorScheme.primary,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 32,
              runSpacing: 16,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      note,
                      style: t.textTheme.titleSmall?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      headline,
                      style: t.textTheme.headlineMedium?.copyWith(
                        color: on,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        height: 1.18,
                      ),
                    ),
                  ],
                ),
                if (cmp <= 0)
                  Wrap(
                    spacing: 32,
                    runSpacing: 12,
                    children: [
                      stat('$done of $planned', 'tasks done'),
                      stat('$ticks', 'habit ticks'),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 22),
            ExcludeSemantics(
              child: _MonthLine(length: length, day: day, now: cmp == 0),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthLine extends StatelessWidget {
  const _MonthLine({
    required this.length,
    required this.day,
    required this.now,
  });

  final int length, day;
  final bool now;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final on = t.colorScheme.onPrimary;
    final h = math.max(28.0, MediaQuery.textScalerOf(context).scale(20));
    return SizedBox(
      height: h,
      child: Row(
        children: [
          for (var d = 1; d <= length; d++)
            if (now && d == day)
              Container(
                height: h,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                margin: const EdgeInsets.symmetric(horizontal: 2),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: doneColor,
                  borderRadius: BorderRadius.circular(h / 2),
                ),
                child: Text(
                  '$d',
                  style: t.textTheme.labelLarge?.copyWith(
                    color: const Color(0xFF151A3B),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              )
            else
              Expanded(
                child: Container(
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(
                    color: on.withValues(
                      alpha: d < day || !now && day > 0 ? 0.55 : 0.16,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _CarryCard extends ConsumerStatefulWidget {
  const _CarryCard({required this.goals, required this.month});

  final List<GoalStatus> goals;
  final String month;

  @override
  ConsumerState<_CarryCard> createState() => _CarryCardState();
}

class _CarryCardState extends ConsumerState<_CarryCard> {
  bool _busy = false;

  Future<void> _go() async {
    if (_busy) return;
    _busy = true;
    final repo = ref.read(goalRepositoryProvider);
    for (final g in widget.goals) {
      await repo.carryOver(g, widget.month);
    }
    _busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final n = widget.goals.length;
    return InnerCard(
      radius: 24,
      padding: const EdgeInsets.all(20),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                n == 1
                    ? 'One goal from last month is not finished'
                    : '$n goals from last month are not finished',
                style: t.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                [for (final g in widget.goals) g.goal.title].join(', '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: t.textTheme.bodyMedium?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          FilledButton.tonal(
            onPressed: _go,
            child: const Text('Continue this month'),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.name, required this.onIdea});

  final String name;
  final ValueChanged<GoalIdea> onIdea;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return InnerCard(
      radius: 24,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Two or three goals are enough',
            style: t.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Start from an idea and change it:',
            style: t.textTheme.bodyMedium?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          for (final i in goalIdeas)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  tileColor: t.colorScheme.primary.withValues(alpha: 0.05),
                  leading: Icon(goalIcon(i.kind)),
                  title: Text(switch (i.kind) {
                    GoalKind.steps => i.title,
                    GoalKind.habit =>
                      '${i.title} on ${goalNumber(i.target)} days',
                    GoalKind.number =>
                      '${i.title} ${goalNumber(i.target)} ${i.unit}',
                  }),
                  subtitle: Text(switch (i.kind) {
                    GoalKind.steps => 'Split it into steps, a few each week',
                    GoalKind.habit =>
                      'Counts by itself when you tick the habit',
                    GoalKind.number => 'Log a little each day',
                  }),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => onIdea(i),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
