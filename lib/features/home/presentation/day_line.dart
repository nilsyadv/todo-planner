import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../tasks/domain/calendar.dart';
import '../../tasks/presentation/widgets/status_colors.dart'
    show doneColor, lateColor, upcomingColor;
import '../domain/day_plan.dart';
import 'home_cards.dart';
import 'home_screen.dart' show clockLabel, todayEntries;

/// The whole day on one line: hours gone, now, and a dot for each task,
/// wake-up, wind-down and suggested habit time.
class DayLineCard extends ConsumerWidget {
  const DayLineCard({super.key, required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final entries = todayEntries(ref);
    final pins = dayPins(
      now: now,
      entries: entries,
      log: todayLogOf(ref),
      habitIdeas: habitIdeas(ref),
    );
    final untimed = entries
        .where((e) => !e.isTimed && e.status == OccurrenceStatus.open)
        .length;
    final note = untimed > 0
        ? '$untimed ${untimed == 1 ? 'task has' : 'tasks have'} no time'
        : pins.any((p) => p.kind == PinKind.idea)
        ? 'Dashed = suggested'
        : null;
    return HomePanel(
      title: 'Your day',
      meta: note,
      child: Semantics(
        label: [
          'Now ${clockLabel(minutesOf(now))}',
          for (final p in pins)
            '${p.label} ${clockLabel(p.minute)}'
                '${switch (p.kind) {
                  PinKind.done => ', done',
                  PinKind.late => ', late',
                  PinKind.idea => ', suggested',
                  _ => '',
                }}',
        ].join('. '),
        child: ExcludeSemantics(
          child: LayoutBuilder(
            builder: (context, box) => _line(context, t, pins, box.maxWidth),
          ),
        ),
      ),
    );
  }

  Widget _line(
    BuildContext context,
    ThemeData t,
    List<DayPin> pins,
    double width,
  ) {
    final scheme = t.colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final nameStyle = t.textTheme.labelLarge!.copyWith(
      fontWeight: FontWeight.w700,
    );
    final timeStyle = t.textTheme.bodySmall!.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final nowStyle = t.textTheme.labelMedium!.copyWith(
      color: scheme.onPrimary,
      fontWeight: FontWeight.w700,
    );
    Size measure(String s, TextStyle style) {
      final p = TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final size = p.size;
      p.dispose();
      return size;
    }

    final from = firstHour(now, pins) * 60;
    double x(int minute) => width * (minute - from) / (24 * 60 - from);
    String time(DayPin p) =>
        p.kind == PinKind.late ? 'Late' : clockLabel(p.minute);

    final maxLabel = math.min(170.0, width / 2);
    final nameH = measure('Ag', nameStyle).height;
    final timeH = measure('Ag', timeStyle).height;
    final centers = [for (final p in pins) x(p.minute)];
    final widths = [
      for (final p in pins)
        math.min(
              maxLabel,
              math.max(
                measure(p.label, nameStyle).width,
                measure(time(p), timeStyle).width,
              ),
            ) +
            2,
    ];
    final labels = placeLabels(
      pins: pins,
      centers: centers,
      widths: widths,
      maxWidth: width,
    );

    const dot = 22.0, bar = 10.0;
    final nowText = clockLabel(minutesOf(now));
    final nowSize = measure(nowText, nowStyle);
    final pillW = nowSize.width + 22;
    final pillH = math.max(30.0, nowSize.height + 8);
    final barY = nameH + timeH + 8 + pillH / 2;
    final nowX = x(minutesOf(now));

    BoxDecoration dotStyle(PinKind k) => BoxDecoration(
      shape: BoxShape.circle,
      color: k == PinKind.done ? doneColor : scheme.surface,
      border: switch (k) {
        PinKind.done || PinKind.idea => null,
        PinKind.next => Border.all(color: scheme.primary, width: 4),
        PinKind.late => Border.all(color: lateColor, width: 4),
        PinKind.todo => Border.all(color: upcomingColor, width: 3),
      },
    );

    final step = width < 700 || from == 0 ? 6 : 3;
    return SizedBox(
      height: barY + pillH / 2 + 4 + timeH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: barY - bar / 2,
            height: bar,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(bar / 2),
              ),
            ),
          ),
          Positioned(
            left: 0,
            width: nowX.clamp(0.0, width),
            top: barY - bar / 2,
            height: bar,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.30),
                borderRadius: BorderRadius.circular(bar / 2),
              ),
            ),
          ),
          for (var h = from ~/ 60; h <= 24; h += step)
            Builder(
              builder: (context) {
                final s =
                    '${h % 12 == 0 ? 12 : h % 12} '
                    '${h % 24 < 12 ? 'AM' : 'PM'}';
                final w = measure(s, timeStyle).width + 2;
                return Positioned(
                  left: (x(h * 60) - w / 2).clamp(0.0, math.max(0, width - w)),
                  top: barY + pillH / 2 + 4,
                  width: w,
                  child: Text(s, maxLines: 1, style: timeStyle),
                );
              },
            ),
          for (final MapEntry(key: i, value: left) in labels.entries)
            Positioned(
              left: left,
              top: 0,
              width: widths[i],
              child: Column(
                children: [
                  Text(
                    pins[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: nameStyle,
                  ),
                  Text(
                    time(pins[i]),
                    maxLines: 1,
                    style: pins[i].kind == PinKind.late
                        ? timeStyle.copyWith(
                            color: scheme.error,
                            fontWeight: FontWeight.w700,
                          )
                        : timeStyle,
                  ),
                ],
              ),
            ),
          for (var i = 0; i < pins.length; i++)
            Positioned(
              left: (centers[i] - dot / 2).clamp(0.0, width - dot),
              top: barY - dot / 2,
              width: dot,
              height: dot,
              // Names the dots whose label did not fit.
              child: Tooltip(
                message: '${pins[i].label}, ${clockLabel(pins[i].minute)}',
                triggerMode: TooltipTriggerMode.tap,
                child: CustomPaint(
                  foregroundPainter: pins[i].kind == PinKind.idea
                      ? _DashedRing(upcomingColor)
                      : null,
                  child: DecoratedBox(decoration: dotStyle(pins[i].kind)),
                ),
              ),
            ),
          Positioned(
            left: (nowX - pillW / 2).clamp(0.0, math.max(0, width - pillW)),
            top: barY - pillH / 2,
            width: pillW,
            height: pillH,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(pillH / 2),
                ),
                child: Center(child: Text(nowText, style: nowStyle)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedRing extends CustomPainter {
  _DashedRing(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final rect = (Offset.zero & s).deflate(1);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    const n = 9;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(rect, i * 2 * math.pi / n, math.pi * 1.15 / n, false, p);
    }
  }

  @override
  bool shouldRepaint(_DashedRing old) => old.color != color;
}
