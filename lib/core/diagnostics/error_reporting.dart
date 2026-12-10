import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The last few unexpected errors, newest last. Kept in memory only (nothing
/// leaves the device); useful when someone contacts support.
class AppErrorLog {
  AppErrorLog._();

  static const _max = 30;
  static final List<String> _recent = [];

  static List<String> get recent => List.unmodifiable(_recent);

  static void record(Object error, StackTrace? stack, {String? where}) {
    final line =
        '${DateTime.now().toIso8601String()} ${where ?? 'error'}: $error';
    _recent.add(line);
    if (_recent.length > _max) _recent.removeAt(0);
    debugPrint(line);
    if (kDebugMode && stack != null) debugPrint('$stack');
  }

  @visibleForTesting
  static void clear() => _recent.clear();
}

/// Runs [body] so that no error can escape unnoticed: Flutter framework
/// errors, errors in async code and errors from the platform are all logged
/// and the app keeps running. In release, a broken widget shows a quiet
/// "something went wrong" card instead of the grey/red error screen.
Future<void> runGuarded(Future<void> Function() body) async {
  FlutterError.onError = (details) {
    AppErrorLog.record(
      details.exception,
      details.stack,
      where: details.library ?? 'flutter',
    );
    if (kDebugMode) FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppErrorLog.record(error, stack, where: 'platform');
    return true; // handled: do not crash
  };
  if (kReleaseMode) {
    ErrorWidget.builder = (details) => const _BrokenWidget();
  }
  await runZonedGuarded(
    body,
    (error, stack) => AppErrorLog.record(error, stack, where: 'zone'),
  );
}

class _BrokenWidget extends StatelessWidget {
  const _BrokenWidget();

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Something went wrong here. Go back and try again.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: const Color(0xFF8A8A8A),
            decoration: TextDecoration.none,
          ),
        ),
      ),
    ),
  );
}
