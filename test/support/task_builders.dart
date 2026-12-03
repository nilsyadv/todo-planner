import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/task.dart';

int ms(DateTime local) => local.toUtc().millisecondsSinceEpoch;

/// One-off task. [due] is local time.
Task oneOff(
  String id, {
  DateTime? due,
  bool hasTime = false,
  bool done = false,
  DateTime? completedAt,
  String? title,
}) {
  final c = DateTime(2026, 1, 1);
  return Task(
    id: id,
    title: title ?? id,
    priority: Priority.none,
    isStarred: false,
    isDone: done,
    hasDueTime: hasTime,
    createdAt: c,
    updatedAt: c,
    dueAt: due,
    completedAt: done ? (completedAt ?? due) : null,
  );
}

/// Daily series starting [start] (local time), evaluated in UTC so the
/// occurrence instants are exactly [start] + n days.
Task daily(
  String id, {
  required DateTime start,
  bool hasTime = true,
  Set<DateTime> done = const {},
  Set<DateTime> skipped = const {},
  RepeatRule rule = const RepeatRule(frequency: RepeatFrequency.daily),
}) {
  final c = DateTime(2026, 1, 1);
  return Task(
    id: id,
    title: id,
    priority: Priority.none,
    isStarred: false,
    isDone: false,
    hasDueTime: hasTime,
    createdAt: c,
    updatedAt: c,
    dueAt: start,
    seriesStart: start,
    rrule: rule.toRruleString(),
    timezone: 'UTC',
    completedOccurrences: {for (final d in done) ms(d)},
    skippedOccurrences: {for (final d in skipped) ms(d)},
  );
}
