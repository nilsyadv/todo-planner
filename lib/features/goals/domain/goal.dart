/// Monthly goals. Plain Dart: everything comes in as arguments, nothing
/// reads the clock.
library;

import '../../money/domain/money.dart' show monthKey;
import '../../tasks/domain/task.dart';

export '../../money/domain/money.dart' show monthKey;

enum GoalKind {
  /// Finish a list of steps (tasks).
  steps,

  /// Do a habit on a number of days.
  habit,

  /// Add up an amount (pages, km, money).
  number;

  static GoalKind parse(String s) =>
      values.firstWhere((k) => k.name == s, orElse: () => steps);
}

class Goal {
  const Goal({
    required this.id,
    required this.title,
    required this.month,
    required this.kind,
    this.target = 0,
    this.unit = '',
    this.habitId,
  });

  final String id;
  final String title;

  /// yyyy-MM
  final String month;
  final GoalKind kind;

  /// Days or amount to reach; for steps see `Goals.target`.
  final double target;
  final String unit;
  final String? habitId;

  DateTime get monthStart => DateTime.parse('$month-01');
}

class GoalLog {
  const GoalLog({
    required this.id,
    required this.goalId,
    required this.day,
    required this.amount,
  });

  final String id;
  final String goalId;

  /// yyyy-MM-dd
  final String day;
  final double amount;
}

enum GoalPace {
  /// A steps goal without steps.
  empty,

  /// Its month has not started.
  upcoming,
  onTrack,
  behind,
  reached,

  /// The month is over and the target was not reached.
  missed,
}

/// Where a goal stands on one day.
class GoalStatus {
  const GoalStatus({
    required this.goal,
    required this.done,
    required this.total,
    required this.expected,
    required this.pace,
    required this.daysLeft,
    this.steps = const [],
    this.doneToday = false,
    this.weekTarget = 0,
    this.weekDone = 0,
  });

  final Goal goal;
  final double done;
  final double total;

  /// Where an even pace would be by the end of yesterday (whole steps and
  /// days, rounded down).
  final double expected;
  final GoalPace pace;

  /// Days that can still count, today included (a habit already ticked today
  /// does not count today again).
  final int daysLeft;

  /// Steps goals: the tasks, open ones first.
  final List<Task> steps;

  /// Habit goals: ticked today.
  final bool doneToday;

  /// This week's share: what an even spread from Monday to the end of the
  /// month asks for. Fixed for the week, so doing something counts down.
  /// 0 = no share (not running).
  final double weekTarget;
  final double weekDone;

  /// "This week: 1 of 2 steps".
  String? get weekText {
    if (weekTarget <= 0) return null;
    if (weekDone >= weekTarget) return 'This week: done';
    return 'This week: ${goalNumber(weekDone)} of '
            '${goalNumber(weekTarget)} ${_unit(weekTarget)}'
        .trimRight();
  }

  String _unit(double n) => switch (goal.kind) {
    GoalKind.steps => n == 1 ? 'step' : 'steps',
    GoalKind.habit => n == 1 ? 'day' : 'days',
    GoalKind.number => goal.unit,
  };

  double get remaining => done >= total ? 0 : total - done;
  double get ratio => total <= 0 ? 0 : (done / total).clamp(0.0, 1.0);
  double get expectedRatio =>
      total <= 0 ? 0 : (expected / total).clamp(0.0, 1.0);

  /// "12 of 20 days".
  String get amountText {
    return '${goalNumber(done)} of ${goalNumber(total)} ${_unit(total)}'
        .trimRight();
  }

  /// One honest sentence about what it takes from here.
  String get advice {
    final left = goalNumber(remaining);
    final days = '$daysLeft ${daysLeft == 1 ? 'day' : 'days'}';
    switch (pace) {
      case GoalPace.empty:
        return 'Add the first step';
      case GoalPace.upcoming:
        return 'Not started yet';
      case GoalPace.reached:
        return 'Reached. Well done!';
      case GoalPace.missed:
        return '$left short of the target';
      case GoalPace.onTrack || GoalPace.behind:
        break;
    }
    switch (goal.kind) {
      case GoalKind.steps:
        return '$left ${remaining == 1 ? 'step' : 'steps'} left, $days to go';
      case GoalKind.habit:
        if (remaining > daysLeft) {
          return 'At most ${goalNumber(done + daysLeft)} days are still '
              'possible';
        }
        return remaining == daysLeft
            ? 'Every day from now on'
            : '$left more in $days';
      case GoalKind.number:
        final perDay = remaining / (daysLeft < 1 ? 1 : daysLeft);
        final n = perDay >= 10 ? perDay.ceilToDouble() : perDay;
        final unit = goal.unit.isEmpty ? '' : ' ${goal.unit}';
        return 'About ${goalNumber(n)}$unit a day';
    }
  }
}

/// 12, 12.5: at most one decimal, none when whole.
String goalNumber(double v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(1);
}

/// [doneDays] are the days (yyyy-MM-dd) the goal's habit was ticked; [logs]
/// and [tasks] may hold other goals' entries too.
GoalStatus computeGoal({
  required Goal goal,
  required DateTime today,
  List<Task> tasks = const [],
  Set<String> doneDays = const {},
  List<GoalLog> logs = const [],
}) {
  final thisMonth = monthKey(today);
  final start = goal.monthStart;
  final length = DateTime(start.year, start.month + 1, 0).day;
  final key =
      '$thisMonth-${today.day.toString().padLeft(2, '0')}'; // yyyy-MM-dd

  // Monday, or the 1st when the month started this week.
  final monday = DateTime(
    today.year,
    today.month,
    today.day - today.weekday + 1,
  );
  final weekStart = monday.isBefore(start) ? start : monday;
  final weekKey =
      '${monthKey(weekStart)}-${weekStart.day.toString().padLeft(2, '0')}';

  var done = 0.0;
  var before = 0.0; // of it, before this week
  var total = goal.target;
  var steps = const <Task>[];
  var doneToday = false;
  switch (goal.kind) {
    case GoalKind.steps:
      steps =
          [
            for (final t in tasks)
              if (t.goalId == goal.id) t,
          ]..sort((a, b) {
            if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
            return a.createdAt.compareTo(b.createdAt);
          });
      done = steps.where((t) => t.isDone).length.toDouble();
      before = steps
          .where(
            (t) =>
                t.isDone &&
                (t.completedAt?.toLocal().isBefore(weekStart) ?? true),
          )
          .length
          .toDouble();
      if (steps.length > total) total = steps.length.toDouble();
    case GoalKind.habit:
      final days = doneDays.where((d) => d.startsWith(goal.month));
      done = days.length.toDouble();
      before = days.where((d) => d.compareTo(weekKey) < 0).length.toDouble();
      doneToday = doneDays.contains(key);
    case GoalKind.number:
      for (final l in logs) {
        if (l.goalId != goal.id) continue;
        done += l.amount;
        if (l.day.compareTo(weekKey) < 0) before += l.amount;
      }
  }

  final cmp = goal.month.compareTo(thisMonth);
  final gone = cmp < 0 ? length : (cmp > 0 ? 0 : today.day - 1);
  // Steps and days come in whole units: half a step late is not late.
  final even = total * gone / length;
  final expected = goal.kind == GoalKind.number ? even : even.floorToDouble();
  final daysLeft = cmp < 0
      ? 0
      : length - gone - (cmp == 0 && doneToday ? 1 : 0);
  final pace = total <= 0
      ? GoalPace.empty
      : done >= total
      ? GoalPace.reached
      : cmp < 0
      ? GoalPace.missed
      : cmp > 0
      ? GoalPace.upcoming
      : done < expected - 1e-6
      ? GoalPace.behind
      : GoalPace.onTrack;
  var weekTarget = 0.0;
  if (pace == GoalPace.onTrack || pace == GoalPace.behind) {
    final left = length - weekStart.day + 1;
    final inWeek = 7 - (weekStart.weekday - 1);
    final days = inWeek < left ? inWeek : left;
    final share = (total - before) * days / left;
    weekTarget = goal.kind == GoalKind.number && share < 10
        ? (share * 10).ceil() / 10
        : (share - 1e-9).ceilToDouble();
    // More days than the week has cannot be done.
    if (goal.kind == GoalKind.habit && weekTarget > days) {
      weekTarget = days.toDouble();
    }
  }
  return GoalStatus(
    goal: goal,
    done: done,
    total: total,
    expected: expected,
    pace: pace,
    daysLeft: daysLeft,
    steps: steps,
    doneToday: doneToday,
    weekTarget: weekTarget,
    weekDone: done - before,
  );
}

/// Open steps without a day (or with a missed one) spread evenly over what is
/// left of the goal's month. Empty when there is nothing to place. Pure.
Map<Task, DateTime> spreadSteps(GoalStatus status, DateTime today) {
  final start = DateTime(today.year, today.month, today.day);
  final first = status.goal.monthStart.isAfter(start)
      ? status.goal.monthStart
      : start;
  final end = DateTime(
    status.goal.monthStart.year,
    status.goal.monthStart.month + 1,
  );
  if (!first.isBefore(end)) return const {};
  final days = DateTime(end.year, end.month, 0).day - first.day + 1;
  final open = [
    for (final t in status.steps)
      if (!t.isDone &&
          !t.isRecurring &&
          (t.dueAt == null || t.dueAt!.toLocal().isBefore(start)))
        t,
  ];
  return {
    for (final (i, t) in open.indexed)
      t: DateTime(
        first.year,
        first.month,
        first.day + (i + 1) * days ~/ (open.length + 1),
        t.hasDueTime ? t.dueAt!.toLocal().hour : 0,
        t.hasDueTime ? t.dueAt!.toLocal().minute : 0,
      ),
  };
}

/// The steps worth putting on today: one per steps goal, goals that are
/// behind first. A goal that already has a step today is skipped, and so is
/// a step planned for a later day.
List<Task> stepsForToday(
  List<GoalStatus> goals,
  DateTime today, {
  int max = 3,
}) {
  final start = DateTime(today.year, today.month, today.day);
  final end = DateTime(today.year, today.month, today.day + 1);
  final sorted = [
    for (final g in goals)
      if (g.pace == GoalPace.behind) g,
    for (final g in goals)
      if (g.pace == GoalPace.onTrack) g,
  ];
  final out = <Task>[];
  for (final g in sorted) {
    if (out.length == max) break;
    final open = g.steps.where((t) => !t.isDone);
    bool isToday(Task t) =>
        t.dueAt != null && !t.dueAt!.isBefore(start) && t.dueAt!.isBefore(end);
    if (g.steps.any(isToday)) continue;
    final next = open
        .where(
          (t) =>
              !t.isRecurring && (t.dueAt == null || t.dueAt!.isBefore(start)),
        )
        .firstOrNull;
    if (next != null) out.add(next);
  }
  return out;
}

/// Goals of the month before that were missed and are not in [current] yet.
List<GoalStatus> unfinishedGoals(
  List<GoalStatus> previous,
  List<GoalStatus> current,
) {
  String id(Goal g) => '${g.kind.name}|${g.title.trim().toLowerCase()}';
  final have = {for (final c in current) id(c.goal)};
  return [
    for (final p in previous)
      if (p.pace == GoalPace.missed && !have.contains(id(p.goal))) p,
  ];
}

abstract interface class GoalRepository {
  /// Not deleted, oldest first, every month.
  Stream<List<Goal>> watchGoals();
  Stream<List<GoalLog>> watchLogs();

  Future<String> createGoal({
    required String title,
    required String month,
    required GoalKind kind,
    double target = 0,
    String unit = '',
    String? habitId,
  });

  Future<void> updateGoal(
    String id, {
    required String title,
    required double target,
    required String unit,
  });

  /// Soft delete: steps stay as normal tasks. Undo with [restoreGoal].
  Future<void> deleteGoal(String id);
  Future<void> restoreGoal(String id);

  Future<String> addLog(String goalId, String day, double amount);
  Future<void> deleteLog(String id);

  /// Sets the goal of a task (null = none).
  Future<void> linkTask(String taskId, String? goalId);

  /// Starts an unfinished goal again in [month]. Open steps move along; the
  /// old goal keeps its count ("3 of 5 steps").
  Future<String> carryOver(GoalStatus old, String month);
}
