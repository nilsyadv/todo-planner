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

/// The task open in the right-hand pane on a tablet (null = none).
@riverpod
class SelectedTask extends _$SelectedTask {
  @override
  String? build() => null;

  void select(String? id) => state = id;
}

/// The day the home page lists. Null = today; tapping a day in the week strip
/// picks another one (the page stays where it is).
@riverpod
class HomeDay extends _$HomeDay {
  @override
  DateTime? build() => null;

  void select(DateTime day) {
    final picked = dateOnly(day);
    state = picked == ref.read(todayProvider) ? null : picked;
  }

  void backToToday() => state = null;
}

/// The day shown on the home page.
@riverpod
DateTime homeDayResolved(Ref ref) =>
    ref.watch(homeDayProvider) ?? ref.watch(todayProvider);

/// What the home page may show: tasks that fall on the chosen day (a one-off
/// task due that day, that day's turn of a repeating one), plus tasks without
/// a date when the "No date" chip is on and the day is today. Other days are
/// in the week strip and the calendar.
@riverpod
Future<List<Task>> homeTasks(Ref ref) async {
  final all = await ref.watch(allTasksProvider.future);
  final today = ref.watch(todayProvider);
  final day = ref.watch(homeDayResolvedProvider);
  final includeUndated = ref.watch(taskFilterControllerProvider).includeUndated;
  final next = DateTime(day.year, day.month, day.day + 1);
  final onDay = {for (final e in entriesInRange(all, day, next)) e.task.id};
  return [
    for (final t in all)
      if (onDay.contains(t.id) ||
          (includeUndated && day == today && t.dueAt == null && !t.isRecurring))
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
