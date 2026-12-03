import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A two-digit split-flap card. When [value] changes the top half folds down
/// and the new bottom half folds in, like a flip clock.
class FlipPair extends StatefulWidget {
  const FlipPair({
    super.key,
    required this.value,
    this.height = 96,
    this.width,
    this.radius = 10,
    this.digitColor = const Color(0xFFF2F2F2),
    this.topColor = const Color(0xFF2B2B2E),
    this.bottomColor = const Color(0xFF232326),
    this.gap = 5,
  });

  /// Already formatted, normally two characters ("07").
  final String value;
  final double height;

  /// Defaults to a narrow card; pass a width to fill a space.
  final double? width;
  final double radius;
  final Color digitColor;
  final Color topColor;
  final Color bottomColor;

  /// Dark gap between the two halves.
  final double gap;

  @override
  State<FlipPair> createState() => _FlipPairState();
}

class _FlipPairState extends State<FlipPair>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late String _old = widget.value;
  late String _new = widget.value;

  @override
  void didUpdateWidget(FlipPair old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _old = _new;
      _new = widget.value;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width ?? widget.height * 0.72;
    return Semantics(
      label: widget.value,
      child: ExcludeSemantics(
        child: SizedBox(
          width: w,
          height: widget.height,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.isAnimating ? _c.value : 1.0;
              final flipping = _c.isAnimating && t < 1;
              Widget half(String v, {required bool top}) => _Half(
                text: v,
                top: top,
                width: w,
                height: widget.height,
                radius: widget.radius,
                digitColor: widget.digitColor,
                color: top ? widget.topColor : widget.bottomColor,
              );
              return Stack(
                children: [
                  // Static top shows the new value; static bottom the old one
                  // until the new bottom has folded in.
                  Positioned(
                    top: 0,
                    child: half(flipping ? _new : _new, top: true),
                  ),
                  Positioned(
                    bottom: 0,
                    child: half(flipping && t < 0.5 ? _old : _new, top: false),
                  ),
                  if (flipping && t < 0.5)
                    Positioned(
                      top: 0,
                      child: Transform(
                        alignment: Alignment.bottomCenter,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.004)
                          ..rotateX(-t * math.pi),
                        child: half(_old, top: true),
                      ),
                    ),
                  if (flipping && t >= 0.5)
                    Positioned(
                      bottom: 0,
                      child: Transform(
                        alignment: Alignment.topCenter,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.004)
                          ..rotateX((1 - t) * math.pi),
                        child: half(_new, top: false),
                      ),
                    ),
                  // A small gap between the upper and lower half.
                  Positioned(
                    top: widget.height / 2 - widget.gap / 2,
                    left: 0,
                    right: 0,
                    child: Container(height: widget.gap, color: Colors.black),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Half extends StatelessWidget {
  const _Half({
    required this.text,
    required this.top,
    required this.width,
    required this.height,
    required this.radius,
    required this.digitColor,
    required this.color,
  });

  final double radius;
  final Color digitColor;
  final Color color;
  final String text;
  final bool top;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final r = top
        ? BorderRadius.vertical(top: Radius.circular(radius))
        : BorderRadius.vertical(bottom: Radius.circular(radius));
    return SizedBox(
      width: width,
      height: height / 2,
      child: ClipRRect(
        borderRadius: r,
        child: ColoredBox(
          color: color,
          child: OverflowBox(
            maxHeight: height,
            minHeight: height,
            alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
            child: SizedBox(
              height: height,
              child: Center(
                child: Text(
                  text,
                  style: TextStyle(
                    color: digitColor,
                    fontFamily: 'FlipDigits',
                    // Condensed digits: tall and narrow, so size by height.
                    fontSize: math.min(height * 0.9, width * 0.95),
                    fontWeight: FontWeight.w700,
                    height: 1,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

/// A flip pair with a small caption under it (HOURS, MIN, ...).
class FlipUnit extends StatelessWidget {
  const FlipUnit({
    super.key,
    required this.value,
    required this.label,
    this.height = 96,
  });

  final String value;
  final String label;
  final double height;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      letterSpacing: 1,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FlipPair(value: value, height: height),
        const SizedBox(height: 6),
        Text(label, style: style),
      ],
    );
  }
}

/// Two dots between units.
class FlipColon extends StatelessWidget {
  const FlipColon({super.key, this.height = 96});

  final double height;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurfaceVariant;
    Widget dot() => Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
    );
    return SizedBox(
      width: 14,
      height: height,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [dot(), const SizedBox(height: 14), dot()],
      ),
    );
  }
}
