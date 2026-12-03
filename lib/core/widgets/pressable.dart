import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Gives [child] the iOS "press" feel: it shrinks a little under the finger
/// and springs back on release. It only listens to the pointer, so taps,
/// long presses and swipes on [child] work exactly as before.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.scale = 0.97,
    this.haptic = false,
  });

  final Widget child;

  /// Size while pressed (1 = no change).
  final double scale;

  /// A light tick when the press starts.
  final bool haptic;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down == down || !mounted) return;
    setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (widget.haptic) HapticFeedback.selectionClick();
        _set(true);
      },
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        // Quick in, springy out.
        duration: Duration(milliseconds: _down ? 90 : 320),
        curve: _down ? Curves.easeOut : Curves.elasticOut,
        child: widget.child,
      ),
    );
  }
}
