import '../../categories/domain/category.dart';
import '../../habits/domain/habit.dart';
import '../../tasks/domain/calendar.dart';
import '../../tasks/domain/task.dart';

/// One day on the dashboard's line chart.
class DashDay {
  const DashDay(this.day, {this.done = 0, this.planned = 0});

  final DateTime day;
  final int done;

  /// Done + still open (skipped does not count).
  final int planned;
}

/// One weekday column (Mon..Sun of this week).
class DashWeekday {
  const DashWeekday(
    this.day, {
    this.done = 0,
    this.open = 0,
    this.habitsDone = 0,
  });

  final DateTime day;
  final int done;
  final int open;
  final int habitsDone;
}

/// Completions in one month, split by category id (null = no category).
class DashMonth {
  const DashMonth(this.month, this.byCategory);

  final DateTime month;
  final Map<String?, int> byCategory;

  int get total => byCategory.values.fold(0, (a, b) => a + b);
}

/// Everything the dashboard draws. Pure: built from plain data and [now].
class DashboardData {
  const DashboardData({
    required this.today,
    required this.weekDone,
    required this.lastWeekDone,
    required this.openToday,
    required this.overdue,
    required this.todayDone,
    required this.todayPlanned,
    required this.habitsToday,
    required this.habitsDueToday,
    required this.weekPlanned,
    required this.days,
    required this.week,
    required this.months,
    required this.categoryShare,
    required this.openByPriority,
    required this.doneDaysThisMonth,
    required this.done30,
    required this.planned30,
    required this.categories,
    this.focusMinutes = const [0, 0, 0, 0, 0, 0, 0],
  });

  /// Focus minutes Mon..Sun this week.
  final List<int> focusMinutes;

  final DateTime today;
  final int weekDone;
  final int lastWeekDone;
  final int openToday;
  final int overdue;
  final int todayDone;
  final int todayPlanned;
  final int habitsToday;
  final int habitsDueToday;
  final int weekPlanned;

  /// The last 14 days, oldest first (today last).
  final List<DashDay> days;

  /// This week, Monday first.
  final List<DashWeekday> week;

  /// The last 4 months, oldest first.
  final List<DashMonth> months;

  /// Done in the last 30 days by category id, biggest first.
  final List<MapEntry<String?, int>> categoryShare;

  /// Open (not done) dated or undated tasks by priority.
  final Map<Priority, int> openByPriority;

  /// Days of the current month with at least one completion.
  final Set<int> doneDaysThisMonth;
  final int done30;
  final int planned30;
  final Map<String, Category> categories;

  double? get rate30 => planned30 == 0 ? null : done30 / planned30;
  double? get todayRate => todayPlanned == 0 ? null : todayDone / todayPlanned;
  double? get weekRate => weekPlanned == 0 ? null : weekDone / weekPlanned;
  double? get habitRate =>
      habitsDueToday == 0 ? null : habitsToday / habitsDueToday;

  bool get isEmpty =>
      done30 == 0 && planned30 == 0 && openToday == 0 && weekPlanned == 0;
}

DateTime _shift(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

DashboardData computeDashboard({
  required List<Task> tasks,
  required List<Category> categories,
  required List<Habit> habits,
  required Map<String, Set<String>> habitDoneDays,
  required DateTime now,
  List<int> focusMinutes = const [0, 0, 0, 0, 0, 0, 0],
}) {
  final today = dateOnly(now);
  final weekStart = startOfWeek(today);
  final monthStart4 = DateTime(today.year, today.month - 3);
  final from = [
    monthStart4,
    _shift(weekStart, -7),
    _shift(today, -29),
  ].reduce((a, b) => a.isBefore(b) ? a : b);
  final to = _shift(weekStart, 7).isAfter(_shift(today, 1))
      ? _shift(weekStart, 7)
      : _shift(today, 1);
  final entries = entriesInRange(
    tasks,
    from,
    to,
    includeUndatedCompletions: true,
  );

  final byDay = <DateTime, List<DayEntry>>{};
  for (final e in entries) {
    byDay.putIfAbsent(e.day, () => []).add(e);
  }
  int doneOn(DateTime d) => (byDay[d] ?? const [])
      .where((e) => e.status == OccurrenceStatus.done)
      .length;
  int openOn(DateTime d) => (byDay[d] ?? const [])
      .where((e) => e.status == OccurrenceStatus.open)
      .length;

  final days = [
    for (var i = 13; i >= 0; i--)
      () {
        final d = _shift(today, -i);
        final done = doneOn(d);
        return DashDay(d, done: done, planned: done + openOn(d));
      }(),
  ];

  int habitsDoneOn(DateTime d) {
    final key = dayKey(d);
    return habits
        .where(
          (h) =>
              h.scheduledOn(d) && (habitDoneDays[h.id]?.contains(key) ?? false),
        )
        .length;
  }

  final week = [
    for (var i = 0; i < 7; i++)
      () {
        final d = _shift(weekStart, i);
        return DashWeekday(
          d,
          done: doneOn(d),
          open: openOn(d),
          habitsDone: habitsDoneOn(d),
        );
      }(),
  ];

  var weekDone = 0, weekPlanned = 0, lastWeekDone = 0;
  for (final w in week) {
    weekDone += w.done;
    weekPlanned += w.done + w.open;
  }
  for (var i = 0; i < 7; i++) {
    lastWeekDone += doneOn(_shift(weekStart, i - 7));
  }

  var done30 = 0, planned30 = 0;
  final share = <String?, int>{};
  for (var i = 0; i < 30; i++) {
    final d = _shift(today, -i);
    for (final e in byDay[d] ?? const <DayEntry>[]) {
      if (e.status == OccurrenceStatus.done) {
        done30++;
        planned30++;
        share[e.task.categoryId] = (share[e.task.categoryId] ?? 0) + 1;
      } else if (e.status == OccurrenceStatus.open) {
        planned30++;
      }
    }
  }

  final months = <DashMonth>[];
  for (var k = 3; k >= 0; k--) {
    final m = DateTime(today.year, today.month - k);
    final next = DateTime(m.year, m.month + 1);
    final split = <String?, int>{};
    for (final e in entries) {
      if (e.status != OccurrenceStatus.done) continue;
      if (e.day.isBefore(m) || !e.day.isBefore(next)) continue;
      split[e.task.categoryId] = (split[e.task.categoryId] ?? 0) + 1;
    }
    months.add(DashMonth(m, split));
  }

  final monthDays = <int>{};
  for (final e in entries) {
    if (e.status == OccurrenceStatus.done &&
        e.day.year == today.year &&
        e.day.month == today.month) {
      monthDays.add(e.day.day);
    }
  }

  var overdue = 0;
  for (final e in entries) {
    if (e.status == OccurrenceStatus.open && e.day.isBefore(today)) overdue++;
  }

  final byPriority = <Priority, int>{};
  for (final t in tasks) {
    if (t.isDone) continue;
    byPriority[t.priority] = (byPriority[t.priority] ?? 0) + 1;
  }

  final todayDone = doneOn(today);
  final openToday = openOn(today);
  return DashboardData(
    today: today,
    weekDone: weekDone,
    lastWeekDone: lastWeekDone,
    openToday: openToday,
    overdue: overdue,
    todayDone: todayDone,
    todayPlanned: todayDone + openToday,
    habitsToday: habitsDoneOn(today),
    habitsDueToday: habits.where((h) => h.scheduledOn(today)).length,
    weekPlanned: weekPlanned,
    days: days,
    week: week,
    months: months,
    categoryShare: share.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value)),
    openByPriority: byPriority,
    doneDaysThisMonth: monthDays,
    done30: done30,
    planned30: planned30,
    categories: {for (final c in categories) c.id: c},
    focusMinutes: focusMinutes,
  );
}

/// Weekly score 0..100: share of the week's planned tasks done, counting
/// only days up to [today] (later days cannot lower it). Null when nothing
/// was planned yet.
int? weeklyScore(Iterable<DayStat> week, DateTime today) {
  var done = 0, planned = 0;
  for (final d in week) {
    if (d.day.isAfter(today)) continue;
    done += d.done;
    planned += d.planned;
  }
  if (planned == 0) return null;
  return (done * 100 / planned).round().clamp(0, 100);
}

/// A word for a [weeklyScore].
String scoreLabel(int? score) => switch (score) {
  null => 'Fresh start',
  >= 90 => 'Excellent',
  >= 70 => 'Great',
  >= 50 => 'Good',
  >= 25 => 'Getting going',
  _ => 'Room to grow',
};
