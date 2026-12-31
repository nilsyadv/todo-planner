import 'dart:async';

import 'package:planner/core/theme/app_theme.dart';

/// Runs before every test file: a theme's own Google font must never be
/// fetched in tests (no network there).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AppTheme.themeFonts = false;
  await testMain();
}
