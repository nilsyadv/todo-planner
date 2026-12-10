import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The focus clock face: no boxes. A ring of 60 ticks lights up second by
/// second around large, thin digits, over a soft glow of the mode's colour.
/// Everything is scaled to the screen and never overflows (FittedBox).
class FocusDial extends StatelessWidget {
  const FocusDial({
    super.key,
    required this.now,
    required this.use24,
    required this.accent,
    this.modeLabel,
    this.next,
  });

  final DateTime now;
  final bool use24;
  final Color accent;

  /// "STUDY" / "GYM" / "MEDITATION": shown under the time; null for Clock.
  final String? modeLabel;

  /// The "next task" chip, shown under the date.
  final Widget? next;

  @override
  Widget build(BuildContext context) {
    final hour = use24 ? now.hour : (now.hour % 12 == 0 ? 12 : now.hour % 12);
    String two(int n) => n.toString().padLeft(2, '0');
    const soft = Color(0xFFB9B9BF);

    return LayoutBuilder(
      builder: (context, box) {
        final size = math.min(box.maxWidth, box.maxHeight);
        final dial = (size - 24).clamp(120.0, 900.0);
        final timeSize = dial * 0.25;
        final small = (dial * 0.036).clamp(12.0, 26.0);
        final digits = TextStyle(
          fontSize: timeSize,
          fontWeight: FontWeight.w200,
          height: 1,
          letterSpacing: -timeSize * 0.02,
          color: const Color(0xFFF2F2F5),
          fontFeatures: const [FontFeature.tabularFigures()],
        );
        return Stack(
          alignment: Alignment.center,
          children: [
            // Ambient glow.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.75,
                    colors: [
                      accent.withValues(alpha: 0.20),
                      accent.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              width: dial,
              height: dial,
              child: CustomPaint(
                painter: _TicksPainter(second: now.second, accent: accent),
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(dial * 0.12),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            DateFormat.EEEE().format(now).toUpperCase(),
                            style: TextStyle(
                              fontSize: small,
                              letterSpacing: small * 0.3,
                              fontWeight: FontWeight.w600,
                              color: soft,
                            ),
                          ),
                          SizedBox(height: small * 0.8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(two(hour), style: digits),
                              Text(
                                ':',
                                style: digits.copyWith(
                                  color: accent.withValues(
                                    alpha: now.second.isEven ? 0.95 : 0.35,
                                  ),
                                ),
                              ),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 350),
                                transitionBuilder: (child, anim) =>
                                    FadeTransition(opacity: anim, child: child),
                                child: Text(
                                  two(now.minute),
                                  key: ValueKey(now.minute),
                                  style: digits,
                                ),
                              ),
                              SizedBox(width: timeSize * 0.12),
                              Text(
                                two(now.second),
                                style: TextStyle(
                                  fontSize: timeSize * 0.3,
                                  fontWeight: FontWeight.w300,
                                  color: accent,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: small * 0.8),
                          Text(
                            [
                              DateFormat.MMMMd().format(now),
                              if (!use24) now.hour < 12 ? 'AM' : 'PM',
                            ].join('  ·  '),
                            style: TextStyle(
                              fontSize: small * 1.15,
                              color: soft,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (modeLabel != null) ...[
                            SizedBox(height: small * 0.9),
                            Text(
                              modeLabel!,
                              style: TextStyle(
                                fontSize: small,
                                letterSpacing: small * 0.25,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ],
                          if (next != null) ...[SizedBox(height: small), next!],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TicksPainter extends CustomPainter {
  _TicksPainter({required this.second, required this.accent});

  final int second;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final long = r * 0.075;
    final short = r * 0.045;
    for (var i = 0; i < 60; i++) {
      final major = i % 5 == 0;
      final angle = -math.pi / 2 + i / 60 * 2 * math.pi;
      final lit = i <= second;
      final isNow = i == second;
      final len = major ? long : short;
      final from = c + Offset(math.cos(angle), math.sin(angle)) * (r - len);
      final to = c + Offset(math.cos(angle), math.sin(angle)) * r;
      final paint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = major ? r * 0.012 : r * 0.008
        ..color = lit
            ? accent.withValues(alpha: isNow ? 1 : (major ? 0.8 : 0.5))
            : Colors.white.withValues(alpha: major ? 0.22 : 0.10);
      if (isNow) {
        canvas.drawLine(
          from,
          to,
          Paint()
            ..strokeCap = StrokeCap.round
            ..strokeWidth = r * 0.03
            ..color = accent.withValues(alpha: 0.45)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.025),
        );
      }
      canvas.drawLine(from, to, paint);
    }
  }

  @override
  bool shouldRepaint(_TicksPainter old) =>
      old.second != second || old.accent != accent;
}
