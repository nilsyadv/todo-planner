import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/tasks/domain/calendar.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import '../../../support/task_builders.dart';

void main() {
  setUpAll(tz_data.initializeTimeZones);

  DateTime day(int d) => DateTime(2026, 6, d);
  DateTime noon(int d) => DateTime(2026, 6, d, 12);

  group('entriesInRange', () {
    test('one-off task lands on its due day, range end is exclusive', () {
      final tasks = [
        oneOff('a', due: day(10)),
        oneOff('b', due: day(12)),
        oneOff('c', due: day(13)),
        oneOff('d', due: null),
      ];
      final r = entriesInRange(tasks, day(10), day(13));
      expect(r.map((e) => e.task.id), ['a', 'b']);
      expect(r.first.status, OccurrenceStatus.open);
    });

    test('done one-off is done', () {
      final r = entriesInRange(
        [oneOff('a', due: day(10), done: true)],
        day(1),
        day(30),
      );
      expect(r.single.status, OccurrenceStatus.done);
    });

    test('recurring: every occurrence with its own status', () {
      final t = daily(
        'r',
        start: noon(8),
        done: {noon(9)},
        skipped: {noon(10)},
      );
      final r = entriesInRange([t], day(8), day(13));
      expect(r.map((e) => e.day.day), [8, 9, 10, 11, 12]);
      expect(r.map((e) => e.status), [
        OccurrenceStatus.open,
        OccurrenceStatus.done,
        OccurrenceStatus.skipped,
        OccurrenceStatus.open,
        OccurrenceStatus.open,
      ]);
    });

    test('recurring: nothing before the series starts', () {
      final r = entriesInRange([daily('r', start: noon(10))], day(1), day(12));
      expect(r.map((e) => e.day.day), [10, 11]);
    });

    test('recurring: finite series stops at its end', () {
      final t = daily(
        'r',
        start: noon(10),
        rule: const RepeatRule(frequency: RepeatFrequency.daily, count: 2),
      );
      expect(entriesInRange([t], day(1), day(30)), hasLength(2));
    });

    test('a recurring occurrence is identified by its instant', () {
      final t = daily('r', start: noon(8));
      final e = entriesInRange([t], day(9), day(10)).single;
      expect(ms(e.at), ms(noon(9)));
    });

    test('undated completed task only with the flag', () {
      final t = oneOff('u', done: true, completedAt: noon(10));
      expect(entriesInRange([t], day(1), day(30)), isEmpty);
      final r = entriesInRange(
        [t],
        day(1),
        day(30),
        includeUndatedCompletions: true,
      );
      expect(r.single.day, day(10));
      expect(r.single.status, OccurrenceStatus.done);
    });

    test('sorted: all-day first, then by time, then title', () {
      final r = entriesInRange(
        [
          oneOff('late', due: DateTime(2026, 6, 10, 18), hasTime: true),
          oneOff('early', due: DateTime(2026, 6, 10, 7), hasTime: true),
          oneOff('B', due: day(10)),
          oneOff('a', due: day(10)),
        ],
        day(10),
        day(11),
      );
      expect(r.map((e) => e.task.id), ['a', 'B', 'early', 'late']);
    });
  });

  test('groupByDay', () {
    final g = groupByDay(
      entriesInRange(
        [
          oneOff('a', due: day(10)),
          oneOff('b', due: day(10)),
          oneOff('c', due: day(11)),
        ],
        day(1),
        day(30),
      ),
    );
    expect(g[day(10)], hasLength(2));
    expect(g[day(11)], hasLength(1));
  });

  group('DayStat', () {
    test('skipped does not count as planned', () {
      final t = daily('r', start: noon(8), done: {noon(8)}, skipped: {noon(9)});
      final e = entriesInRange([t], day(8), day(11));
      final s8 = DayStat.of(day(8), e.where((x) => x.day == day(8)));
      final s9 = DayStat.of(day(9), e.where((x) => x.day == day(9)));
      final s10 = DayStat.of(day(10), e.where((x) => x.day == day(10)));
      expect((s8.planned, s8.done, s8.allDone), (1, 1, true));
      expect((s9.planned, s9.skipped, s9.isEmpty), (0, 1, false));
      expect((s10.planned, s10.allDone), (1, false));
    });
  });

  test('startOfWeek is Monday', () {
    expect(startOfWeek(DateTime(2026, 6, 10)), DateTime(2026, 6, 8)); // Wed
    expect(startOfWeek(DateTime(2026, 6, 8)), DateTime(2026, 6, 8)); // Mon
    expect(startOfWeek(DateTime(2026, 6, 14)), DateTime(2026, 6, 8)); // Sun
    expect(startOfWeek(DateTime(2026, 6, 1)), DateTime(2026, 6, 1)); // Mon
  });
}
