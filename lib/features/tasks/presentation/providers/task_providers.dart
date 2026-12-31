import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/providers/database_provider.dart';
import '../../../../core/providers/local_zone_provider.dart';
import '../../data/drift_task_repository.dart';
import '../../domain/task.dart';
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
