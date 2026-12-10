import '../../../../core/theme/harmonize.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../../../core/widgets/glass.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../domain/calendar.dart';
import '../../domain/day_breakdown.dart';
import '../providers/calendar_providers.dart';
import '../providers/task_providers.dart';

/// Home hero: the day in big letters with its completion %, a stack of
/// pebbles, how each life area is doing, and a week strip whose days carry a
/// progress ring. Tapping a day switches the list below to it.
class TodayHero extends ConsumerWidget {
  const TodayHero({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = ref.watch(todayProvider);
    final day = ref.watch(homeDayResolvedProvider);
    final isToday = day == today;
    final weekEnd = DateTime(today.year, today.month, today.day + 7);
    final week = groupByDay(
      ref.watch(entriesForRangeProvider(today, weekEnd)).value ?? const [],
    );
    // The chosen day may be outside the strip (e.g. picked from the calendar).
    final inDay =
        week[day] ??
        ref
            .watch(
              entriesForRangeProvider(
                day,
                DateTime(day.year, day.month, day.day + 1),
              ),
            )
            .value ??
        const <DayEntry>[];
    final stat = DayStat.of(day, inDay);
    final planned = stat.done + stat.open;
    final done = stat.done;
    final ratio = planned == 0 ? 0.0 : done / planned;
    final categories = {
      for (final c in ref.watch(categoriesProvider).value ?? const []) c.id: c,
    };
    final areas = breakdownByCategory(inDay).take(4).toList();
    Color areaColor(AreaStat a, int i) {
      final c = categories[a.categoryId];
      return c == null
          ? scheme.outline
          : harmonize(Color(c.colorValue as int), scheme);
    }

    String areaName(AreaStat a) =>
        categories[a.categoryId]?.name as String? ?? 'No category';

    final status = planned == 0
        ? (isToday ? 'Nothing scheduled today' : 'Nothing scheduled this day')
        : done == planned
        ? 'All $planned done. Nice work!'
        : '$done of $planned done · ${planned - done} to go';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: GlassCard(
        radius: 30,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat.EEEE().format(day),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.05,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        DateFormat.MMMMd().format(day),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        status,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Semantics(
                  label: '${(ratio * 100).round()} percent done',
                  child: ExcludeSemantics(
                    child: ProgressRing(
                      ratio: ratio,
                      done: done,
                      planned: planned,
                    ),
                  ),
                ),
              ],
            ),
            if (areas.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < areas.length; i++)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: areaColor(areas[i], i),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${areaName(areas[i])}  ${areas[i].done}/${areas[i].planned}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: _DayTile(
                      day: DateTime(today.year, today.month, today.day + i),
                      isToday: i == 0,
                      selected:
                          DateTime(today.year, today.month, today.day + i) ==
                          day,
                      stat: DayStat.of(
                        DateTime(today.year, today.month, today.day + i),
                        week[DateTime(
                              today.year,
                              today.month,
                              today.day + i,
                            )] ??
                            const [],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DayTile extends ConsumerWidget {
  const _DayTile({
    required this.day,
    required this.isToday,
    required this.selected,
    required this.stat,
  });

  final DateTime day;
  final bool isToday;
  final bool selected;
  final DayStat stat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onPrimary : scheme.onSurface;
    final ratio = stat.planned == 0 ? 0.0 : stat.done / stat.planned;
    return Semantics(
      button: true,
      selected: selected,
      label: DateFormat.MMMMEEEEd().format(day),
      child: Pressable(
        haptic: true,
        scale: 0.92,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          // Stays on this page: the list below switches to that day.
          onTap: () => ref.read(homeDayProvider.notifier).select(day),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? scheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              border: isToday && !selected
                  ? Border.all(color: scheme.primary, width: 1.4)
                  : null,
            ),
            child: ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      DateFormat.E().format(day), // Mon, Tue, ...
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: selected
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: 30,
                      height: 30,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: stat.planned == 0 ? 0 : ratio,
                              strokeWidth: 2.5,
                              strokeCap: StrokeCap.round,
                              color: selected
                                  ? scheme.onPrimary
                                  : scheme.primary,
                              backgroundColor: fg.withValues(alpha: 0.18),
                            ),
                          ),
                          Text(
                            '${day.day}',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: fg,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The home hero's gauge: a glowing arc that fills as the day's tasks are
/// done, the percent in the middle and "done / planned" under it. It animates
/// to its value; with nothing planned it is a quiet empty ring.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.ratio,
    required this.done,
    required this.planned,
  });

  final double ratio;
  final int done;
  final int planned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final scale = MediaQuery.textScalerOf(context);
    final size = scale.scale(112).clamp(112.0, 170.0);
    final complete = planned > 0 && done == planned;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: ratio.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => CustomPaint(
          painter: _RingPainter(
            value: value,
            from: scheme.primary,
            to: scheme.tertiary,
            track: scheme.onSurface.withValues(alpha: 0.10),
            empty: planned == 0,
          ),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(size * 0.18),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (complete)
                      Icon(Icons.auto_awesome, size: 16, color: scheme.primary),
                    Text(
                      planned == 0 ? '–' : '${(value * 100).round()}%',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.05,
                      ),
                    ),
                    Text(
                      planned == 0 ? 'free day' : '$done / $planned',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.from,
    required this.to,
    required this.track,
    required this.empty,
  });

  final double value;
  final Color from;
  final Color to;
  final Color track;
  final bool empty;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.115;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2 + 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(arcRect, 0, 6.2831853, false, base);
    if (empty || value <= 0) return;

    const start = -1.5707963; // 12 o'clock
    final sweep = 6.2831853 * value;
    final gradient = SweepGradient(
      startAngle: 0,
      endAngle: 6.2831853,
      colors: [from, to, from],
      stops: const [0, 0.55, 1],
      transform: const GradientRotation(start),
    );
    // Soft glow under the arc, then the arc itself.
    canvas.drawArc(
      arcRect,
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = gradient.createShader(arcRect)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7)
        ..color = from.withValues(alpha: 0.5),
    );
    canvas.drawArc(
      arcRect,
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = gradient.createShader(arcRect),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.from != from ||
      old.to != to ||
      old.track != track ||
      old.empty != empty;
}
