import 'calendar.dart' show dateOnly;
import 'task.dart';

/// One missed task and where it should move to.
class Reschedule {
  const Reschedule({required this.task, required this.to});

  final Task task;
  final DateTime to;
}

/// Open, one-off tasks whose due day is before today. Repeating tasks are
/// left alone: a missed occurrence is simply missed.
List<Task> missedTasks(List<Task> tasks, DateTime now) {
  final today = dateOnly(now);
  return [
    for (final t in tasks)
      if (!t.isDone &&
          !t.isRecurring &&
          t.dueAt != null &&
          dateOnly(t.dueAt!.toLocal()).isBefore(today))
        t,
  ];
}

/// Spreads the missed tasks from today on, at most [perDay] tasks a day
/// (counting what is already due that day). Highest priority first, then the
/// oldest. A timed task keeps its time of day; if that has already passed
/// today it moves to the next full hour. Pure.
List<Reschedule> planReschedule(
  List<Task> tasks,
  DateTime now, {
  int perDay = 5,
}) {
  final missed = missedTasks(tasks, now)
    ..sort((a, b) {
      final p = b.priority.index.compareTo(a.priority.index);
      return p != 0 ? p : a.dueAt!.compareTo(b.dueAt!);
    });
  if (missed.isEmpty) return const [];

  final today = dateOnly(now);
  // What is already due on each day from today on.
  final load = <DateTime, int>{};
  for (final t in tasks) {
    if (t.isDone || t.dueAt == null) continue;
    final d = dateOnly(t.dueAt!.toLocal());
    if (!d.isBefore(today)) load[d] = (load[d] ?? 0) + 1;
  }

  final out = <Reschedule>[];
  for (final t in missed) {
    var day = today;
    while ((load[day] ?? 0) >= perDay) {
      day = DateTime(day.year, day.month, day.day + 1);
    }
    load[day] = (load[day] ?? 0) + 1;

    DateTime to;
    if (t.hasDueTime) {
      final old = t.dueAt!.toLocal();
      to = DateTime(day.year, day.month, day.day, old.hour, old.minute);
      if (day == today && !to.isAfter(now)) {
        to = DateTime(now.year, now.month, now.day, now.hour + 1);
      }
    } else {
      to = day;
    }
    out.add(Reschedule(task: t, to: to));
  }
  return out;
}

/// Everything that still needs a day: missed tasks (oldest first), then open
/// steps of a goal without a date, then other open tasks without a date (high
/// priority, then oldest first). Repeating tasks plan themselves. Pure.
List<Task> tasksToPlan(List<Task> tasks, DateTime now) {
  final missed = missedTasks(tasks, now)
    ..sort((a, b) => a.dueAt!.compareTo(b.dueAt!));
  final undated =
      [
        for (final t in tasks)
          if (!t.isDone && !t.isRecurring && t.dueAt == null) t,
      ]..sort((a, b) {
        if ((a.goalId == null) != (b.goalId == null)) {
          return a.goalId == null ? 1 : -1;
        }
        final p = b.priority.index.compareTo(a.priority.index);
        return p != 0 ? p : a.createdAt.compareTo(b.createdAt);
      });
  return [...missed, ...undated];
}

/// The half hour at [hours] (0-24, from midnight) on [day]. Pure.
DateTime halfHourAt(DateTime day, double hours) {
  final half = (hours * 2).floor().clamp(0, 47);
  return DateTime(day.year, day.month, day.day, half ~/ 2, half.isOdd ? 30 : 0);
}

/// [task]'s due moment on [day]: a timed task keeps its time of day, a
/// date-only task becomes that date. Pure.
DateTime moveToDay(Task task, DateTime day) {
  final due = task.dueAt?.toLocal();
  if (task.hasDueTime && due != null) {
    return DateTime(day.year, day.month, day.day, due.hour, due.minute);
  }
  return DateTime(day.year, day.month, day.day);
}

/// The next [weekday] (DateTime.monday ...) strictly after [from].
DateTime nextWeekday(DateTime from, int weekday) {
  final start = dateOnly(from);
  final ahead = (weekday - start.weekday) % 7;
  return DateTime(
    start.year,
    start.month,
    start.day + (ahead == 0 ? 7 : ahead),
  );
}
