import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/dashboard/domain/progress_insights.dart';
import 'package:planner/features/goals/domain/goal.dart';
import 'package:planner/features/habits/domain/habit.dart';
import 'package:planner/features/tasks/domain/calendar.dart';
import 'package:planner/features/tasks/domain/progress.dart';

void main() {
  final today = DateTime(2026, 6, 17); // Wednesday

  /// [plan] gives done and open for a day this many days back.
  ProgressStats stats(
    (int, int) Function(int back, DateTime day) plan, {
    int streak = 0,
  }) => ProgressStats(
    today: DayStat(day: today),
    week: const [],
    currentStreak: streak,
    bestStreak: streak,
    completedInWindow: 0,
    done30: 0,
    planned30: 0,
    year: [
      for (var i = 60; i >= 0; i--)
        () {
          final d = DateTime(today.year, today.month, today.day - i);
          final (done, open) = plan(i, d);
          return DayStat(day: d, done: done, open: open);
        }(),
    ],
  );

  List<Insight> run(
    ProgressStats s, {
    int overdue = 0,
    List<GoalStatus> goals = const [],
    List<Habit> habits = const [],
    Map<String, Set<String>> done = const {},
  }) => progressInsights(
    stats: s,
    overdue: overdue,
    goals: goals,
    habits: habits,
    habitDoneDays: done,
    today: today,
  );

  Habit habit(int daysOld) => Habit(
    id: 'h',
    name: 'Reading',
    colorValue: 0,
    weekdays: everyWeekday,
    createdAt: DateTime(2026, 6, 17 - daysOld),
  );

  test('says nothing without data', () {
    expect(run(stats((_, _) => (0, 0))), isEmpty);
  });

  test('too little data stays quiet', () {
    // Four bad days are not a pattern; today never counts.
    final s = stats((b, _) => b <= 4 ? (1, 9) : (0, 0));
    expect(run(s).map((i) => i.kind), isNot(contains(InsightKind.tooMuch)));
    expect(run(stats((b, _) => b == 0 ? (0, 30) : (0, 0))), isEmpty);
  });

  test('planning more than gets done', () {
    final i = run(stats((_, _) => (3, 3))).single;
    expect(i.kind, InsightKind.tooMuch);
    expect(i.title, 'You plan about 6 tasks a day and finish 3');
  });

  test('the hardest weekday, only when clearly worse', () {
    final i = run(
      stats((_, d) => d.weekday == DateTime.monday ? (1, 3) : (4, 0)),
    ).single;
    expect(i.kind, InsightKind.weekday);
    expect(i.title, 'Mondays are your hardest days');
    expect(i.detail, startsWith('25% done'));
    expect(
      run(stats((_, d) => d.weekday == DateTime.monday ? (7, 3) : (8, 2))),
      isEmpty,
    );
  });

  test('a weak habit counts only after two weeks', () {
    final s = stats((_, _) => (2, 0));
    expect(run(s, habits: [habit(5)]), isEmpty);
    expect(
      run(s, habits: [habit(40)]).single.title,
      'Reading: 0% in the last 30 days',
    );
  });

  test('at most three, goals and late tasks first', () {
    final goal = computeGoal(
      goal: const Goal(
        id: 'g',
        title: 'Read',
        month: '2026-06',
        kind: GoalKind.number,
        target: 300,
      ),
      today: today,
    );
    final list = run(
      stats((_, d) => d.weekday == DateTime.monday ? (0, 6) : (3, 3)),
      overdue: 2,
      goals: [goal],
      habits: [habit(40)],
    );
    expect(list.map((i) => i.kind), [
      InsightKind.goal,
      InsightKind.late,
      InsightKind.tooMuch,
    ]);
    expect(list.first.route, '/goals/g');
  });

  test('good news only when nothing is wrong', () {
    final s = stats((_, _) => (2, 0), streak: 12);
    expect(run(s).single.title, 'Your longest streak yet: 12 days');
    expect(run(s, overdue: 1).single.kind, InsightKind.late);
  });
}
