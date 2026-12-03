import '../../categories/domain/category.dart';
import '../../tasks/domain/recurrence.dart';
import '../../tasks/domain/task.dart';
import 'ai_plan.dart';

/// Turns suggestions into drafts the normal create/edit code understands.
///
/// - Category: matched by name, ignoring case; no match = no category.
/// - A time makes the task timed; a repeat or reminder needs a day, so
///   [today] stands in when the model gave none.
List<TaskDraft> planToDrafts(
  AiPlan plan,
  List<Category> categories, {
  required DateTime today,
}) {
  final byName = {
    for (final c in categories) c.name.trim().toLowerCase(): c.id,
  };

  return [for (final t in plan.tasks) _toDraft(t, byName, today)];
}

TaskDraft _toDraft(AiTask t, Map<String, String> byName, DateTime today) {
  final needsDay =
      t.date == null &&
      (t.hasTime || t.repeat != null || t.reminderMinutesBefore != null);
  final day =
      t.date ??
      (needsDay ? DateTime(today.year, today.month, today.day) : null);

  DateTime? due;
  if (day != null) {
    due = t.hasTime
        ? DateTime(day.year, day.month, day.day, t.hour!, t.minute!)
        : day;
  }

  RepeatRule? repeat;
  final r = t.repeat;
  if (r != null && due != null) {
    repeat = RepeatRule(
      frequency: r.frequency,
      interval: r.interval,
      weekdays: r.frequency == RepeatFrequency.weekly ? r.weekdays : const {},
    );
  }

  final key = t.category?.trim().toLowerCase();
  return TaskDraft(
    title: t.title,
    notes: t.notes,
    categoryId: key == null ? null : byName[key],
    priority: t.priority,
    dueAt: due,
    hasDueTime: due != null && t.hasTime,
    repeat: repeat,
    reminderOffsets: due != null && t.reminderMinutesBefore != null
        ? [t.reminderMinutesBefore!]
        : const [],
    subtaskTitles: t.subtasks,
  );
}
