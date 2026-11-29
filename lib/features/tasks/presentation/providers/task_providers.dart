import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../../../core/providers/database_provider.dart';
import '../../../../core/providers/local_zone_provider.dart';
import '../../data/drift_task_repository.dart';
import '../../domain/calendar.dart';
import '../../domain/task.dart';
import '../../domain/task_filter.dart';
import '../../domain/task_repository.dart';

part 'task_providers.g.dart';

@Riverpod(keepAlive: true)
TaskRepository taskRepository(Ref ref) {
  final zone = ref.watch(localZoneProvider);
  return DriftTaskRepository(
    ref.watch(appDatabaseProvider),
    localZoneId: () => zone.id,
  );
}

@riverpod
Stream<List<Task>> allTasks(Ref ref) =>
    ref.watch(taskRepositoryProvider).watchTasks();

@riverpod
Stream<Task?> task(Ref ref, String id) =>
    ref.watch(taskRepositoryProvider).watchTask(id);

@riverpod
class TaskFilterController extends _$TaskFilterController {
  @override
  TaskFilter build() => const TaskFilter();

  void setCategory(String? id) => state = id == null
      ? state.copyWith(clearCategory: true)
      : state.copyWith(categoryId: id);

  void setShowCompleted(bool value) =>
      state = state.copyWith(showCompleted: value);

  void setQuery(String query) => state = state.copyWith(query: query);

  void setIncludeUndated(bool value) =>
      state = state.copyWith(includeUndated: value);
}

/// What the home page may show: tasks that fall on today (a one-off task due
/// today, today's turn of a repeating one), plus tasks without a date when
/// the "No date" chip is on. Past and future days are not listed here (the
/// calendar has them).
@riverpod
Future<List<Task>> homeTasks(Ref ref) async {
  final all = await ref.watch(allTasksProvider.future);
  final today = ref.watch(todayProvider);
  final includeUndated = ref.watch(taskFilterControllerProvider).includeUndated;
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  final onToday = {
    for (final e in entriesInRange(all, today, tomorrow)) e.task.id,
  };
  return [
    for (final t in all)
      if (onToday.contains(t.id) ||
          (includeUndated && t.dueAt == null && !t.isRecurring))
        t,
  ];
}

/// Filtered and sorted tasks for the list screen.
@riverpod
Future<List<Task>> visibleTasks(Ref ref) async {
  final base = await ref.watch(homeTasksProvider.future);
  final filter = ref.watch(taskFilterControllerProvider);
  return applyTaskFilter(base, filter);
}
