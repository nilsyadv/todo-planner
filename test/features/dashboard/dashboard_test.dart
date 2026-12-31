import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/dashboard/domain/dashboard.dart';
import 'package:planner/features/habits/domain/habit.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import '../../support/task_builders.dart';

void main() {
  setUpAll(tz_data.initializeTimeZones);

  // Thursday 18 June 2026, 15:00.
  final now = DateTime(2026, 6, 18, 15);
  final today = DateTime(2026, 6, 18);
  DateTime day(int d) => DateTime(2026, 6, d);

  test('counts today, this week, last week, overdue and 30 days', () {
    final tasks = <Task>[
      oneOff('a', due: day(18), done: true), // today, done
      oneOff('b', due: day(18)), // today, open
      oneOff('c', due: day(16), done: true), // this week (Tue)
      oneOff('d', due: day(15)), // Monday, open = overdue
      oneOff('e', due: day(10), done: true), // last week
      oneOff('f', due: day(11), done: true), // last week
      oneOff('g', due: day(9), done: true), // last week
    ];
    final d = computeDashboard(
      tasks: tasks,
      categories: const [],
      habits: const [],
      habitDoneDays: const {},
      now: now,
    );
    expect(d.today, today);
    expect(d.todayDone, 1);
    expect(d.todayPlanned, 2);
    expect(d.weekDone, 2);
    expect(d.weekPlanned, 4);
    expect(d.lastWeekDone, 3);
    expect(d.overdue, 1);
    expect(d.done30, 5);
    expect(d.planned30, 7);
    expect(d.days, hasLength(14));
    expect(d.days.last.day, today);
    expect(d.days.last.done, 1);
    expect(d.days.last.planned, 2);
    expect(d.week.first.day, day(15), reason: 'Monday first');
    expect(d.doneDaysThisMonth, {18, 16, 10, 11, 9});
    expect(d.months, hasLength(4));
    expect(d.months.last.total, 5);
    expect(d.openByPriority[Priority.none], 2);
  });

  test('habits due and done today', () {
    final h = Habit(
      id: 'h',
      name: 'Walk',
      colorValue: 0xFF000000,
      weekdays: everyWeekday,
      createdAt: DateTime(2026, 1, 1),
    );
    final d = computeDashboard(
      tasks: const [],
      categories: const [],
      habits: [h],
      habitDoneDays: {
        'h': {dayKey(today), dayKey(day(15))},
      },
      now: now,
    );
    expect(d.habitsDueToday, 1);
    expect(d.habitsToday, 1);
    expect(d.week.first.habitsDone, 1);
    expect(d.isEmpty, isTrue, reason: 'no tasks at all');
  });
}
