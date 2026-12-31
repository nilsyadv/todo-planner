import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/providers/database_provider.dart';
import '../../habits/domain/habit.dart' show dayKey;
import '../data/drift_day_log_repository.dart';
import '../domain/day_log.dart';

part 'day_log_providers.g.dart';

@Riverpod(keepAlive: true)
DayLogRepository dayLogRepository(Ref ref) =>
    DriftDayLogRepository(ref.watch(appDatabaseProvider));

/// Today's log (water, wake-up, bedtime).
@riverpod
Stream<DayLog> todayLog(Ref ref) => ref
    .watch(dayLogRepositoryProvider)
    .watchDay(dayKey(ref.watch(todayProvider)));

/// The last 7 days' logs (today included), by yyyy-MM-dd: sleep and mood
/// history on Home.
@riverpod
Stream<Map<String, DayLog>> weekLogs(Ref ref) {
  final today = ref.watch(todayProvider);
  final from = DateTime(today.year, today.month, today.day - 7);
  return ref
      .watch(dayLogRepositoryProvider)
      .watchRange(dayKey(from), dayKey(today));
}
