import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/providers/database_provider.dart';
import '../../habits/presentation/habit_providers.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../data/drift_goal_repository.dart';
import '../domain/goal.dart';

final goalRepositoryProvider = Provider<GoalRepository>(
  (ref) => DriftGoalRepository(ref.watch(appDatabaseProvider)),
);

final goalsProvider = StreamProvider.autoDispose<List<Goal>>(
  (ref) => ref.watch(goalRepositoryProvider).watchGoals(),
);

final goalLogsProvider = StreamProvider.autoDispose<List<GoalLog>>(
  (ref) => ref.watch(goalRepositoryProvider).watchLogs(),
);

/// Every goal with where it stands today; null while loading.
final goalStatusesProvider = Provider.autoDispose<List<GoalStatus>?>((ref) {
  final goals = ref.watch(goalsProvider).value;
  final logs = ref.watch(goalLogsProvider).value;
  final tasks = ref.watch(allTasksProvider).value;
  final days = ref.watch(habitDoneDaysProvider).value;
  final today = ref.watch(todayProvider);
  if (goals == null || logs == null || tasks == null || days == null) {
    return null;
  }
  final steps = <Task>[
    for (final t in tasks)
      if (t.goalId != null) t,
  ];
  return [
    for (final g in goals)
      computeGoal(
        goal: g,
        today: today,
        tasks: steps,
        doneDays: days[g.habitId] ?? const {},
        logs: logs,
      ),
  ];
});

/// The goals of one month (yyyy-MM); null while loading.
final monthGoalsProvider = Provider.autoDispose
    .family<List<GoalStatus>?, String>(
      (ref, month) => ref
          .watch(goalStatusesProvider)
          ?.where((g) => g.goal.month == month)
          .toList(),
    );
