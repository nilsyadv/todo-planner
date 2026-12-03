import 'package:material_ui/material_ui.dart';

/// Fades and lifts [child] into place when it first appears. [index] staggers
/// neighbours (capped, so long lists never wait). Driven by an animation
/// controller, so no timers are left running.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  static const _step = 45; // ms between neighbours
  static const _run = 520; // ms for one item

  late final int _delay = widget.index.clamp(0, 7) * _step;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _delay + _run),
  )..forward();
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    // A soft, decelerating curve with a tiny settle, like iOS lists.
    curve: Interval(
      _delay / (_delay + _run),
      1,
      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
    ),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - _t.value) * 22),
          child: Transform.scale(scale: 0.97 + 0.03 * _t.value, child: child),
        ),
      ),
    );
  }
}
