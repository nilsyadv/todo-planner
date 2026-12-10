import 'package:material_ui/material_ui.dart';

/// Notebook paper behind a note: warm paper, a ruled line under every text
/// line and a red margin line. [pitch] must equal the text's line height, so
/// the writing sits on the lines.
class RuledPaper extends StatelessWidget {
  const RuledPaper({
    super.key,
    required this.pitch,
    required this.child,
    required this.scroll,
    this.top = 0,
    this.tint,
  });

  final double pitch;

  /// Lines follow this scroll view, so they move with the writing.
  final ScrollController scroll;

  /// Where the first text line starts inside the scrolled content.
  final double top;
  final Widget child;

  /// A note colour washed softly into the paper.
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final paper = dark ? const Color(0xFF1E1B18) : const Color(0xFFFFFCF3);
    final base = tint == null
        ? paper
        : Color.alphaBlend(tint!.withValues(alpha: dark ? 0.16 : 0.22), paper);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: base,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? 0.10 : 0.9),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.35 : 0.10),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: CustomPaint(
          painter: _RulesPainter(
            scroll: scroll,
            top: top,
            pitch: pitch,
            line: (dark ? Colors.white : const Color(0xFF3B5B8C)).withValues(
              alpha: dark ? 0.14 : 0.20,
            ),
            margin: const Color(0xFFE25555)
                .withValues(alpha: dark ? 0.45 : 0.55),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _RulesPainter extends CustomPainter {
  _RulesPainter({
    required this.scroll,
    required this.top,
    required this.pitch,
    required this.line,
    required this.margin,
  }) : super(repaint: scroll);

  final ScrollController scroll;
  final double top;
  final double pitch;
  final Color line;
  final Color margin;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = line
      ..strokeWidth = 1;
    final offset = scroll.hasClients ? scroll.offset : 0.0;
    // A rule under each text line (the baseline sits ~85% down its box).
    var y = top + pitch * 0.88 - offset;
    y += (((-y) / pitch).ceil() * pitch).clamp(0, double.infinity);
    for (; y < size.height; y += pitch) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    canvas.drawLine(
      const Offset(44, 0),
      Offset(44, size.height),
      Paint()
        ..color = margin
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(_RulesPainter old) =>
      old.pitch != pitch ||
      old.top != top ||
      old.line != line ||
      old.margin != margin;
}
