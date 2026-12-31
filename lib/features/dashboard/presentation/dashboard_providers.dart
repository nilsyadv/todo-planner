import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/providers/clock_provider.dart';
import '../../categories/presentation/providers/category_providers.dart';
import '../../focus/presentation/focus_providers.dart';
import '../../habits/presentation/habit_providers.dart';
import '../../tasks/domain/calendar.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../domain/dashboard.dart';

part 'dashboard_providers.g.dart';

@riverpod
Future<DashboardData> dashboard(Ref ref) async {
  final tasks = await ref.watch(allTasksProvider.future);
  final categories = await ref.watch(categoriesProvider.future);
  final habits = await ref.watch(habitsProvider.future);
  final done = await ref.watch(habitDoneDaysProvider.future);
  final today = ref.watch(todayProvider);
  final monday = startOfWeek(today);
  final focus = <int>[];
  final repo = ref.read(focusRepositoryProvider);
  for (var i = 0; i < 7; i++) {
    final d = DateTime(monday.year, monday.month, monday.day + i);
    try {
      final s = await repo.secondsBetween(
        d,
        DateTime(d.year, d.month, d.day + 1),
      );
      focus.add(s ~/ 60);
    } catch (_) {
      focus.add(0);
    }
  }
  return computeDashboard(
    tasks: tasks,
    categories: categories,
    habits: habits,
    habitDoneDays: done,
    now: today,
    focusMinutes: focus,
  );
}
