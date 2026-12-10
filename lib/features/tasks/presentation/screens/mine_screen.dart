import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../../../core/theme/harmonize.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../domain/calendar.dart';
import '../../domain/progress.dart';
import '../../../shell/presentation/home_shell.dart';
import '../providers/calendar_providers.dart';

/// "Progress": year heatmap, today, streaks, this week and recent completion rate.
class MineScreen extends ConsumerWidget {
  const MineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(progressProvider);
    return Scaffold(
      appBar: AppBar(
        leading: const MenuButton(),
        title: const Text('Progress'),
      ),
      body: stats.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Something went wrong: $e')),
        data: (s) => _Content(stats: s, today: ref.watch(todayProvider)),
      ),
    );
  }
}

String _percent(double? r) => r == null ? '–' : '${(r * 100).round()}%';

String _days(int n) => n == 1 ? '1 day' : '$n days';

class _Content extends StatelessWidget {
  const _Content({required this.stats, required this.today});

  final ProgressStats stats;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final empty =
        stats.completedInWindow == 0 &&
        stats.weekPlanned == 0 &&
        stats.planned30 == 0;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (empty) const _EmptyHint(),
        FadeSlideIn(
          index: 0,
          child: _HeatmapCard(stats: stats, today: today),
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.insights_outlined),
            title: const Text('Weekly review'),
            subtitle: const Text('Done, missed, best day, habits and focus'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/review'),
          ),
        ),
        const SizedBox(height: 12),
        _CardGrid(
          cards: [
            _TodayCard(stat: stats.today),
            _StreakCard(current: stats.currentStreak, best: stats.bestStreak),
            _WeekCard(stats: stats, today: today),
            _RecentCard(stats: stats, today: today),
          ],
        ),
      ],
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        'Give your tasks a due date and complete them to see your progress '
        'build up here.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _BigStat extends StatelessWidget {
  const _BigStat({required this.value, required this.label, this.icon});

  final String value;
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 24, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
            ],
            // Scales down instead of overflowing on a narrow screen or with a
            // large system font.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: theme.textTheme.headlineMedium),
              ),
            ),
          ],
        ),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- today

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.stat});

  final DayStat stat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final planned = stat.planned;
    return _CardShell(
      title: 'Today',
      child: planned == 0
          ? Text(
              stat.done > 0
                  ? '${stat.done} completed, nothing else scheduled.'
                  : 'Nothing scheduled today.',
              style: theme.textTheme.bodyMedium,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BigStat(
                  value: '${stat.done} of $planned',
                  label: stat.allDone ? 'All done' : '${stat.open} to go',
                ),
                const SizedBox(height: 12),
                _SegmentBar(
                  done: stat.done,
                  open: stat.open,
                  height: 10,
                  label: '${stat.done} of $planned done today',
                ),
                const SizedBox(height: 8),
                _BarLegend(done: stat.done, open: stat.open),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------- streak

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.current, required this.best});

  final int current;
  final int best;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _CardShell(
      title: 'Streak',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _BigStat(
                  icon: Icons.local_fire_department,
                  value: _days(current),
                  label: 'Current',
                ),
              ),
              Expanded(
                child: _BigStat(
                  icon: Icons.emoji_events_outlined,
                  value: _days(best),
                  label: 'Best (past year)',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Days in a row with at least one completed task.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ week

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.stats, required this.today});

  final ProgressStats stats;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final planned = stats.weekPlanned;
    return _CardShell(
      title: 'This week',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BigStat(
            value: planned == 0 ? '–' : _percent(stats.weekRate),
            label: planned == 0
                ? 'Nothing scheduled this week'
                : '${stats.weekDone} of $planned done',
          ),
          const SizedBox(height: 16),
          _SegmentBar(
            done: stats.weekDone,
            open: planned - stats.weekDone,
            height: 10,
            label: '${stats.weekDone} of $planned done this week',
          ),
          const SizedBox(height: 8),
          _BarLegend(done: stats.weekDone, open: planned - stats.weekDone),
          const SizedBox(height: 12),
          for (final d in stats.week) _DayRow(stat: d, today: today),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 12,
    height: 12,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(3),
    ),
  );
}

/// One row of the week table: weekday, a segmented bar, done/scheduled.
class _DayRow extends StatelessWidget {
  const _DayRow({required this.stat, required this.today});

  final DayStat stat;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isToday = stat.day == today;
    final name = DateFormat.E().format(stat.day);
    return Semantics(
      label:
          '${DateFormat.EEEE().format(stat.day)}: '
          '${stat.done} of ${stat.planned} done',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              SizedBox(
                width: 40,
                child: Text(
                  name,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                    color: isToday ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: _SegmentBar(
                  done: stat.done,
                  open: stat.open,
                  height: 8,
                  emptyTrack: true,
                ),
              ),
              SizedBox(
                width: 48,
                child: Text(
                  stat.planned == 0 ? '–' : '${stat.done}/${stat.planned}',
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Segmented bar like the GitHub pull-request progress bar: a green part for
/// done, a grey part for what is still open, rounded ends, small gap.
class _SegmentBar extends StatelessWidget {
  const _SegmentBar({
    required this.done,
    required this.open,
    this.height = 8,
    this.label,
    this.emptyTrack = false,
  });

  final int done;
  final int open;
  final double height;
  final String? label;

  /// Draw a plain grey track when there is nothing at all.
  final bool emptyTrack;

  static const gap = 2.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final openColor = scheme.outlineVariant;
    final total = done + open;
    final radius = BorderRadius.circular(height / 2);

    Widget bar;
    if (total == 0) {
      bar = Container(
        height: height,
        decoration: BoxDecoration(
          color: emptyTrack ? openColor.withValues(alpha: 0.5) : openColor,
          borderRadius: radius,
        ),
      );
    } else {
      bar = SizedBox(
        height: height,
        child: Row(
          children: [
            if (done > 0)
              Expanded(
                flex: done,
                child: Container(
                  margin: EdgeInsets.only(right: open > 0 ? gap / 2 : 0),
                  decoration: BoxDecoration(
                    color: harmonize(const Color(0xFF2DA44E), scheme),
                    borderRadius: BorderRadius.horizontal(
                      left: radius.topLeft,
                      right: open > 0 ? Radius.zero : radius.topRight,
                    ),
                  ),
                ),
              ),
            if (open > 0)
              Expanded(
                flex: open,
                child: Container(
                  margin: EdgeInsets.only(left: done > 0 ? gap / 2 : 0),
                  decoration: BoxDecoration(
                    color: openColor,
                    borderRadius: BorderRadius.horizontal(
                      left: done > 0 ? Radius.zero : radius.topLeft,
                      right: radius.topRight,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }
    return label == null ? bar : Semantics(label: label, child: bar);
  }
}

class _BarLegend extends StatelessWidget {
  const _BarLegend({required this.done, required this.open});

  final int done;
  final int open;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 16,
      runSpacing: 4,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Swatch(
              color: harmonize(
                const Color(0xFF2DA44E),
                Theme.of(context).colorScheme,
              ),
            ),
            const SizedBox(width: 4),
            Text('$done done', style: style),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Swatch(color: scheme.outlineVariant),
            const SizedBox(width: 4),
            Text('$open open', style: style),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- recent

class _RecentCard extends StatelessWidget {
  const _RecentCard({required this.stats, required this.today});

  final ProgressStats stats;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = overallDetails(stats, today);
    final diff = d.doneThisMonth - d.doneLastMonth;
    final rows = <(IconData, String, String)>[
      (
        Icons.donut_large_outlined,
        'Past-year completion',
        d.yearRate == null
            ? '–'
            : '${_percent(d.yearRate)} (${d.yearDone} of ${d.yearPlanned})',
      ),
      (
        Icons.event_available_outlined,
        'Active days',
        '${d.activeDays} of ${d.daysInWindow}',
      ),
      (
        Icons.verified_outlined,
        'Perfect days',
        d.perfectDays == 0 ? '–' : '${d.perfectDays} (all done)',
      ),
      (
        Icons.emoji_events_outlined,
        'Best day',
        d.bestDay == null
            ? '–'
            : '${d.bestDayDone} ${d.bestDayDone == 1 ? 'task' : 'tasks'} · '
                  '${DateFormat.MMMEd().format(d.bestDay!)}',
      ),
      (
        Icons.bolt_outlined,
        'Average on active days',
        d.averagePerActiveDay == null
            ? '–'
            : '${d.averagePerActiveDay!.toStringAsFixed(1)} tasks',
      ),
      (
        Icons.calendar_view_week_outlined,
        'Most productive weekday',
        d.busiestWeekday == null
            ? '–'
            : DateFormat.EEEE().format(
                DateTime(2024, 1, d.busiestWeekday!), // 2024-01-01 is a Monday
              ),
      ),
      (
        Icons.compare_arrows,
        'This month vs last',
        '${d.doneThisMonth} vs ${d.doneLastMonth}'
            '${diff == 0 ? '' : ' (${diff > 0 ? '+' : ''}$diff)'}',
      ),
    ];
    return _CardShell(
      title: 'Overall',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _BigStat(
                  value: _percent(stats.rate30),
                  label: stats.planned30 == 0
                      ? 'Completion, last 30 days'
                      : 'Last 30 days (${stats.done30} of ${stats.planned30})',
                ),
              ),
              Expanded(
                child: _BigStat(
                  value: '${stats.completedInWindow}',
                  label: 'Completed, past year',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  Icon(
                    r.$1,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 5,
                    child: Text(
                      r.$2,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 6,
                    child: Text(
                      r.$3,
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- heatmap

/// A year of completed tasks as a grid like GitHub's contribution graph:
/// one column per week (Sunday first), one row per weekday, darker green =
/// more tasks done that day.
class _HeatmapCard extends StatelessWidget {
  const _HeatmapCard({required this.stats, required this.today});

  final ProgressStats stats;
  final DateTime today;

  static const gap = 3.0;

  /// Darker/stronger = more tasks done, in the theme's own accent.
  static Color level(int n, ColorScheme scheme) {
    if (n <= 0) return scheme.onSurface.withValues(alpha: 0.08);
    final a = n == 1 ? 0.32 : (n == 2 ? 0.55 : (n <= 4 ? 0.78 : 1.0));
    return scheme.primary.withValues(alpha: a);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brightness = theme.brightness;
    final label = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    // Pad the front so the first column starts on a Sunday.
    final days = stats.year;
    final lead = days.isEmpty ? 0 : days.first.day.weekday % 7;
    final slots = <DayStat?>[for (var i = 0; i < lead; i++) null, ...days];
    final weeks = (slots.length / 7).ceil();
    final total = stats.completedInWindow;

    Widget gridFor(double cell) {
      return SizedBox(
        width: weeks * (cell + gap),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Month names above the first column of each month.
            SizedBox(
              height: 18,
              child: Stack(
                children: [
                  for (var w = 0; w < weeks; w++)
                    if (_monthStart(slots, w) case final m?)
                      Positioned(
                        left: w * (cell + gap),
                        child: Text(DateFormat.MMM().format(m), style: label),
                      ),
                ],
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var w = 0; w < weeks; w++)
                  Padding(
                    padding: const EdgeInsets.only(right: gap),
                    child: Column(
                      children: [
                        for (var d = 0; d < 7; d++)
                          _cell(slots, w * 7 + d, brightness, scheme, cell),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                total == 1
                    ? '1 task completed in the last year'
                    : '$total tasks completed in the last year',
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, box) {
                const labelW = 34.0;
                // Fill the card when the year fits, otherwise scroll sideways
                // (starting at today).
                final fit = (box.maxWidth - labelW) / weeks - gap;
                final cell = fit.clamp(11.0, 26.0);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 18),
                        for (var d = 0; d < 7; d++)
                          SizedBox(
                            height: cell + gap,
                            width: labelW,
                            child: d == 1 || d == 3 || d == 5
                                ? Text(
                                    ['', 'Mon', '', 'Wed', '', 'Fri', ''][d],
                                    style: label,
                                  )
                                : null,
                          ),
                      ],
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        reverse: true,
                        child: gridFor(cell),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Less', style: label),
                const SizedBox(width: 6),
                for (final n in [0, 1, 2, 3, 5])
                  Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: level(n, Theme.of(context).colorScheme),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                const SizedBox(width: 3),
                Text('More', style: label),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _cell(
    List<DayStat?> slots,
    int i,
    Brightness brightness,
    ColorScheme scheme,
    double cell,
  ) {
    final s = i < slots.length ? slots[i] : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: gap),
      child: Tooltip(
        message: s == null
            ? ''
            : '${s.done} done on ${DateFormat.MMMd().format(s.day)}',
        child: Container(
          width: cell,
          height: cell,
          decoration: BoxDecoration(
            color: s == null ? Colors.transparent : level(s.done, scheme),
            borderRadius: BorderRadius.circular(3),
            border: s != null && s.day == today
                ? Border.all(color: scheme.primary, width: 1.2)
                : null,
          ),
        ),
      ),
    );
  }

  /// The month starting in week column [w], if its first day falls there.
  static DateTime? _monthStart(List<DayStat?> slots, int w) {
    for (var d = 0; d < 7; d++) {
      final i = w * 7 + d;
      if (i >= slots.length) break;
      final s = slots[i];
      if (s != null && s.day.day <= 7 && s.day.day == 1 + 0 && d >= 0) {
        return s.day;
      }
    }
    return null;
  }
}

/// The four summary cards in a 2 x 2 grid (one column on a narrow phone, where
/// half a screen would be too tight to read).
class _CardGrid extends StatelessWidget {
  const _CardGrid({required this.cards});

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final two = box.maxWidth >= 520;
        Widget item(int i) => FadeSlideIn(index: i + 1, child: cards[i]);
        if (!two) {
          return Column(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                item(i),
              ],
            ],
          );
        }
        Widget row(int a, int b) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: item(a)),
              const SizedBox(width: 12),
              Expanded(child: item(b)),
            ],
          ),
        );
        return Column(
          children: [row(0, 1), const SizedBox(height: 12), row(2, 3)],
        );
      },
    );
  }
}
