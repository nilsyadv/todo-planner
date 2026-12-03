import 'task.dart';

class TaskFilter {
  const TaskFilter({
    this.categoryId,
    this.showCompleted = true,
    this.query = '',
    this.includeUndated = false,
  });

  final String? categoryId;
  final bool showCompleted;
  final String query;

  /// The home page shows only today's tasks; this also lists tasks that
  /// have no date at all.
  final bool includeUndated;

  TaskFilter copyWith({
    String? categoryId,
    bool clearCategory = false,
    bool? showCompleted,
    String? query,
    bool? includeUndated,
  }) {
    return TaskFilter(
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      showCompleted: showCompleted ?? this.showCompleted,
      query: query ?? this.query,
      includeUndated: includeUndated ?? this.includeUndated,
    );
  }
}

/// Filters then sorts: open before done, starred, higher priority,
/// earlier due date, newest first.
List<Task> applyTaskFilter(List<Task> tasks, TaskFilter filter) {
  final q = filter.query.trim().toLowerCase();
  final result = tasks.where((t) {
    if (filter.categoryId != null && t.categoryId != filter.categoryId) {
      return false;
    }
    if (!filter.showCompleted && t.isDone) return false;
    if (q.isNotEmpty) {
      final inTitle = t.title.toLowerCase().contains(q);
      final inNotes = t.notes?.toLowerCase().contains(q) ?? false;
      if (!inTitle && !inNotes) return false;
    }
    return true;
  }).toList();
  result.sort(compareTasks);
  return result;
}

int compareTasks(Task a, Task b) {
  if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
  if (a.isStarred != b.isStarred) return a.isStarred ? -1 : 1;
  final p = b.priority.index.compareTo(a.priority.index);
  if (p != 0) return p;
  final ad = a.dueAt;
  final bd = b.dueAt;
  if (ad != null && bd != null) {
    final d = ad.compareTo(bd);
    if (d != 0) return d;
  } else if (ad != null) {
    return -1;
  } else if (bd != null) {
    return 1;
  }
  return b.createdAt.compareTo(a.createdAt);
}
