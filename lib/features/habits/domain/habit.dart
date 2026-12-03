/// A habit: something to do on chosen weekdays. Plain Dart, no database types.
class Habit {
  const Habit({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.weekdays,
    required this.createdAt,
  });

  final String id;
  final String name;
  final int colorValue;

  /// Bit 0 = Monday ... bit 6 = Sunday.
  final int weekdays;
  final DateTime createdAt;

  /// Whether the habit counts on [day] (its weekday is ticked).
  bool scheduledOn(DateTime day) => weekdays & (1 << (day.weekday - 1)) != 0;
}

const everyWeekday = 127;

/// `2026-11-27`: how a day is stored and compared.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Streaks and rate for one habit.
class HabitStats {
  const HabitStats({
    required this.current,
    required this.best,
    required this.rate30,
    required this.doneToday,
  });

  /// Days in a row done, counting back from today. Rest days do not break it,
  /// and today not being done yet does not break it either.
  final int current;
  final int best;

  /// 0..1: done / scheduled over the last 30 days (since the habit existed).
  final double rate30;
  final bool doneToday;
}

/// Pure: [done] is the set of [dayKey]s the habit was ticked, [today] the
/// local date. Nothing reads the clock.
HabitStats computeHabitStats(Habit habit, Set<String> done, DateTime today) {
  final now = _dateOnly(today);
  final created = _dateOnly(habit.createdAt);

  var start = created.isBefore(now) ? created : now;
  for (final k in done) {
    final d = DateTime.tryParse(k);
    if (d != null && d.isBefore(start)) start = _dateOnly(d);
  }

  var run = 0;
  var best = 0;
  for (
    var d = start;
    !d.isAfter(now);
    d = DateTime(d.year, d.month, d.day + 1)
  ) {
    final isDone = done.contains(dayKey(d));
    if (isDone) {
      run++;
      if (run > best) best = run;
    } else if (habit.scheduledOn(d) && d != now) {
      run = 0; // a missed day; today still has time
    }
  }

  var scheduled = 0;
  var hit = 0;
  for (var i = 0; i < 30; i++) {
    final d = DateTime(now.year, now.month, now.day - i);
    if (d.isBefore(created)) break;
    if (!habit.scheduledOn(d)) continue;
    scheduled++;
    if (done.contains(dayKey(d))) hit++;
  }

  return HabitStats(
    current: run,
    best: best,
    rate30: scheduled == 0 ? 0 : hit / scheduled,
    doneToday: done.contains(dayKey(now)),
  );
}

abstract interface class HabitRepository {
  /// Not deleted, in the order they were made.
  Stream<List<Habit>> watchHabits();

  /// habit id -> days it was done.
  Stream<Map<String, Set<String>>> watchDoneDays();

  Future<String> createHabit({
    required String name,
    required int colorValue,
    int weekdays = everyWeekday,
  });

  Future<void> updateHabit(
    String id, {
    required String name,
    required int colorValue,
    required int weekdays,
  });

  /// Marks or unmarks one day.
  Future<void> setDone(String habitId, String day, bool done);

  /// Soft delete (undo with [restoreHabit]).
  Future<void> deleteHabit(String id);
  Future<void> restoreHabit(String id);
}
