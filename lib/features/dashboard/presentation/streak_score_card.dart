import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../tasks/domain/calendar.dart' show DayStat, startOfWeek;
import '../../tasks/domain/progress.dart';
import '../../tasks/presentation/widgets/status_colors.dart' show doneColor;
import '../domain/dashboard.dart';

const _flame = Color(0xFFFF8A3D);

/// Top of Progress > Week: the week's score (a gauge), the streak, the seven
/// days as dots and the way to the weekly review.
class StreakScoreCard extends StatelessWidget {
  const StreakScoreCard({super.key, required this.stats, required this.today});

  final ProgressStats stats;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final on = t.colorScheme.onPrimary;
    final accent = on.computeLuminance() > 0.5 ? doneColor : on;
    final soft = on.withValues(alpha: 0.80);
    final score = weeklyScore(stats.week, today);
    // Up to today, like the score; compared with the same days last week.
    final monday = startOfWeek(today);
    var done = 0, planned = 0, before = 0;
    for (final d in stats.week) {
      if (d.day.isAfter(today)) continue;
      done += d.done;
      planned += d.planned;
    }
    final from = DateTime(monday.year, monday.month, monday.day - 7);
    final to = DateTime(today.year, today.month, today.day - 7);
    for (final d in stats.year) {
      if (!d.day.isBefore(from) && !d.day.isAfter(to)) before += d.done;
    }
    final diff = done - before;

    Widget group(Widget mark, String over, String big, String small) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 16),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                over,
                style: t.textTheme.titleSmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                big,
                style: t.textTheme.headlineSmall?.copyWith(
                  color: on,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(small, style: t.textTheme.bodyMedium?.copyWith(color: soft)),
            ],
          ),
        ),
      ],
    );

    final gauge = SizedBox.square(
      dimension: 88,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: (score ?? 0) / 100),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, k, _) => CustomPaint(
          painter: _GaugePainter(
            k: k,
            track: on.withValues(alpha: 0.16),
            color: accent,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: FittedBox(
                child: Text(
                  score == null ? '–' : '$score',
                  style: t.textTheme.headlineSmall?.copyWith(
                    color: on,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final flame = Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _flame.withValues(alpha: 0.18),
      ),
      child: const Icon(CupertinoIcons.flame_fill, color: _flame, size: 30),
    );

    Widget dot(DayStat d) {
      final future = d.day.isAfter(today);
      return Semantics(
        label:
            '${DateFormat.EEEE().format(d.day)}: '
            '${d.done} of ${d.planned} done',
        child: ExcludeSemantics(
          child: SizedBox(
            width: 34,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: d.done > 0
                        ? accent
                        : on.withValues(alpha: future ? 0 : 0.16),
                    border: d.day == today
                        ? Border.all(color: on, width: 2)
                        : future
                        ? Border.all(color: on.withValues(alpha: 0.3))
                        : null,
                  ),
                  child: d.allDone
                      ? Icon(
                          Icons.check,
                          size: 16,
                          color: t.colorScheme.primary,
                        )
                      : null,
                ),
                const SizedBox(height: 4),
                Text(
                  DateFormat.E().format(d.day).substring(0, 1),
                  style: t.textTheme.labelMedium?.copyWith(color: soft),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: t.colorScheme.primary,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 28,
          runSpacing: 20,
          children: [
            group(
              gauge,
              'Weekly score',
              scoreLabel(score),
              '$done of $planned tasks so far, '
                  '${diff == 0 ? 'the same as' : '${diff.abs()} ${diff > 0 ? 'more' : 'fewer'} than'} '
                  'last week by now',
            ),
            group(
              flame,
              'Streak',
              '${stats.currentStreak} '
                  '${stats.currentStreak == 1 ? 'day' : 'days'}',
              'Best ${stats.bestStreak}',
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [for (final d in stats.week) dot(d)],
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: on.withValues(alpha: 0.14),
                foregroundColor: on,
              ),
              onPressed: () => context.push('/review'),
              child: const Text('Weekly review'),
            ),
          ],
        ),
      ),
    );
  }
}

/// A 270° gauge filled to [k] (0..1).
class _GaugePainter extends CustomPainter {
  _GaugePainter({required this.k, required this.track, required this.color});

  final double k;
  final Color track, color;

  @override
  void paint(Canvas canvas, Size s) {
    final rect = Rect.fromCircle(
      center: s.center(Offset.zero),
      radius: s.width / 2 - 5,
    );
    const start = math.pi * 0.75, sweep = math.pi * 1.5;
    Paint p(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..color = c;
    canvas.drawArc(rect, start, sweep, false, p(track));
    if (k > 0) canvas.drawArc(rect, start, sweep * k, false, p(color));
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.k != k || old.color != color;
}
