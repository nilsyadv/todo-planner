import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/tasks/domain/calendar.dart';
import 'package:planner/features/tasks/domain/progress.dart';

void main() {
  final today = DateTime(2026, 12, 10); // a Thursday

  ProgressStats stats(List<DayStat> year) => ProgressStats(
    today: DayStat(day: today),
    week: const [],
    currentStreak: 0,
    bestStreak: 0,
    completedInWindow: 0,
    done30: 0,
    planned30: 0,
    year: year,
  );

  test('totals, best day, weekday and month comparison', () {
    final d = overallDetails(
      stats([
        DayStat(day: DateTime(2026, 11, 12), done: 2, open: 0), // Thu, perfect
        DayStat(day: DateTime(2026, 11, 20), done: 1, open: 1), // Fri
        DayStat(day: DateTime(2026, 12, 3), done: 4, open: 0), // Thu, perfect
        DayStat(day: DateTime(2026, 12, 4), done: 0, open: 2), // Fri, none
        DayStat(day: DateTime(2026, 12, 5)), // empty
      ]),
      today,
    );
    expect(d.yearDone, 7);
    expect(d.yearPlanned, 10);
    expect(d.yearRate, closeTo(0.7, 1e-9));
    expect(d.activeDays, 3);
    expect(d.daysInWindow, 5);
    expect(d.perfectDays, 2);
    expect(d.bestDay, DateTime(2026, 12, 3));
    expect(d.bestDayDone, 4);
    expect(d.averagePerActiveDay, closeTo(7 / 3, 1e-9));
    expect(d.busiestWeekday, DateTime.thursday);
    expect(d.doneThisMonth, 4);
    expect(d.doneLastMonth, 3);
  });

  test('no history: nothing to report, no crash', () {
    final d = overallDetails(stats(const []), today);
    expect(d.yearRate, isNull);
    expect(d.bestDay, isNull);
    expect(d.busiestWeekday, isNull);
    expect(d.averagePerActiveDay, isNull);
    expect(d.activeDays, 0);
  });
}
