import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/harmonize.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../tasks/domain/progress.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/widgets/status_colors.dart' show doneColor;
import '../domain/dashboard.dart';
import 'dashboard_providers.dart';
import 'progress_cards.dart';
import 'wellness_cards.dart';

/// Progress > Week: what stands out, the goals and habits behind it, and the
/// days of this week.
class WeekSection extends ConsumerWidget {
  const WeekSection({super.key, required this.stats});

  final ProgressStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(dashboardProvider).value;
    if (data == null) return const SizedBox.shrink();
    return _Masonry([
      InsightsCard(stats: stats),
      const MonthGoalsCard(),
      const HabitsWeekCard(),
      _WeekBarsCard(data),
      const WaterWeekCard(),
      const RhythmWeekCard(),
      _FocusCard(data),
    ]);
  }
}

/// Progress > Month: completion, activity, where the time went, goals.
class MonthSection extends ConsumerWidget {
  const MonthSection({super.key, required this.stats});

  final ProgressStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(dashboardProvider).value;
    if (data == null) return const SizedBox.shrink();
    return _Masonry([
      _RingCard(data),
      _MonthCard(data, stats),
      _CategoryDonutCard(data),
      const GoalMonthsCard(),
      _TrendCard(data),
      _MonthsCard(data),
      _PriorityCard(data),
    ]);
  }
}

/// Cards in 1 to 3 columns, each as tall as it needs.
class _Masonry extends StatelessWidget {
  const _Masonry(this.cards);

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth / scale;
        final cols = width >= 1050
            ? 3
            : width >= 680
            ? 2
            : 1;
        final columns = List.generate(cols, (_) => <Widget>[]);
        for (var i = 0; i < cards.length; i++) {
          columns[i % cols].add(
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: FadeSlideIn(index: i, child: cards[i]),
            ),
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var c = 0; c < cols; c++) ...[
              if (c > 0) const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: columns[c],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// A white card with a title row.
class DashCard extends StatelessWidget {
  const DashCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return InnerCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: t.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: t.colorScheme.outline),
      ),
      child: Text(
        text,
        style: t.textTheme.labelSmall?.copyWith(
          color: t.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- cards

class _RingCard extends StatelessWidget {
  const _RingCard(this.d);

  final DashboardData d;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return DashCard(
      title: 'Completion',
      child: Column(
        children: [
          Text(
            'Last 30 days',
            style: t.textTheme.bodyMedium?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: RingProgress(
              value: d.rate30,
              size: 160,
              caption: 'Done in the last 30 days',
            ),
          ),
          const SizedBox(height: 14),
          Text(
            d.planned30 == 0
                ? 'Nothing planned in the last 30 days.'
                : '${d.done30} of ${d.planned30} planned tasks done.',
            textAlign: TextAlign.center,
            style: t.textTheme.bodyMedium?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard(this.d);

  final DashboardData d;

  @override
  Widget build(BuildContext context) {
    final c = chartColors(Theme.of(context).colorScheme);
    final fmt = DateFormat.Md();
    return DashCard(
      title: 'Done vs planned',
      trailing: const _Chip('14 days'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SmoothLineChart(
            semanticsLabel:
                'Done and planned tasks per day for the last 14 days. '
                'Total done ${d.days.fold<int>(0, (a, b) => a + b.done)}.',
            labels: [for (final x in d.days) fmt.format(x.day)],
            series: [
              LineSeries('Done', [
                for (final x in d.days) x.done.toDouble(),
              ], c[0]),
              LineSeries('Planned', [
                for (final x in d.days) x.planned.toDouble(),
              ], c[1]),
            ],
          ),
          const SizedBox(height: 10),
          ChartLegend([('Done', c[0]), ('Planned', c[1])]),
        ],
      ),
    );
  }
}

class _MonthCard extends StatefulWidget {
  const _MonthCard(this.d, this.stats);

  final DashboardData d;
  final ProgressStats stats;

  @override
  State<_MonthCard> createState() => _MonthCardState();
}

class _MonthCardState extends State<_MonthCard> {
  late DateTime _month = DateTime(widget.d.today.year, widget.d.today.month);

  void _move(int by) =>
      setState(() => _month = DateTime(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final d = widget.d;
    final isThis = _month.year == d.today.year && _month.month == d.today.month;
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = DateTime(_month.year, _month.month).weekday - 1; // Monday
    final doneDays = {
      for (final x in widget.stats.year)
        if (x.done > 0 &&
            x.day.year == _month.year &&
            x.day.month == _month.month)
          x.day.day,
    };
    final style = t.textTheme.bodyMedium;
    return DashCard(
      title: DateFormat.yMMMM().format(_month),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Previous month',
            visualDensity: VisualDensity.compact,
            icon: const Icon(CupertinoIcons.chevron_left, size: 18),
            onPressed: () => _move(-1),
          ),
          IconButton(
            tooltip: 'Next month',
            visualDensity: VisualDensity.compact,
            icon: const Icon(CupertinoIcons.chevron_right, size: 18),
            onPressed: isThis ? null : () => _move(1),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              for (final w in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: style?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var row = 0; row * 7 < lead + days; row++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: () {
                      final n = row * 7 + col - lead + 1;
                      if (n < 1 || n > days) return const SizedBox(height: 34);
                      final today = isThis && n == d.today.day;
                      final done = doneDays.contains(n);
                      return SizedBox(
                        height: 34,
                        child: Center(
                          child: Container(
                            width: 30,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: done ? doneColor : null,
                              border: today
                                  ? Border.all(
                                      color: t.colorScheme.primary,
                                      width: 1.8,
                                    )
                                  : null,
                            ),
                            child: Text(
                              '$n',
                              style: style?.copyWith(
                                color: done ? const Color(0xFF151A3B) : null,
                                fontWeight: today
                                    ? FontWeight.w800
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                        ),
                      );
                    }(),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          ChartLegend([
            ('Today', t.colorScheme.primary),
            ('Something done', doneColor),
          ]),
        ],
      ),
    );
  }
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

class _WeekBarsCard extends StatelessWidget {
  const _WeekBarsCard(this.d);

  final DashboardData d;

  @override
  Widget build(BuildContext context) {
    final c = chartColors(Theme.of(context).colorScheme);
    return DashCard(
      title: 'Tasks by day',
      child: GroupedBarChart(
        labels: _weekdays,
        series: [
          LineSeries('Done', [for (final w in d.week) w.done.toDouble()], c[0]),
          LineSeries('Open', [for (final w in d.week) w.open.toDouble()], c[1]),
        ],
      ),
    );
  }
}

class _FocusCard extends StatelessWidget {
  const _FocusCard(this.d);

  final DashboardData d;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final total = d.focusMinutes.fold<int>(0, (a, b) => a + b);
    return DashCard(
      title: 'Focus',
      trailing: _Chip(
        total >= 60 ? '${total ~/ 60} h ${total % 60} min' : '$total min',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            total == 0
                ? 'No focus time yet this week'
                : 'Minutes focused each day this week',
            style: t.textTheme.bodyMedium?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          if (total == 0)
            OutlinedButton(
              onPressed: () => context.go('/pomodoro'),
              child: const Text('Start a focus session'),
            )
          else
            SmoothLineChart(
              height: 130,
              semanticsLabel: 'Focus minutes this week: $total',
              labels: _weekdays,
              series: [
                LineSeries('Minutes', [
                  for (final m in d.focusMinutes) m.toDouble(),
                ], t.colorScheme.primary),
              ],
            ),
        ],
      ),
    );
  }
}

/// Category colour toned to the theme; "No category" is grey.
Color _catColor(DashboardData d, String? id, ColorScheme s) {
  final c = id == null ? null : d.categories[id];
  if (c == null) return s.onSurfaceVariant.withValues(alpha: 0.5);
  return harmonize(Color(c.colorValue), s);
}

String _catName(DashboardData d, String? id) =>
    id == null ? 'No category' : (d.categories[id]?.name ?? 'Other');

class _CategoryDonutCard extends StatelessWidget {
  const _CategoryDonutCard(this.d);

  final DashboardData d;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final top = d.categoryShare.take(4).toList();
    final rest = d.categoryShare.skip(4).fold<int>(0, (a, b) => a + b.value);
    return DashCard(
      title: 'Done by category',
      trailing: const _Chip('30 days'),
      child: Center(
        child: DonutChart(
          center: '${d.done30}',
          caption: 'done',
          segments: [
            for (final e in top)
              (_catName(d, e.key), e.value.toDouble(), _catColor(d, e.key, s)),
            if (rest > 0) ('Other', rest.toDouble(), s.outline),
          ],
        ),
      ),
    );
  }
}

class _MonthsCard extends StatelessWidget {
  const _MonthsCard(this.d);

  final DashboardData d;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    // The 4 biggest categories over these months, the rest as "Other".
    final totals = <String?, int>{};
    for (final m in d.months) {
      m.byCategory.forEach((k, v) => totals[k] = (totals[k] ?? 0) + v);
    }
    final keys =
        (totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .take(4)
            .map((e) => e.key)
            .toList();
    final hasOther = totals.keys.any((k) => !keys.contains(k));
    final fmt = DateFormat.MMM();
    return DashCard(
      title: 'Done by month',
      child: totals.isEmpty
          ? const _Empty('Finish tasks to see your months.')
          : StackedBarRows(
              names: [
                for (final k in keys) _catName(d, k),
                if (hasOther) 'Other',
              ],
              colors: [
                for (final k in keys) _catColor(d, k, s),
                if (hasOther) s.outline,
              ],
              rows: [
                for (final m in d.months)
                  (
                    fmt.format(m.month).toUpperCase(),
                    [
                      for (final k in keys) (m.byCategory[k] ?? 0).toDouble(),
                      if (hasOther)
                        m.byCategory.entries
                            .where((e) => !keys.contains(e.key))
                            .fold<double>(0, (a, b) => a + b.value),
                    ],
                  ),
              ],
            ),
    );
  }
}

class _PriorityCard extends StatelessWidget {
  const _PriorityCard(this.d);

  final DashboardData d;

  @override
  Widget build(BuildContext context) {
    final c = chartColors(Theme.of(context).colorScheme);
    int n(Priority p) => d.openByPriority[p] ?? 0;
    final open = d.openByPriority.values.fold<int>(0, (a, b) => a + b);
    return DashCard(
      title: 'Open tasks by priority',
      trailing: _Chip('$open open'),
      child: SegmentedBar(
        parts: [
          ('High', n(Priority.high).toDouble(), c[1]),
          ('Medium', n(Priority.medium).toDouble(), c[0]),
          ('Low', n(Priority.low).toDouble(), c[2]),
          ('None', n(Priority.none).toDouble(), c[0].withValues(alpha: 0.35)),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return SizedBox(
      height: 60,
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: t.textTheme.bodyMedium?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
