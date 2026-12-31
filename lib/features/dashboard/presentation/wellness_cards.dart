import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../daylog/domain/day_log.dart';
import '../../daylog/presentation/day_log_providers.dart';
import '../../habits/domain/habit.dart' show dayKey;

const _water = Color(0xFF4FA3E0);
const _missed = Color(0xFFE5484D);
const _sun = Color(0xFFE8A13A);
const _moon = Color(0xFF534AB7);

String _clock(int m) =>
    DateFormat('h:mm a').format(DateTime(2000, 1, 1, m ~/ 60, m % 60));

/// The last 7 days (oldest first) with their logs.
List<(DateTime, DayLog?)> _week(WidgetRef ref) {
  final today = ref.watch(todayProvider);
  final logs = ref.watch(weekLogsProvider).value ?? const {};
  return [
    for (var back = 6; back >= 0; back--)
      () {
        final d = DateTime(today.year, today.month, today.day - back);
        return (d, logs[dayKey(d)]);
      }(),
  ];
}

class _Card extends StatelessWidget {
  const _Card({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.child,
    this.subtitleColor,
  });

  final IconData icon;
  final Color color;
  final String title, subtitle;
  final Color? subtitleColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return InnerCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.textTheme.bodySmall?.copyWith(
              color: subtitleColor ?? t.colorScheme.onSurfaceVariant,
              fontWeight: subtitleColor == null ? null : FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Water for the last 7 days against each day's goal; missed days in red.
class WaterWeekCard extends ConsumerWidget {
  const WaterWeekCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final week = _week(ref);
    final today = ref.watch(todayProvider);
    final goalNow = week.last.$2?.waterGoal ?? defaultWaterGoal;
    var met = 0, missed = 0;
    for (final (d, log) in week) {
      final goal = log?.waterGoal ?? defaultWaterGoal;
      final water = log?.water ?? 0;
      if (water >= goal) {
        met++;
      } else if (d.isBefore(today)) {
        missed++;
      }
    }
    final top = [
      goalNow,
      for (final (_, l) in week) l?.water ?? 0,
    ].reduce((a, b) => a > b ? a : b).toDouble();

    return _Card(
      icon: CupertinoIcons.drop,
      color: _water,
      title: 'Water this week',
      subtitle: missed == 0
          ? 'Goal ${litresOf(goalNow)} a day · met $met of 7 days'
          : 'Goal missed on $missed ${missed == 1 ? 'day' : 'days'} · '
                'met $met of 7',
      subtitleColor: missed > 0 ? _missed : null,
      child: SizedBox(
        height: 130,
        child: Stack(
          children: [
            // Goal line.
            Positioned(
              left: 0,
              right: 0,
              // The line is in the middle of this row: half of it is below.
              bottom: 18 + (130 - 18 - 16) * goalNow / top - 8,
              height: 16,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 1.5,
                      color: _water.withValues(alpha: 0.5),
                    ),
                  ),
                  const SizedBox(width: 4),
                  FittedBox(
                    child: Text(
                      litresOf(goalNow),
                      style: t.textTheme.labelSmall?.copyWith(color: _water),
                    ),
                  ),
                ],
              ),
            ),
            Positioned.fill(
              right: 30,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (d, log) in week)
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final goal = log?.waterGoal ?? defaultWaterGoal;
                          final water = log?.water ?? 0;
                          final ok = water >= goal;
                          final past = d.isBefore(today);
                          final color = ok
                              ? _water
                              : past
                              ? _missed
                              : _water.withValues(alpha: 0.45);
                          return Semantics(
                            label:
                                '${DateFormat.EEEE().format(d)}: '
                                '${litresOf(water)} of ${litresOf(goal)}'
                                '${!ok && past ? ', missed' : ''}',
                            child: ExcludeSemantics(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Container(
                                    width: 14,
                                    height: water == 0
                                        ? 3
                                        : (130 - 18 - 16) * water / top,
                                    decoration: BoxDecoration(
                                      color: water == 0
                                          ? (past
                                                ? _missed.withValues(alpha: 0.5)
                                                : t
                                                      .colorScheme
                                                      .surfaceContainerHighest)
                                          : color,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  SizedBox(
                                    height: 14,
                                    child: Text(
                                      DateFormat.E().format(d).substring(0, 1),
                                      style: t.textTheme.labelSmall?.copyWith(
                                        fontSize: 10,
                                        fontWeight: d == today
                                            ? FontWeight.w700
                                            : null,
                                        color: t.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wake-up to wind-down for each of the last 7 days on a 24-hour line.
class RhythmWeekCard extends ConsumerWidget {
  const RhythmWeekCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final week = _week(ref);
    final wakes = [
      for (final (_, l) in week)
        if (l?.wakeMinutes != null) l!.wakeMinutes!,
    ];
    final beds = [
      for (final (_, l) in week)
        if (l?.bedMinutes != null)
          // After midnight counts as late evening for the average.
          l!.bedMinutes! < 12 * 60 ? l.bedMinutes! + 1440 : l.bedMinutes!,
    ];
    int? avg(List<int> v) =>
        v.isEmpty ? null : (v.reduce((a, b) => a + b) / v.length).round();
    final aw = avg(wakes), ab = avg(beds);

    return _Card(
      icon: CupertinoIcons.sun_max,
      color: _sun,
      title: 'Wake-up and sleep this week',
      subtitle: aw == null && ab == null
          ? 'Log Woke up and Wind-down on Home to fill this in'
          : 'Avg wake-up ${aw == null ? '–' : _clock(aw)} · '
                'avg wind-down ${ab == null ? '–' : _clock(ab % 1440)}',
      child: LayoutBuilder(
        builder: (context, box) {
          // Narrow: no time column (the times are in the bar's label).
          final timeW = box.maxWidth >= 420 ? 118.0 : 0.0;
          return Column(
            children: [
              for (final (d, log) in week)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 30,
                        child: Text(
                          DateFormat.E().format(d),
                          style: t.textTheme.labelSmall?.copyWith(
                            color: t.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Semantics(
                          label:
                              '${DateFormat.EEEE().format(d)}: woke '
                              '${log?.wakeMinutes == null ? 'not logged' : _clock(log!.wakeMinutes!)}, '
                              'wind-down '
                              '${log?.bedMinutes == null ? 'not logged' : _clock(log!.bedMinutes!)}',
                          child: ExcludeSemantics(
                            child: SizedBox(
                              height: 14,
                              child: CustomPaint(
                                painter: _DayBarPainter(
                                  wake: log?.wakeMinutes,
                                  bed: log?.bedMinutes,
                                  track: t.colorScheme.surfaceContainerHighest,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (timeW > 0)
                        SizedBox(
                          width: timeW,
                          child: Text(
                            log?.wakeMinutes == null && log?.bedMinutes == null
                                ? '—'
                                : '${log?.wakeMinutes == null ? '?' : _clock(log!.wakeMinutes!)}'
                                      ' – '
                                      '${log?.bedMinutes == null ? '?' : _clock(log!.bedMinutes!)}',
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.textTheme.labelSmall,
                          ),
                        ),
                    ],
                  ),
                ),
              Padding(
                padding: EdgeInsets.only(left: 30, right: timeW, top: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final l
                        in timeW > 0
                            ? const ['12a', '6a', '12p', '6p', '12a']
                            : const ['12a', '12p', '12a'])
                      Text(
                        l,
                        style: t.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: t.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DayBarPainter extends CustomPainter {
  _DayBarPainter({required this.wake, required this.bed, required this.track});

  final int? wake, bed;
  final Color track;

  @override
  void paint(Canvas canvas, Size s) {
    final y = s.height / 2;
    double x(int m) => s.width * (m.clamp(0, 1440)) / 1440;
    canvas.drawRRect(
      RRect.fromLTRBR(0, y - 3, s.width, y + 3, const Radius.circular(3)),
      Paint()..color = track,
    );
    final w = wake, b = bed;
    if (w != null) {
      // Bedtime after midnight runs to the end of the line.
      final end = b == null ? null : (b > w ? b : 1440);
      if (end != null) {
        final rect = Rect.fromLTRB(x(w), y - 4, x(end), y + 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(4)),
          Paint()
            ..shader = const LinearGradient(colors: [_sun, _moon])
                .createShader(rect),
        );
      }
      canvas.drawCircle(Offset(x(w), y), 5, Paint()..color = _sun);
    }
    if (b != null) {
      final bx = w != null && b < w ? s.width : x(b);
      canvas.drawCircle(Offset(bx, y), 5, Paint()..color = _moon);
    }
  }

  @override
  bool shouldRepaint(_DayBarPainter old) =>
      old.wake != wake || old.bed != bed || old.track != track;
}
