import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../categories/presentation/providers/category_providers.dart';
import '../../focus/presentation/focus_providers.dart';
import '../../habits/presentation/habit_providers.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../domain/weekly_review.dart';

part 'review_providers.g.dart';

/// The review of the week starting on [weekStart] (a date-only Monday).
@riverpod
Future<WeeklyReview> weeklyReview(Ref ref, DateTime weekStart) async {
  final tasks = await ref.watch(allTasksProvider.future);
  final categories = await ref.watch(categoriesProvider.future);
  final habits = await ref.watch(habitsProvider.future);
  final done = await ref.watch(habitDoneDaysProvider.future);
  final focusSeconds = await ref
      .read(focusRepositoryProvider)
      .secondsBetween(
        weekStart,
        DateTime(weekStart.year, weekStart.month, weekStart.day + 7),
      );
  return computeWeeklyReview(
    tasks: tasks,
    categories: categories,
    habits: habits,
    habitDoneDays: done,
    weekStart: weekStart,
    now: DateTime.now(),
    focusSeconds: focusSeconds,
  );
}
