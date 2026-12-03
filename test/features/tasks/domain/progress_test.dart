import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/tasks/domain/progress.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import '../../../support/task_builders.dart';

void main() {
  setUpAll(tz_data.initializeTimeZones);

  // Wednesday.
  final now = DateTime(2026, 6, 10, 15);
  DateTime day(int d, [int m = 6]) => DateTime(2026, m, d);

  /// Tasks done on each given day (one per day).
  List<dynamic> doneOn(List<DateTime> days) => [
    for (final d in days) oneOff('d${d.month}-${d.day}', due: d, done: true),
  ];

  ProgressStats stats(List<dynamic> tasks) =>
      computeProgress(tasks.cast(), now);

  group('streaks', () {
    test('counts consecutive days ending today', () {
      final s = stats(doneOn([day(8), day(9), day(10)]));
      expect(s.currentStreak, 3);
      expect(s.bestStreak, 3);
    });

    test('today without a completion yet does not break the streak', () {
      final s = stats(doneOn([day(8), day(9)]));
      expect(s.currentStreak, 2);
    });

    test('a missed day breaks it; best streak remembers the longer run', () {
      final s = stats(doneOn([day(1), day(2), day(3), day(9), day(10)]));
      expect(s.currentStreak, 2);
      expect(s.bestStreak, 3);
    });

    test('nothing done: zero', () {
      final s = stats([oneOff('a', due: day(10))]);
      expect(s.currentStreak, 0);
      expect(s.bestStreak, 0);
    });

    test('yesterday and today both empty: zero current, best kept', () {
      final s = stats(doneOn([day(5), day(6)]));
      expect(s.currentStreak, 0);
      expect(s.bestStreak, 2);
    });

    test('works across a month boundary', () {
      final s = stats(doneOn([day(30, 5), day(31, 5), day(1), day(2)]));
      expect(s.bestStreak, 4);
    });
  });

  group('today and week', () {
    test('week is Monday to Sunday with per-day counts', () {
      final s = stats([
        oneOff('mon-done', due: day(8), done: true),
        oneOff('mon-open', due: day(8)),
        oneOff('wed-open', due: day(10)),
        oneOff('fri-open', due: day(12)),
        oneOff('next-week', due: day(15)),
      ]);
      expect(s.week.map((d) => d.day.day), [8, 9, 10, 11, 12, 13, 14]);
      expect(s.week[0].done, 1);
      expect(s.week[0].open, 1);
      expect(s.week[2].open, 1);
      expect(s.week[4].open, 1);
      expect(s.weekDone, 1);
      expect(s.weekPlanned, 4);
      expect(s.weekRate, 0.25);
      expect(s.today.open, 1);
    });

    test('a task done late still counts on its due day', () {
      final s = stats([
        oneOff('a', due: day(8), done: true, completedAt: day(10)),
      ]);
      expect(s.week[0].done, 1);
      expect(s.today.done, 0);
    });

    test('undated task counts on the day it was completed', () {
      final s = stats([
        oneOff('u', done: true, completedAt: DateTime(2026, 6, 10, 9)),
      ]);
      expect(s.today.done, 1);
      expect(s.currentStreak, 1);
    });

    test('skipped occurrences are not planned', () {
      final s = stats([
        daily(
          'r',
          start: DateTime(2026, 6, 8, 12),
          done: {DateTime(2026, 6, 8, 12)},
          skipped: {DateTime(2026, 6, 9, 12)},
        ),
      ]);
      expect(s.week[1].planned, 0);
      expect(s.week[1].skipped, 1);
    });

    test('empty week has no rate', () {
      final s = stats(const []);
      expect(s.weekRate, isNull);
      expect(s.rate30, isNull);
    });
  });

  group('totals', () {
    test('last-30-day rate ignores the future', () {
      final s = stats([
        oneOff('a', due: day(1), done: true),
        oneOff('b', due: day(2)),
        oneOff('future', due: day(20)),
        oneOff('old', due: DateTime(2026, 3, 1), done: true),
      ]);
      expect(s.done30, 1);
      expect(s.planned30, 2);
      expect(s.rate30, 0.5);
      expect(s.completedInWindow, 2);
    });

    test('recurring tasks contribute each occurrence', () {
      final s = stats([
        daily(
          'r',
          start: DateTime(2026, 6, 8, 12),
          done: {DateTime(2026, 6, 8, 12), DateTime(2026, 6, 9, 12)},
        ),
      ]);
      expect(s.completedInWindow, 2);
      expect(s.currentStreak, 2);
    });
  });
}
