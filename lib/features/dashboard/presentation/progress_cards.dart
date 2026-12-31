import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../goals/domain/goal.dart';
import '../../goals/presentation/goal_providers.dart';
import '../../goals/presentation/goal_widgets.dart' show GoalBar, behindColor;
import '../../habits/domain/habit.dart';
import '../../habits/presentation/habit_providers.dart';
import '../../tasks/domain/calendar.dart' show startOfWeek;
import '../../tasks/domain/progress.dart';
import '../../tasks/domain/reschedule.dart' show missedTasks;
import '../../tasks/presentation/providers/task_providers.dart';
import '../../tasks/presentation/widgets/status_colors.dart'
    show doneColor, lateColor, upcomingColor;
import '../domain/progress_insights.dart';
import 'dashboard_section.dart' show DashCard;

/// Up to three things worth knowing, each with the page that helps.
class InsightsCard extends ConsumerWidget {
  const InsightsCard({super.key, required this.stats});

  final ProgressStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final today = ref.watch(todayProvider);
    final list = progressInsights(
      stats: stats,
      // The ones the calendar can give a new day (no repeating tasks).
      overdue: missedTasks(
        ref.watch(allTasksProvider).value ?? const [],
        today,
      ).length,
      goals: ref.watch(monthGoalsProvider(monthKey(today))) ?? const [],
      habits: ref.watch(habitsProvider).value ?? const [],
      habitDoneDays: ref.watch(habitDoneDaysProvider).value ?? const {},
      today: today,
    );
    return DashCard(
      title: 'What stands out',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (list.isEmpty)
            Text(
              'Nothing yet. After about a week of tasks, patterns show up '
              'here.',
              style: t.textTheme.bodyMedium?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          for (final i in list) _InsightRow(i),
        ],
      ),
    );
  }
}

class _InsightRow extends StatelessWidget {
  const _InsightRow(this.insight);

  final Insight insight;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final (icon, color) = switch (insight.kind) {
      InsightKind.goal => (CupertinoIcons.flag, behindColor),
      InsightKind.late => (CupertinoIcons.exclamationmark_circle, lateColor),
      InsightKind.tooMuch => (CupertinoIcons.tray_full, upcomingColor),
      InsightKind.weekday => (CupertinoIcons.calendar, upcomingColor),
      InsightKind.habit => (CupertinoIcons.flame, behindColor),
      InsightKind.good => (CupertinoIcons.star, doneColor),
    };
    final route = insight.route;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: route == null ? null : () => context.go(route),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              IconBadge(icon, color: color, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      insight.title,
                      style: t.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      insight.detail,
                      style: t.textTheme.bodyMedium?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (route != null) const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// This month's goals with their pace.
class MonthGoalsCard extends ConsumerWidget {
  const MonthGoalsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final today = ref.watch(todayProvider);
    final goals =
        ref.watch(monthGoalsProvider(monthKey(today))) ?? const <GoalStatus>[];
    return DashCard(
      title: '${DateFormat.MMMM().format(today)} goals',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (goals.isEmpty) ...[
            Text(
              'No goals this month yet.',
              style: t.textTheme.bodyMedium?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.go('/goals'),
              child: const Text('Plan the month'),
            ),
          ],
          for (final g in goals)
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.push('/goals/${g.goal.id}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 10,
                        children: [
                          Text(
                            g.goal.title,
                            style: t.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            g.pace == GoalPace.empty
                                ? 'No steps yet'
                                : g.amountText,
                            style: t.textTheme.bodyMedium?.copyWith(
                              color: t.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      GoalBar(g, height: 8),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Every habit with the seven days of this week.
class HabitsWeekCard extends ConsumerWidget {
  const HabitsWeekCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final muted = t.colorScheme.onSurfaceVariant;
    final today = ref.watch(todayProvider);
    final monday = startOfWeek(today);
    final week = [
      for (var i = 0; i < 7; i++)
        DateTime(monday.year, monday.month, monday.day + i),
    ];
    final habits = ref.watch(habitsProvider).value ?? const <Habit>[];
    final done = ref.watch(habitDoneDaysProvider).value ?? const {};
    const cell = 24.0;

    Widget dot(Habit h, DateTime d) {
      final on = done[h.id]?.contains(dayKey(d)) ?? false;
      final due = h.scheduledOn(d);
      final future = d.isAfter(today);
      return SizedBox(
        width: cell,
        child: Center(
          child: Container(
            width: due || on ? 18 : 6,
            height: due || on ? 18 : 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on
                  ? doneColor
                  : future && due
                  ? null
                  : t.colorScheme.primary.withValues(alpha: 0.10),
              border: !on && due && (future || d == today)
                  ? Border.all(
                      color: d == today
                          ? t.colorScheme.primary
                          : t.colorScheme.outlineVariant,
                      width: d == today ? 1.6 : 1,
                    )
                  : null,
            ),
          ),
        ),
      );
    }

    return DashCard(
      title: 'Habits this week',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (habits.isEmpty) ...[
            Text(
              'No habits yet.',
              style: t.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.go('/habits'),
              child: const Text('Add a habit'),
            ),
          ] else
            ExcludeSemantics(
              child: Row(
                children: [
                  const Spacer(),
                  for (final d in week)
                    SizedBox(
                      width: cell,
                      child: Center(
                        child: Text(
                          DateFormat.E().format(d).substring(0, 1),
                          style: t.textTheme.labelMedium?.copyWith(
                            color: muted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          for (final h in habits)
            Semantics(
              label:
                  '${h.name}: '
                  '${week.where((d) => done[h.id]?.contains(dayKey(d)) ?? false).length}'
                  ' days this week',
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          h.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(width: 8),
                      for (final d in week) dot(h, d),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// How many goals were reached in each of the last months that had any.
class GoalMonthsCard extends ConsumerWidget {
  const GoalMonthsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final now = monthKey(ref.watch(todayProvider));
    final months = <String, List<GoalStatus>>{};
    for (final g in ref.watch(goalStatusesProvider) ?? const <GoalStatus>[]) {
      if (g.goal.month.compareTo(now) <= 0) {
        months.putIfAbsent(g.goal.month, () => []).add(g);
      }
    }
    final keys = months.keys.toList()..sort((a, b) => b.compareTo(a));
    return DashCard(
      title: 'Goals reached',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (keys.isEmpty)
            Text(
              'Set goals for the month and see here how each month went.',
              style: t.textTheme.bodyMedium?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          for (final k in keys.take(6))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    '${DateFormat.yMMM().format(DateTime.parse('$k-01'))}: '
                    '${months[k]!.where((g) => g.pace == GoalPace.reached).length}'
                    ' of ${months[k]!.length}',
                    style: t.textTheme.titleSmall,
                  ),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (final g in months[k]!)
                        Tooltip(
                          message: g.goal.title,
                          child: Container(
                            width: 28,
                            height: 10,
                            decoration: BoxDecoration(
                              color: g.pace == GoalPace.reached
                                  ? doneColor
                                  : t.colorScheme.primary.withValues(
                                      alpha: 0.12,
                                    ),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
