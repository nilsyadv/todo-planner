import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'fullscreen.g.dart';

/// Keeps the app fullscreen: Android can bring the status and navigation bars
/// back (after a system dialog, say), so hide them again whenever the app
/// returns to the front.
@Riverpod(keepAlive: true)
void fullscreen(Ref ref) {
  final listener = AppLifecycleListener(
    onResume: () =>
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
  );
  ref.onDispose(listener.dispose);
}
