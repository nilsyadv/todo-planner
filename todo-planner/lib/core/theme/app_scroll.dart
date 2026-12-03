import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// iOS / macOS feel everywhere: lists stretch and spring back at the ends
/// (rubber band) instead of showing Android's glow, and scrolling always
/// responds, even when the content is shorter than the screen.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  // Mouse and trackpad scroll too (tablets with a keyboard, desktop).
  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}
