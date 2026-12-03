import 'recurrence.dart';
import 'task.dart';

enum OccurrenceStatus { done, skipped, open }

/// One task showing up on one day: a one-off task on its due date, or a single
/// occurrence of a recurring task.
class DayEntry {
  const DayEntry({required this.task, required this.at, required this.status});

  final Task task;

  /// When it is due (local time). For recurring tasks this identifies the
  /// occurrence: pass it to complete/skip/clear.
  final DateTime at;
  final OccurrenceStatus status;

  DateTime get day => dateOnly(at);
  bool get isTimed => task.hasDueTime;
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Monday of the week containing [d].
DateTime startOfWeek(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));

/// Every entry whose local day is in [startDay, endDay).
///
/// Tasks without a due date have no day, so they are left out unless
/// [includeUndatedCompletions] is set: then a completed undated task counts
/// as a "done" entry on the day it was completed (used by progress stats).
List<DayEntry> entriesInRange(
  List<Task> tasks,
  DateTime startDay,
  DateTime endDay, {
  bool includeUndatedCompletions = false,
}) {
  bool inRange(DateTime d) => !d.isBefore(startDay) && d.isBefore(endDay);
  final out = <DayEntry>[];

  for (final t in tasks) {
    final seriesStart = t.seriesStart;
    if (t.isRecurring && seriesStart != null) {
      var guard = 0;
      // One day of slack: the local day can differ from the series' zone day.
      for (final o in occurrencesOf(
        rrule: t.rrule!,
        start: seriesStart,
        zoneId: t.timezone ?? 'UTC',
        from: startDay.subtract(const Duration(days: 1)),
      )) {
        final ms = o.millisecondsSinceEpoch;
        final local = DateTime.fromMillisecondsSinceEpoch(ms);
        if (!local.isBefore(endDay)) break;
        if (++guard > 2000) break;
        if (!inRange(local)) continue;
        out.add(
          DayEntry(
            task: t,
            at: local,
            status: t.completedOccurrences.contains(ms)
                ? OccurrenceStatus.done
                : t.skippedOccurrences.contains(ms)
                ? OccurrenceStatus.skipped
                : OccurrenceStatus.open,
          ),
        );
      }
    } else if (t.dueAt != null) {
      final local = t.dueAt!.toLocal();
      if (inRange(local)) {
        out.add(
          DayEntry(
            task: t,
            at: local,
            status: t.isDone ? OccurrenceStatus.done : OccurrenceStatus.open,
          ),
        );
      }
    } else if (includeUndatedCompletions &&
        t.isDone &&
        t.completedAt != null &&
        inRange(t.completedAt!.toLocal())) {
      out.add(
        DayEntry(
          task: t,
          at: t.completedAt!.toLocal(),
          status: OccurrenceStatus.done,
        ),
      );
    }
  }

  out.sort(compareEntries);
  return out;
}

/// By time; all-day entries first within a day; then title.
int compareEntries(DayEntry a, DayEntry b) {
  final d = a.day.compareTo(b.day);
  if (d != 0) return d;
  if (a.isTimed != b.isTimed) return a.isTimed ? 1 : -1;
  final t = a.at.compareTo(b.at);
  if (t != 0) return t;
  return a.task.title.toLowerCase().compareTo(b.task.title.toLowerCase());
}

Map<DateTime, List<DayEntry>> groupByDay(Iterable<DayEntry> entries) {
  final out = <DateTime, List<DayEntry>>{};
  for (final e in entries) {
    (out[e.day] ??= []).add(e);
  }
  return out;
}

/// Counts for one day. Skipped entries are shown but do not count as planned.
class DayStat {
  const DayStat({
    required this.day,
    this.done = 0,
    this.open = 0,
    this.skipped = 0,
  });

  factory DayStat.of(DateTime day, Iterable<DayEntry> entries) {
    var done = 0, open = 0, skipped = 0;
    for (final e in entries) {
      switch (e.status) {
        case OccurrenceStatus.done:
          done++;
        case OccurrenceStatus.open:
          open++;
        case OccurrenceStatus.skipped:
          skipped++;
      }
    }
    return DayStat(day: day, done: done, open: open, skipped: skipped);
  }

  final DateTime day;
  final int done;
  final int open;
  final int skipped;

  int get planned => done + open;
  bool get isEmpty => planned == 0 && skipped == 0;
  bool get allDone => planned > 0 && open == 0;
}
