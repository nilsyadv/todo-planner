import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/providers/database_provider.dart';
import '../data/drift_focus_repository.dart';
import '../domain/pomodoro.dart';

part 'focus_providers.g.dart';

@Riverpod(keepAlive: true)
FocusRepository focusRepository(Ref ref) =>
    DriftFocusRepository(ref.watch(appDatabaseProvider));

/// task id -> total focus seconds.
@riverpod
Stream<Map<String, int>> focusSecondsByTask(Ref ref) =>
    ref.watch(focusRepositoryProvider).watchSecondsByTask();
