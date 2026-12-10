import 'calendar.dart';
import 'task.dart';

/// How far back streaks and totals look.
const progressWindowDays = 365;

class ProgressStats {
  const ProgressStats({
    required this.today,
    required this.week,
    required this.currentStreak,
    required this.bestStreak,
    required this.completedInWindow,
    required this.done30,
    required this.planned30,
    this.year = const [],
  });

  final DayStat today;

  /// Monday to Sunday of the current week (future days included, mostly open).
  final List<DayStat> week;

  /// Consecutive days with at least one completed task, ending today (or
  /// yesterday while today has none yet).
  final int currentStreak;
  final int bestStreak;

  final int completedInWindow;

  /// Last 30 days up to and including today.
  final int done30;
  final int planned30;

  /// One stat per day of the window, oldest first, ending today (for the
  /// year heatmap).
  final List<DayStat> year;

  int get weekDone => week.fold(0, (a, d) => a + d.done);
  int get weekPlanned => week.fold(0, (a, d) => a + d.planned);

  /// Null when nothing was planned.
  double? get weekRate => weekPlanned == 0 ? null : weekDone / weekPlanned;
  double? get rate30 => planned30 == 0 ? null : done30 / planned30;
}

/// Pure: everything derives from [tasks] and [now].
///
/// A task counts on the day it is due (one-off) or on each occurrence's day
/// (recurring), even if it is completed on another day. Undated tasks count
/// on the day they were completed. Skipped occurrences are ignored.
ProgressStats computeProgress(List<Task> tasks, DateTime now) {
  final today = dateOnly(now);
  final weekStart = startOfWeek(today);
  final weekEnd = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
  final windowStart = DateTime(
    today.year,
    today.month,
    today.day - (progressWindowDays - 1),
  );
  final rangeStart = windowStart.isBefore(weekStart) ? windowStart : weekStart;
  final rangeEnd = weekEnd.isAfter(today) ? weekEnd : today;

  final byDay = groupByDay(
    entriesInRange(
      tasks,
      rangeStart,
      DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day + 1),
      includeUndatedCompletions: true,
    ),
  );

  DayStat stat(DateTime d) => DayStat.of(d, byDay[d] ?? const []);
  DateTime shift(DateTime d, int days) =>
      DateTime(d.year, d.month, d.day + days);

  final week = [for (var i = 0; i < 7; i++) stat(shift(weekStart, i))];

  var completed = 0;
  var best = 0;
  var run = 0;
  final year = <DayStat>[];
  for (var i = 0; i < progressWindowDays; i++) {
    final s = stat(shift(windowStart, i));
    year.add(s);
    completed += s.done;
    if (s.done > 0) {
      run++;
      if (run > best) best = run;
    } else {
      run = 0;
    }
  }

  // Today without a completion yet does not break the streak.
  var cursor = stat(today).done > 0 ? today : shift(today, -1);
  var current = 0;
  while (!cursor.isBefore(windowStart) && stat(cursor).done > 0) {
    current++;
    cursor = shift(cursor, -1);
  }

  var done30 = 0, planned30 = 0;
  for (var i = 0; i < 30; i++) {
    final s = stat(shift(today, -i));
    done30 += s.done;
    planned30 += s.planned;
  }

  return ProgressStats(
    today: stat(today),
    week: week,
    currentStreak: current,
    bestStreak: best,
    completedInWindow: completed,
    done30: done30,
    planned30: planned30,
    year: year,
  );
}

/// More detail for the "Overall" card, all from the past-year day list.
class OverallDetails {
  const OverallDetails({
    required this.yearDone,
    required this.yearPlanned,
    required this.activeDays,
    required this.daysInWindow,
    required this.bestDay,
    required this.bestDayDone,
    required this.averagePerActiveDay,
    required this.busiestWeekday,
    required this.doneThisMonth,
    required this.doneLastMonth,
    required this.perfectDays,
  });

  final int yearDone;
  final int yearPlanned;

  /// Days with at least one completed task.
  final int activeDays;
  final int daysInWindow;

  /// The day with the most tasks done (null when none).
  final DateTime? bestDay;
  final int bestDayDone;
  final double? averagePerActiveDay;

  /// DateTime.monday..sunday: the weekday with the most tasks done.
  final int? busiestWeekday;
  final int doneThisMonth;
  final int doneLastMonth;

  /// Days where everything planned was done.
  final int perfectDays;

  double? get yearRate => yearPlanned == 0 ? null : yearDone / yearPlanned;
}

/// Pure: [stats.year] ends at [today].
OverallDetails overallDetails(ProgressStats stats, DateTime today) {
  var done = 0, planned = 0, active = 0, perfect = 0;
  DateTime? best;
  var bestDone = 0;
  final byWeekday = List<int>.filled(8, 0);
  var thisMonth = 0, lastMonth = 0;
  final lastMonthStart = DateTime(today.year, today.month - 1);
  for (final d in stats.year) {
    done += d.done;
    planned += d.planned;
    if (d.done > 0) {
      active++;
      byWeekday[d.day.weekday] += d.done;
      if (d.done > bestDone) {
        bestDone = d.done;
        best = d.day;
      }
    }
    if (d.allDone) perfect++;
    if (d.day.year == today.year && d.day.month == today.month) {
      thisMonth += d.done;
    } else if (d.day.year == lastMonthStart.year &&
        d.day.month == lastMonthStart.month) {
      lastMonth += d.done;
    }
  }
  int? busiest;
  var most = 0;
  for (var w = 1; w <= 7; w++) {
    if (byWeekday[w] > most) {
      most = byWeekday[w];
      busiest = w;
    }
  }
  return OverallDetails(
    yearDone: done,
    yearPlanned: planned,
    activeDays: active,
    daysInWindow: stats.year.length,
    bestDay: best,
    bestDayDone: bestDone,
    averagePerActiveDay: active == 0 ? null : done / active,
    busiestWeekday: busiest,
    doneThisMonth: thisMonth,
    doneLastMonth: lastMonth,
    perfectDays: perfect,
  );
}
