import 'task.dart';

abstract interface class TaskRepository {
  /// All non-deleted tasks with subtasks, reminders and (for recurring tasks)
  /// their current occurrence.
  Stream<List<Task>> watchTasks();

  /// Emits null when the task does not exist or is deleted.
  Stream<Task?> watchTask(String id);

  Future<String> createTask(TaskDraft draft);

  /// Updates the whole task (for a series: all occurrences). Subtasks have
  /// their own methods.
  Future<void> updateTask(String id, TaskDraft draft);

  /// Edit "this and following": ends the series before [occurrence] and
  /// starts a new series from it using [draft]. Returns the id of the task
  /// holding the edited occurrence (the new one, or [id] when [occurrence] is
  /// the first one or the task does not repeat).
  Future<String> updateFromOccurrence(
    String id,
    DateTime occurrence,
    TaskDraft draft,
  );

  /// One-off: toggles done. Recurring: true completes the current occurrence,
  /// false undoes the most recent completion.
  Future<void> setDone(String id, bool done);
  Future<void> setStarred(String id, bool starred);

  /// Recurring tasks. [occurrence] is an instant from [Task.dueAt].
  Future<void> completeOccurrence(String taskId, DateTime occurrence);
  Future<void> skipOccurrence(String taskId, DateTime occurrence);

  /// Undoes a completion or skip of [occurrence].
  Future<void> clearOccurrence(String taskId, DateTime occurrence);

  /// Soft delete. Undo with [restoreTask].
  Future<void> deleteTask(String id);
  Future<void> restoreTask(String id);

  /// Tasks deleted but not gone for good, newest deletion first.
  Stream<List<DeletedTask>> watchDeletedTasks();

  Future<void> addSubtask(String taskId, String title);
  Future<void> renameSubtask(String id, String title);
  Future<void> setSubtaskDone(String id, bool done);
  Future<void> deleteSubtask(String id);
}
