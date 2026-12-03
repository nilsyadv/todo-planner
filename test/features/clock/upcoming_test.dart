import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/clock/domain/upcoming.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import '../../support/task_builders.dart';

void main() {
  setUpAll(tz_data.initializeTimeZones);
  final now = DateTime(2026, 6, 1, 12);

  test('soonest timed open task after now, soonest first', () {
    final tasks = [
      oneOff('late', due: DateTime(2026, 6, 2, 9), hasTime: true),
      oneOff('soon', due: DateTime(2026, 6, 1, 18), hasTime: true),
      oneOff('past', due: DateTime(2026, 6, 1, 8), hasTime: true),
      oneOff('done', due: DateTime(2026, 6, 1, 15), hasTime: true, done: true),
      oneOff('untimed', due: DateTime(2026, 6, 1)),
    ];
    final ids = upcomingEntries(tasks, now).map((e) => e.task.id).toList();
    expect(ids, ['soon', 'late']);
  });

  test('a repeating task contributes its next occurrence', () {
    final t = daily('daily', start: DateTime(2026, 5, 1, 7));
    final e = upcomingEntries([t], now).first;
    expect(e.at, DateTime(2026, 6, 2, 7));
  });

  test('time left splits into d/h/m/s and clamps at zero', () {
    final l = TimeLeft.between(now, DateTime(2026, 6, 2, 14, 5, 9));
    expect((l.days, l.hours, l.minutes, l.seconds), (1, 2, 5, 9));
    expect(l.spoken, '1 day 2 h');
    expect(TimeLeft.between(now, DateTime(2026, 6, 1, 11)).isZero, isTrue);
    expect(
      TimeLeft.between(now, DateTime(2026, 6, 1, 12, 20)).spoken,
      '20 min',
    );
  });
}
