import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Fixed series colours for charts, in order (never cycled): taken from the
/// theme so they follow light/dark. Identity colours, not status colours.
List<Color> chartColors(ColorScheme s) => [
  s.primary,
  s.secondary,
  s.tertiary,
  const Color(0xFFE0558B),
  const Color(0xFF2FA58A),
];

/// One line of a [SmoothLineChart].
class LineSeries {
  const LineSeries(this.name, this.values, this.color);

  final String name;
  final List<double> values;
  final Color color;
}

/// Small coloured dots with names. Always shown for 2+ series.
class ChartLegend extends StatelessWidget {
  const ChartLegend(this.items, {super.key});

  final List<(String, Color)> items;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        for (final (name, color) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.bodySmall?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

TextPainter _label(String text, TextStyle style) => TextPainter(
  text: TextSpan(text: text, style: style),
  textDirection: TextDirection.ltr,
)..layout();

/// Top of the y axis: 3 equal whole-number steps (1, 2, 5, 10, 20, 25...)
/// that cover [v], so counts never get labels like 0.7.
double _niceMax(double v) {
  final need = v <= 0 ? 1.0 : v / 3;
  var mag = 1.0;
  while (true) {
    for (final m in [1.0, 2.0, 2.5, 5.0]) {
      final step = m * mag;
      if (step == step.roundToDouble() && step >= need) return step * 3;
    }
    mag *= 10;
  }
}

String _num(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

/// Smooth area lines with a recessive grid. Tap or drag to read values.
class SmoothLineChart extends StatefulWidget {
  const SmoothLineChart({
    super.key,
    required this.series,
    required this.labels,
    this.height = 190,
    this.semanticsLabel,
  });

  final List<LineSeries> series;

  /// One per point (x axis).
  final List<String> labels;
  final double height;
  final String? semanticsLabel;

  @override
  State<SmoothLineChart> createState() => _SmoothLineChartState();
}

class _SmoothLineChartState extends State<SmoothLineChart> {
  int? _selected;

  void _pick(Offset local, double width) {
    final n = widget.labels.length;
    if (n < 2) return;
    const left = _LinePainter.left;
    final x = ((local.dx - left) / (width - left - 8)).clamp(0.0, 1.0);
    setState(() => _selected = (x * (n - 1)).round());
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Semantics(
      label: widget.semanticsLabel,
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          onTapDown: (d) => _pick(d.localPosition, box.maxWidth),
          onHorizontalDragUpdate: (d) => _pick(d.localPosition, box.maxWidth),
          onHorizontalDragEnd: (_) {},
          child: CustomPaint(
            size: Size(box.maxWidth, widget.height),
            painter: _LinePainter(
              series: widget.series,
              labels: widget.labels,
              selected: _selected,
              grid: t.colorScheme.onSurface.withValues(alpha: 0.08),
              ink: t.colorScheme.onSurfaceVariant,
              surface: t.colorScheme.surface,
              textStyle: (t.textTheme.labelSmall ?? const TextStyle()).copyWith(
                color: t.colorScheme.onSurfaceVariant,
                fontSize: 10,
              ),
              tipStyle: (t.textTheme.labelMedium ?? const TextStyle()).copyWith(
                color: t.colorScheme.onSurface,
              ),
              tipFill: t.colorScheme.surface.withValues(alpha: 0.95),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.series,
    required this.labels,
    required this.selected,
    required this.grid,
    required this.ink,
    required this.surface,
    required this.textStyle,
    required this.tipStyle,
    required this.tipFill,
  });

  static const left = 28.0;
  final List<LineSeries> series;
  final List<String> labels;
  final int? selected;
  final Color grid, ink, surface, tipFill;
  final TextStyle textStyle, tipStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final n = labels.length;
    if (n < 2) return;
    const bottom = 22.0, top = 8.0, right = 8.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;
    final maxV = _niceMax(
      series.expand((s) => s.values).fold<double>(0, math.max),
    );
    Offset at(int i, double v) =>
        Offset(left + w * i / (n - 1), top + h * (1 - v / maxV));

    // Grid + y labels.
    for (var k = 0; k <= 3; k++) {
      final y = top + h * k / 3;
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width - right, y),
        Paint()
          ..color = grid
          ..strokeWidth = 1,
      );
      final tp = _label(_num(maxV * (3 - k) / 3), textStyle);
      tp.paint(canvas, Offset(left - tp.width - 6, y - tp.height / 2));
    }
    // X labels: as many as fit.
    final step = math.max(1, (n / math.max(1, w / 44)).ceil());
    for (var i = 0; i < n; i += step) {
      final tp = _label(labels[i], textStyle);
      final x = left + w * i / (n - 1);
      tp.paint(
        canvas,
        Offset(
          (x - tp.width / 2).clamp(0, size.width - tp.width),
          size.height - tp.height,
        ),
      );
    }

    for (final s in series) {
      final pts = [for (var i = 0; i < n; i++) at(i, s.values[i])];
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (var i = 0; i < pts.length - 1; i++) {
        final p0 = i == 0 ? pts[i] : pts[i - 1];
        final p1 = pts[i], p2 = pts[i + 1];
        final p3 = i + 2 < pts.length ? pts[i + 2] : p2;
        final c1 = p1 + (p2 - p0) / 6;
        final c2 = p2 - (p3 - p1) / 6;
        // Keep the curve inside the plot (no dip below zero).
        double clampY(double y) => y.clamp(top, top + h);
        path.cubicTo(c1.dx, clampY(c1.dy), c2.dx, clampY(c2.dy), p2.dx, p2.dy);
      }
      final fill = Path.from(path)
        ..lineTo(pts.last.dx, top + h)
        ..lineTo(pts.first.dx, top + h)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              s.color.withValues(alpha: 0.22),
              s.color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromLTWH(left, top, w, h)),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..color = s.color,
      );
      // Marker on the peak (hollow, with a surface ring).
      var peak = 0;
      for (var i = 1; i < n; i++) {
        if (s.values[i] > s.values[peak]) peak = i;
      }
      if (selected == null && s.values[peak] > 0) {
        _dot(canvas, pts[peak], s.color);
      }
    }

    final sel = selected;
    if (sel != null && sel < n) {
      final x = left + w * sel / (n - 1);
      canvas.drawLine(
        Offset(x, top),
        Offset(x, top + h),
        Paint()
          ..color = ink.withValues(alpha: 0.35)
          ..strokeWidth = 1,
      );
      for (final s in series) {
        _dot(canvas, at(sel, s.values[sel]), s.color);
      }
      final text = [
        labels[sel],
        for (final s in series) '${s.name}: ${_num(s.values[sel])}',
      ].join('\n');
      final tp = _label(text, tipStyle);
      final bx = (x + 10 + tp.width + 16 > size.width)
          ? x - 10 - tp.width - 16
          : x + 10;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(bx, top, tp.width + 16, tp.height + 12),
        const Radius.circular(10),
      );
      canvas.drawRRect(
        r.shift(const Offset(0, 3)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.08)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawRRect(r, Paint()..color = tipFill);
      tp.paint(canvas, Offset(bx + 8, top + 6));
    }
  }

  void _dot(Canvas canvas, Offset p, Color color) {
    canvas.drawCircle(p, 7, Paint()..color = surface);
    canvas.drawCircle(
      p,
      5.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.series != series || old.selected != selected || old.grid != grid;
}

/// Horizontal stacked bars, one row per label (OCT, NOV...). Each part is
/// separated by a thin gap; the row total is written at the end.
class StackedBarRows extends StatelessWidget {
  const StackedBarRows({
    super.key,
    required this.rows,
    required this.colors,
    required this.names,
  });

  final List<(String, List<double>)> rows;
  final List<Color> colors;

  /// Legend names, one per part.
  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final maxTotal = rows
        .map((r) => r.$2.fold<double>(0, (a, b) => a + b))
        .fold<double>(0, math.max);
    final label = (t.textTheme.labelSmall ?? const TextStyle()).copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (name, parts) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              label:
                  '$name: ${[for (var i = 0; i < parts.length; i++)
                    if (parts[i] > 0) '${names[i]} ${_num(parts[i])}'].join(', ')}',
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    SizedBox(width: 38, child: Text(name, style: label)),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final total = parts.fold<double>(0, (a, b) => a + b);
                          final full = maxTotal == 0
                              ? 0.0
                              : box.maxWidth * total / maxTotal;
                          return Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              width: math.max(full, 6),
                              height: 16,
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                color: t.colorScheme.onSurface.withValues(
                                  alpha: 0.06,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  for (var i = 0; i < parts.length; i++)
                                    if (parts[i] > 0)
                                      Expanded(
                                        flex: math.max(
                                          1,
                                          (parts[i] * 1000).round(),
                                        ),
                                        child: Container(
                                          margin: EdgeInsets.only(
                                            right: i == parts.length - 1
                                                ? 0
                                                : 2,
                                          ),
                                          color: colors[i % colors.length],
                                        ),
                                      ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    SizedBox(
                      width: 34,
                      child: Text(
                        _num(parts.fold<double>(0, (a, b) => a + b)),
                        textAlign: TextAlign.right,
                        style: label,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 4),
        ChartLegend([
          for (var i = 0; i < names.length; i++)
            (names[i], colors[i % colors.length]),
        ]),
      ],
    );
  }
}

/// Vertical grouped bars (one group per weekday). Tap a group to read it.
class GroupedBarChart extends StatefulWidget {
  const GroupedBarChart({
    super.key,
    required this.labels,
    required this.series,
    this.height = 180,
  });

  final List<String> labels;
  final List<LineSeries> series;
  final double height;

  @override
  State<GroupedBarChart> createState() => _GroupedBarChartState();
}

class _GroupedBarChartState extends State<GroupedBarChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, box) => GestureDetector(
            onTapDown: (d) {
              const left = _BarPainter.left;
              final gw = (box.maxWidth - left) / widget.labels.length;
              final i = ((d.localPosition.dx - left) / gw).floor();
              setState(
                () => _selected =
                    (i < 0 || i >= widget.labels.length || i == _selected)
                    ? null
                    : i,
              );
            },
            child: CustomPaint(
              size: Size(box.maxWidth, widget.height),
              painter: _BarPainter(
                labels: widget.labels,
                series: widget.series,
                selected: _selected,
                grid: t.colorScheme.onSurface.withValues(alpha: 0.08),
                textStyle: (t.textTheme.labelSmall ?? const TextStyle())
                    .copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
                tipStyle: (t.textTheme.labelMedium ?? const TextStyle())
                    .copyWith(color: t.colorScheme.onSurface),
                tipFill: t.colorScheme.surface.withValues(alpha: 0.95),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        ChartLegend([for (final s in widget.series) (s.name, s.color)]),
      ],
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.labels,
    required this.series,
    required this.selected,
    required this.grid,
    required this.textStyle,
    required this.tipStyle,
    required this.tipFill,
  });

  static const left = 26.0;
  final List<String> labels;
  final List<LineSeries> series;
  final int? selected;
  final Color grid, tipFill;
  final TextStyle textStyle, tipStyle;

  @override
  void paint(Canvas canvas, Size size) {
    const bottom = 20.0, top = 6.0;
    final h = size.height - top - bottom;
    final maxV = _niceMax(
      series.expand((s) => s.values).fold<double>(0, math.max),
    );
    for (var k = 0; k <= 3; k++) {
      final y = top + h * k / 3;
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width, y),
        Paint()..color = grid,
      );
      final tp = _label(_num(maxV * (3 - k) / 3), textStyle);
      tp.paint(canvas, Offset(left - tp.width - 6, y - tp.height / 2));
    }
    final gw = (size.width - left) / labels.length;
    final bw = math.min(12.0, (gw - 10) / series.length - 2);
    for (var g = 0; g < labels.length; g++) {
      final gx = left + gw * g + (gw - (bw + 2) * series.length) / 2;
      if (selected == g) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left + gw * g + 2, top, gw - 4, h),
            const Radius.circular(8),
          ),
          Paint()..color = grid,
        );
      }
      for (var k = 0; k < series.length; k++) {
        final v = series[k].values[g];
        final bh = maxV == 0 ? 0.0 : h * v / maxV;
        final x = gx + k * (bw + 2);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(x, top + h - math.max(bh, 2), bw, math.max(bh, 2)),
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(4),
          ),
          Paint()..color = series[k].color,
        );
      }
      final tp = _label(labels[g], textStyle);
      tp.paint(
        canvas,
        Offset(left + gw * g + (gw - tp.width) / 2, size.height - tp.height),
      );
    }
    final sel = selected;
    if (sel != null) {
      final text = [
        labels[sel],
        for (final s in series) '${s.name}: ${_num(s.values[sel])}',
      ].join('\n');
      final tp = _label(text, tipStyle);
      final cx = left + gw * sel + gw / 2;
      final bx = (cx + 8 + tp.width + 16 > size.width)
          ? cx - 8 - tp.width - 16
          : cx + 8;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(bx, top, tp.width + 16, tp.height + 12),
        const Radius.circular(10),
      );
      canvas.drawRRect(r, Paint()..color = tipFill);
      tp.paint(canvas, Offset(bx + 8, top + 6));
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.series != series || old.selected != selected;
}

/// A donut: segments with surface gaps between them, a big number inside.
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.segments,
    required this.center,
    this.caption,
    this.size = 150,
  });

  final List<(String, double, Color)> segments;
  final String center;
  final String? caption;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final total = segments.fold<double>(0, (a, b) => a + b.$2);
    return Column(
      children: [
        Semantics(
          label: [
            for (final (n, v, _) in segments)
              '$n ${total == 0 ? 0 : (v / total * 100).round()}%',
          ].join(', '),
          child: SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: _DonutPainter(
                segments,
                track: t.colorScheme.onSurface.withValues(alpha: 0.06),
              ),
              child: Center(
                child: ExcludeSemantics(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        center,
                        style: t.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (caption != null)
                        Text(
                          caption!,
                          style: t.textTheme.labelSmall?.copyWith(
                            color: t.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ChartLegend([
          for (final (n, v, c) in segments)
            ('$n ${total == 0 ? 0 : (v / total * 100).round()}%', c),
        ]),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments, {required this.track});

  final List<(String, double, Color)> segments;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.13;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width / 2 - stroke / 2,
    );
    final total = segments.fold<double>(0, (a, b) => a + b.$2);
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (total <= 0) return;
    final gap = segments.where((s) => s.$2 > 0).length > 1 ? 0.05 : 0.0;
    var start = -math.pi / 2;
    for (final (_, v, c) in segments) {
      if (v <= 0) continue;
      final sweep = 2 * math.pi * v / total;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(0.01, sweep - gap),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = c,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.segments != segments;
}

/// A big progress ring with the percentage in the middle.
class RingProgress extends StatelessWidget {
  const RingProgress({
    super.key,
    required this.value,
    this.size = 150,
    this.caption,
  });

  /// 0..1, or null for "no data".
  final double? value;
  final double size;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final v = value;
    final text = v == null ? '–' : '${(v * 100).round()}%';
    return Semantics(
      label: '${caption ?? 'Progress'} $text',
      child: ExcludeSemantics(
        child: SizedBox(
          width: size,
          height: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: v ?? 0),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, a, _) => CustomPaint(
              painter: _RingPainter(
                a,
                color: t.colorScheme.primary,
                track: t.colorScheme.primary.withValues(alpha: 0.12),
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    style: t.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w300,
                      color: t.colorScheme.onSurface,
                    ),
                  ),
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
  _RingPainter(this.value, {required this.color, required this.track});

  final double value;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.07;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width / 2 - stroke,
    );
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (value <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * value.clamp(0, 1),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: 3 * math.pi / 2,
          colors: [color.withValues(alpha: 0.35), color],
          stops: [0, value.clamp(0.01, 1)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color;
}

/// A label, a thin rounded bar, and the value under it.
class LabeledBar extends StatelessWidget {
  const LabeledBar({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    this.detail,
  });

  final String label;

  /// 0..1 or null.
  final double? value;
  final Color color;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final v = (value ?? 0).clamp(0.0, 1.0);
    return Semantics(
      label: '$label ${value == null ? 'no data' : '${(v * 100).round()}%'}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 8,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(color: color.withValues(alpha: 0.15)),
                    ),
                    FractionallySizedBox(
                      widthFactor: v,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          gradient: LinearGradient(
                            colors: [color.withValues(alpha: 0.65), color],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.bodySmall?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (detail != null)
                  Text(
                    detail!,
                    style: t.textTheme.labelSmall?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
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

/// One wide bar split into parts (share of a whole), with a legend.
class SegmentedBar extends StatelessWidget {
  const SegmentedBar({super.key, required this.parts});

  final List<(String, double, Color)> parts;

  @override
  Widget build(BuildContext context) {
    final total = parts.fold<double>(0, (a, b) => a + b.$2);
    final shown = parts.where((p) => p.$2 > 0).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 14,
            child: total == 0
                ? ColoredBox(
                    color: Theme.of(context).colorScheme.onSurface
                        .withValues(alpha: 0.06),
                  )
                : Row(
                    children: [
                      for (var i = 0; i < shown.length; i++)
                        Expanded(
                          flex: math.max(1, (shown[i].$2 * 1000).round()),
                          child: Container(
                            margin: EdgeInsets.only(
                              right: i == shown.length - 1 ? 0 : 2,
                            ),
                            color: shown[i].$3,
                          ),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 10),
        ChartLegend([for (final (n, v, c) in parts) ('$n ${_num(v)}', c)]),
      ],
    );
  }
}
