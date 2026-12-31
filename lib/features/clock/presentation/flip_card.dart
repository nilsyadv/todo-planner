import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Colours of the flip clock.
@immutable
class FlipLook {
  const FlipLook({
    required this.base,
    required this.top,
    required this.low,
    required this.ink,
    required this.accent,
  });

  /// The app theme: its main colour on the cards, [accent] as the fill.
  factory FlipLook.theme(Color primary, Color accent) {
    final hsl = HSLColor.fromColor(primary);
    final s = math.min(hsl.saturation, 0.48);
    Color at(double lightness) =>
        hsl.withSaturation(s).withLightness(lightness).toColor();
    return FlipLook(
      base: at(0.063),
      top: at(0.29),
      low: at(0.22),
      ink: const Color(0xFFF4F5FB),
      accent: accent,
    );
  }

  static const black = FlipLook(
    base: Color(0xFF000000),
    top: Color(0xFF1F1F21),
    low: Color(0xFF161618),
    ink: Color(0xFF9C9CA3),
    accent: Color(0xFFFFFFFF),
  );

  /// Page, upper half and lower half of a card.
  final Color base, top, low;

  /// Digits, and the colour that fills them from below.
  final Color ink, accent;

  @override
  bool operator ==(Object other) =>
      other is FlipLook &&
      other.base == base &&
      other.top == top &&
      other.low == low &&
      other.ink == ink &&
      other.accent == accent;

  @override
  int get hashCode => Object.hash(base, top, low, ink, accent);
}

/// A split-flap card with a number. When the number (or the look) changes,
/// the upper half of the old one falls down and the lower half of the new one
/// lands with a small bounce. [fill] (0 to 1) colours the digits from below.
class FlipCard extends StatefulWidget {
  const FlipCard({
    super.key,
    required this.text,
    required this.look,
    required this.width,
    required this.height,
    required this.fontSize,
    this.fill = 0,
    this.flips = true,
    this.small = false,
  });

  final String text;
  final FlipLook look;
  final double width, height, fontSize, fill;

  /// False: a new number just replaces the old one.
  final bool flips;

  /// The little seconds card: page colour, no hinge pins.
  final bool small;

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
    value: 1,
  );

  /// The card before the change, shown until the new half has landed.
  FlipCard? _old;

  static final _fall = CurveTween(
    curve: const Interval(0, 0.4, curve: Curves.easeIn),
  );
  static final _land = TweenSequence<double>([
    TweenSequenceItem(tween: ConstantTween(1), weight: 38),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 0.0,
      ).chain(CurveTween(curve: Curves.easeIn)),
      weight: 34,
    ),
    TweenSequenceItem(tween: Tween(begin: 0, end: 0.12), weight: 12),
    TweenSequenceItem(tween: Tween(begin: 0.12, end: 0), weight: 16),
  ]);

  @override
  void didUpdateWidget(FlipCard old) {
    super.didUpdateWidget(old);
    final changed =
        (widget.flips && old.text != widget.text) || old.look != widget.look;
    if (!changed) return;
    _old = old;
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.value = 1;
    } else {
      _turn.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  Widget _half(FlipCard card, {required bool top}) {
    final w = widget.width, h = widget.height;
    final r = Radius.circular(widget.small ? h / 6 : math.min(w, h) * 0.075);
    final look = card.look;
    return ClipRRect(
      borderRadius: top
          ? BorderRadius.vertical(top: r)
          : BorderRadius.vertical(bottom: r),
      child: Align(
        alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
        heightFactor: 0.5,
        child: Container(
          width: w,
          height: h,
          alignment: Alignment.center,
          color: widget.small
              ? look.base
              : top
              ? look.top
              : look.low,
          child: _Digits(
            text: card.text,
            look: look,
            fill: card.fill,
            height: h,
            fontSize: widget.fontSize,
          ),
        ),
      ),
    );
  }

  /// [turned]: 0 flat, 1 upright.
  Widget _leaf(Widget half, double turned, {required bool top}) => Transform(
    alignment: top ? Alignment.bottomCenter : Alignment.topCenter,
    transform: Matrix4.identity()
      ..setEntry(3, 2, 1 / (widget.height * 5))
      ..rotateX((top ? 1 : -1) * turned * math.pi / 2),
    child: Stack(
      children: [
        half,
        Positioned.fill(
          child: ColoredBox(
            color: (top ? Colors.black : Colors.white).withValues(
              alpha: turned * (top ? 0.5 : 0.12),
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    final pin = math.max(16.0, h / 13);
    return SizedBox(
      width: widget.width,
      height: h,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _turn,
          builder: (context, _) {
            final old = _turn.isAnimating ? _old : null;
            final fall = _fall.transform(_turn.value);
            final land = _land.transform(_turn.value);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(top: 0, child: _half(widget, top: true)),
                Positioned(bottom: 0, child: _half(old ?? widget, top: false)),
                if (old != null && fall < 1)
                  Positioned(
                    top: 0,
                    child: _leaf(_half(old, top: true), fall, top: true),
                  ),
                if (old != null && land < 1)
                  Positioned(
                    bottom: 0,
                    child: _leaf(_half(widget, top: false), land, top: false),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: h / 2 - (widget.small ? 0.5 : h * 0.002 + 0.7),
                  height: widget.small ? 1 : h * 0.004 + 1.4,
                  child: ColoredBox(color: widget.look.base),
                ),
                if (!widget.small)
                  for (final left in [true, false])
                    Positioned(
                      left: left ? 0 : null,
                      right: left ? null : 0,
                      top: (h - pin) / 2,
                      width: math.max(5, h / 75),
                      height: pin,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: widget.look.accent,
                          borderRadius: BorderRadius.horizontal(
                            left: Radius.circular(left ? 0 : 4),
                            right: Radius.circular(left ? 4 : 0),
                          ),
                        ),
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The number, coloured from below up to [fill].
class _Digits extends StatelessWidget {
  const _Digits({
    required this.text,
    required this.look,
    required this.fill,
    required this.height,
    required this.fontSize,
  });

  final String text;
  final FlipLook look;
  final double fill, height, fontSize;

  @override
  Widget build(BuildContext context) {
    // The digits take about 0.73 of the font size, in the middle of the card.
    final cap = fontSize * 0.727;
    final level = ((height - cap) / 2 + cap * (fill * 1.04 - 0.02)) / height;
    final digits = SizedBox(
      height: height,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: fontSize * 0.04),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: fontSize,
                height: 1,
                leadingDistribution: TextLeadingDistribution.even,
                fontWeight: FontWeight.w700,
                letterSpacing: -fontSize * 0.02,
                color: fill > 0 ? Colors.white : look.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
    if (fill <= 0) return digits;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (rect) => LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [look.accent, look.accent, look.ink, look.ink],
        stops: [0, level, level, 1],
      ).createShader(rect),
      child: digits,
    );
  }
}
