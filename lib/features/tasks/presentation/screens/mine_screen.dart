import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/layout/responsive.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/widgets/soft_ui.dart';
import '../../../dashboard/presentation/dashboard_section.dart';
import '../../../dashboard/presentation/streak_score_card.dart';
import '../../domain/calendar.dart';
import '../../domain/progress.dart';
import '../../../shell/presentation/top_nav.dart';
import '../providers/calendar_providers.dart';

enum _Period { week, month, year }

/// "Progress": how this week goes and what to change, the month's charts, and
/// the year.
class MineScreen extends ConsumerStatefulWidget {
  const MineScreen({super.key});

  @override
  ConsumerState<MineScreen> createState() => _MineScreenState();
}

class _MineScreenState extends ConsumerState<MineScreen> {
  _Period _period = _Period.week;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final stats = ref.watch(progressProvider);
    final today = ref.watch(todayProvider);
    final title = Text(
      'Progress',
      style: t.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      ),
    );
    final periods = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 250),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<_Period>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            visualDensity: VisualDensity.compact,
            backgroundColor: t.colorScheme.surfaceContainerHigh,
            selectedBackgroundColor: t.colorScheme.primary,
            selectedForegroundColor: t.colorScheme.onPrimary,
            side: BorderSide.none,
          ),
          segments: const [
            ButtonSegment(
              value: _Period.week,
              label: Text('Week', maxLines: 1),
            ),
            ButtonSegment(
              value: _Period.month,
              label: Text('Month', maxLines: 1),
            ),
            ButtonSegment(
              value: _Period.year,
              label: Text('Year', maxLines: 1),
            ),
          ],
          selected: {_period},
          onSelectionChanged: (s) => setState(() => _period = s.first),
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            if (topNavInline(context))
              MainPageHeader(left: title, right: periods)
            else
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [title, periods],
              ),
            const SizedBox(height: 14),
            ...stats.when(
              loading: () => const [
                Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (e, _) => [
                Center(child: Text('Something went wrong: $e')),
              ],
              data: (s) => _content(s, today),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(ProgressStats stats, DateTime today) {
    final empty =
        stats.completedInWindow == 0 &&
        stats.weekPlanned == 0 &&
        stats.planned30 == 0;
    return [
      if (empty) const _EmptyHint(),
      ...switch (_period) {
        _Period.week => [
          StreakScoreCard(stats: stats, today: today),
          const SizedBox(height: 14),
          WeekSection(stats: stats),
        ],
        _Period.month => [MonthSection(stats: stats)],
        _Period.year => [
          _HeatmapCard(stats: stats, today: today),
          const SizedBox(height: 14),
          _RecentCard(stats: stats, today: today),
        ],
      },
    ];
  }
}

String _percent(double? r) => r == null ? '–' : '${(r * 100).round()}%';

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
    return InnerCard(
      radius: 24,
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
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
  const _BigStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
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
                  value: _percent(d.yearRate),
                  label: d.yearPlanned == 0
                      ? 'Completion, past year'
                      : 'Done, past year (${d.yearDone} of ${d.yearPlanned})',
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
          TileRows(
            columns: Responsive.columns(
              MediaQuery.sizeOf(context).width /
                  MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0),
              max: 2,
            ),
            gap: 48,
            children: [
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

    return InnerCard(
      radius: 24,
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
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
