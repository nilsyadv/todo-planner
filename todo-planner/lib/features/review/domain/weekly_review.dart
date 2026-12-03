import 'package:intl/intl.dart';

import '../../categories/domain/category.dart';
import '../../habits/domain/habit.dart';
import '../../tasks/domain/calendar.dart';
import '../../tasks/domain/task.dart';

/// One Monday-to-Sunday week in numbers. Pure: everything comes in as
/// arguments, nothing reads the clock.
class WeeklyReview {
  const WeeklyReview({
    required this.weekStart,
    required this.planned,
    required this.completed,
    required this.missed,
    required this.doneByDay,
    required this.topCategory,
    required this.habitsDone,
    required this.habitsScheduled,
    required this.focusSeconds,
  });

  final DateTime weekStart;

  /// Tasks due this week (skipped ones are not counted).
  final int planned;
  final int completed;

  /// Open and already past.
  final int missed;

  /// Completed per weekday, Monday first (7 values).
  final List<int> doneByDay;
  final String? topCategory;
  final int habitsDone;
  final int habitsScheduled;
  final int focusSeconds;

  DateTime get weekEnd =>
      DateTime(weekStart.year, weekStart.month, weekStart.day + 6);

  /// 0..1, or null when nothing was planned.
  double? get rate => planned == 0 ? null : completed / planned;

  /// Weekday index (0 = Monday) with the most completions, null when none.
  int? get bestDay {
    var best = -1;
    var bestCount = 0;
    for (var i = 0; i < 7; i++) {
      if (doneByDay[i] > bestCount) {
        bestCount = doneByDay[i];
        best = i;
      }
    }
    return best < 0 ? null : best;
  }

  bool get isEmpty => planned == 0 && habitsScheduled == 0 && focusSeconds == 0;

  /// Plain text to copy or share.
  String toText() {
    final f = DateFormat.MMMd();
    final b = StringBuffer(
      'My week, ${f.format(weekStart)} - ${f.format(weekEnd)}\n',
    );
    b.writeln(
      'Tasks: $completed of $planned done'
      '${rate == null ? '' : ' (${(rate! * 100).round()}%)'}',
    );
    if (missed > 0) b.writeln('Missed: $missed');
    final day = bestDay;
    if (day != null) {
      b.writeln(
        'Best day: ${DateFormat.EEEE().format(weekStart.add(Duration(days: day)))}'
        ' (${doneByDay[day]} done)',
      );
    }
    if (topCategory != null) b.writeln('Most done in: $topCategory');
    if (habitsScheduled > 0) {
      b.writeln('Habits: $habitsDone of $habitsScheduled ticked');
    }
    if (focusSeconds > 0) {
      b.writeln('Focus time: ${formatFocus(focusSeconds)}');
    }
    return b.toString().trimRight();
  }
}

/// `1 h 05 min` / `25 min`.
String formatFocus(int seconds) {
  final minutes = (seconds / 60).round();
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return '$h h ${m.toString().padLeft(2, '0')} min';
}

/// [weekStart] must be a Monday (date only). [now] decides what is "past".
WeeklyReview computeWeeklyReview({
  required List<Task> tasks,
  required List<Category> categories,
  required List<Habit> habits,
  required Map<String, Set<String>> habitDoneDays,
  required DateTime weekStart,
  required DateTime now,
  int focusSeconds = 0,
}) {
  final start = dateOnly(weekStart);
  final end = DateTime(start.year, start.month, start.day + 7);
  final today = dateOnly(now);

  final entries = entriesInRange(
    tasks,
    start,
    end,
  ).where((e) => e.status != OccurrenceStatus.skipped).toList();

  var completed = 0;
  var missed = 0;
  final byDay = List<int>.filled(7, 0);
  final byCategory = <String, int>{};
  for (final e in entries) {
    if (e.status == OccurrenceStatus.done) {
      completed++;
      byDay[e.day.weekday - 1]++;
      final c = e.task.categoryId;
      if (c != null) byCategory[c] = (byCategory[c] ?? 0) + 1;
    } else if (e.day.isBefore(today)) {
      missed++;
    }
  }

  String? top;
  var topCount = 0;
  byCategory.forEach((id, n) {
    if (n > topCount) {
      topCount = n;
      final match = categories.where((c) => c.id == id);
      top = match.isEmpty ? null : match.first.name;
    }
  });

  // Habits: scheduled days from the day the habit existed up to today.
  var hScheduled = 0;
  var hDone = 0;
  for (final h in habits) {
    final created = dateOnly(h.createdAt);
    final done = habitDoneDays[h.id] ?? const <String>{};
    for (var i = 0; i < 7; i++) {
      final d = DateTime(start.year, start.month, start.day + i);
      if (d.isAfter(today)) break;
      final ticked = done.contains(dayKey(d));
      if (ticked || (h.scheduledOn(d) && !d.isBefore(created))) {
        hScheduled++;
        if (ticked) hDone++;
      }
    }
  }

  return WeeklyReview(
    weekStart: start,
    planned: entries.length,
    completed: completed,
    missed: missed,
    doneByDay: byDay,
    topCategory: top,
    habitsDone: hDone,
    habitsScheduled: hScheduled,
    focusSeconds: focusSeconds,
  );
}
