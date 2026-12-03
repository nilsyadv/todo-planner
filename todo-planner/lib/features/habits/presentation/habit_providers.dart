import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/providers/database_provider.dart';
import '../data/drift_habit_repository.dart';
import '../domain/habit.dart';

part 'habit_providers.g.dart';

@Riverpod(keepAlive: true)
HabitRepository habitRepository(Ref ref) =>
    DriftHabitRepository(ref.watch(appDatabaseProvider));

@riverpod
Stream<List<Habit>> habits(Ref ref) =>
    ref.watch(habitRepositoryProvider).watchHabits();

@riverpod
Stream<Map<String, Set<String>>> habitDoneDays(Ref ref) =>
    ref.watch(habitRepositoryProvider).watchDoneDays();
