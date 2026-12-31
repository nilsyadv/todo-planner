import 'recurrence.dart';
import 'reminder.dart';

enum Priority {
  none,
  low,
  medium,
  high;

  static Priority fromIndex(int i) =>
      Priority.values[i.clamp(0, Priority.values.length - 1)];
}

class Subtask {
  const Subtask({
    required this.id,
    required this.taskId,
    required this.title,
    required this.isDone,
    required this.sortOrder,
  });

  final String id;
  final String taskId;
  final String title;
  final bool isDone;
  final int sortOrder;
}

class Task {
  const Task({
    required this.id,
    required this.title,
    required this.priority,
    required this.isStarred,
    required this.isDone,
    required this.hasDueTime,
    required this.createdAt,
    required this.updatedAt,
    this.notes,
    this.categoryId,
    this.completedAt,
    this.dueAt,
    this.seriesStart,
    this.rrule,
    this.timezone,
    this.subtasks = const [],
    this.reminders = const [],
    this.completedOccurrences = const {},
    this.skippedOccurrences = const {},
    this.goalId,
  });

  final String id;
  final String title;
  final String? notes;
  final String? categoryId;

  /// The monthly goal this task is a step of.
  final String? goalId;
  final Priority priority;
  final bool isStarred;

  /// One-off task: completed flag. Recurring task: true only when a finite
  /// series has no occurrence left.
  final bool isDone;
  final DateTime? completedAt;

  /// Effective due instant. For recurring tasks this is the current
  /// occurrence (first not completed/skipped one from today on), so lists and
  /// sorting need no special case.
  final DateTime? dueAt;
  final bool hasDueTime;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Recurring only: the first occurrence of the series (DTSTART).
  final DateTime? seriesStart;

  /// Recurring only: RFC 5545 RRULE and the IANA zone it is evaluated in.
  final String? rrule;
  final String? timezone;

  final List<Subtask> subtasks;
  final List<Reminder> reminders;

  /// Recurring only: epoch millis of completed / skipped occurrences.
  final Set<int> completedOccurrences;
  final Set<int> skippedOccurrences;

  /// Completed or skipped: occurrences that are no longer open.
  Set<int> get handledOccurrences => {
    ...completedOccurrences,
    ...skippedOccurrences,
  };

  bool get isRecurring => rrule != null;

  /// Null when not recurring or when the rule is not editable in the app.
  RepeatRule? get repeat => rrule == null ? null : RepeatRule.tryParse(rrule!);

  int get doneSubtaskCount => subtasks.where((s) => s.isDone).length;

  bool isOverdue(DateTime now) {
    final due = dueAt;
    if (isDone || due == null) return false;
    if (hasDueTime) return due.isBefore(now);
    return due.isBefore(DateTime(now.year, now.month, now.day));
  }
}

/// Editable fields of a task, used for create and edit.
class TaskDraft {
  const TaskDraft({
    this.title = '',
    this.notes,
    this.categoryId,
    this.priority = Priority.none,
    this.isStarred = false,
    this.dueAt,
    this.hasDueTime = false,
    this.repeat,
    this.reminderOffsets = const [],
    this.subtaskTitles = const [],
    this.goalId,
  });

  factory TaskDraft.fromTask(Task t) => TaskDraft(
    title: t.title,
    notes: t.notes,
    categoryId: t.categoryId,
    goalId: t.goalId,
    priority: t.priority,
    isStarred: t.isStarred,
    // For a series the editable date is its start, not the current
    // occurrence.
    dueAt: t.seriesStart ?? t.dueAt,
    hasDueTime: t.hasDueTime,
    repeat: t.repeat,
    reminderOffsets: [for (final r in t.reminders) r.offsetMinutes]..sort(),
  );

  final String title;
  final String? notes;
  final String? categoryId;
  final Priority priority;
  final bool isStarred;
  final DateTime? dueAt;
  final bool hasDueTime;

  /// Requires [dueAt]; ignored by the repository otherwise.
  final RepeatRule? repeat;

  /// Minutes before due. Requires [dueAt].
  final List<int> reminderOffsets;

  /// Only used on create. Subtasks of existing tasks are edited directly.
  final List<String> subtaskTitles;

  /// The monthly goal this task is a step of.
  final String? goalId;

  /// Clearing the due date also clears repeat and reminders, which make no
  /// sense without one.
  TaskDraft copyWith({
    String? title,
    String? notes,
    bool clearNotes = false,
    String? categoryId,
    bool clearCategory = false,
    Priority? priority,
    bool? isStarred,
    DateTime? dueAt,
    bool clearDue = false,
    bool? hasDueTime,
    RepeatRule? repeat,
    bool clearRepeat = false,
    List<int>? reminderOffsets,
    List<String>? subtaskTitles,
    String? goalId,
    bool clearGoal = false,
  }) {
    return TaskDraft(
      title: title ?? this.title,
      notes: clearNotes ? null : (notes ?? this.notes),
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      priority: priority ?? this.priority,
      isStarred: isStarred ?? this.isStarred,
      dueAt: clearDue ? null : (dueAt ?? this.dueAt),
      hasDueTime: clearDue ? false : (hasDueTime ?? this.hasDueTime),
      repeat: (clearDue || clearRepeat) ? null : (repeat ?? this.repeat),
      reminderOffsets: clearDue
          ? const []
          : (reminderOffsets ?? this.reminderOffsets),
      subtaskTitles: subtaskTitles ?? this.subtaskTitles,
      goalId: clearGoal ? null : (goalId ?? this.goalId),
    );
  }
}
