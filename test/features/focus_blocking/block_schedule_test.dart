import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/focus_blocking/domain/block_schedule.dart';

void main() {
  // Weekdays 9:00-17:00.
  const work = BlockSchedule(
    id: 'w',
    days: BlockSchedule.weekdays,
    startMinutes: 9 * 60,
    endMinutes: 17 * 60,
  );
  // Fri 27 Nov 2026 is a Friday.
  DateTime fri(int h, [int m = 0]) => DateTime(2026, 11, 27, h, m);
  DateTime sat(int h, [int m = 0]) => DateTime(2026, 11, 28, h, m);

  group('same-day window', () {
    test('active inside, not at the edges outside', () {
      expect(work.isActiveAt(fri(9)), isTrue, reason: 'start is inclusive');
      expect(work.isActiveAt(fri(12)), isTrue);
      expect(work.isActiveAt(fri(16, 59)), isTrue);
      expect(work.isActiveAt(fri(17)), isFalse, reason: 'end is exclusive');
      expect(work.isActiveAt(fri(8, 59)), isFalse);
    });

    test('not on days that are not ticked', () {
      expect(work.isActiveAt(sat(12)), isFalse);
    });

    test('the window ends today at the end time', () {
      expect(work.endOfWindowAt(fri(10)), fri(17));
      expect(work.endOfWindowAt(fri(18)), isNull);
    });
  });

  group('overnight window', () {
    // Nights that start Sun, Mon, Tue, Wed or Thu: 22:00 to 06:00.
    const night = BlockSchedule(
      id: 'n',
      days: (1 << 6) | 0x0F,
      startMinutes: 22 * 60,
      endMinutes: 6 * 60,
    );

    test('overnight is detected', () {
      expect(night.overnight, isTrue);
      expect(work.overnight, isFalse);
    });

    test('evening belongs to the day it starts, morning to the day before', () {
      // Thu 26 Nov 23:00: Thursday starts a night.
      expect(night.isActiveAt(DateTime(2026, 11, 26, 23)), isTrue);
      // Fri 27 Nov 05:00: still Thursday's night.
      expect(night.isActiveAt(fri(5)), isTrue);
      // Fri 23:00: Friday does not start a night; Sat 05:00 is not covered.
      expect(night.isActiveAt(fri(23)), isFalse);
      expect(night.isActiveAt(sat(5)), isFalse);
    });

    test('a window that started yesterday still runs this morning', () {
      const s = BlockSchedule(
        id: 'n',
        days: 1 << 4, // starts on Friday
        startMinutes: 22 * 60,
        endMinutes: 6 * 60,
      );
      expect(s.isActiveAt(fri(23)), isTrue, reason: 'Friday evening');
      expect(s.isActiveAt(sat(5)), isTrue, reason: 'Saturday early morning');
      expect(s.isActiveAt(sat(6)), isFalse);
      expect(
        s.isActiveAt(fri(5)),
        isFalse,
        reason: 'Friday early morning belongs to Thursday night',
      );
      expect(s.endOfWindowAt(fri(23)), sat(6));
      expect(s.endOfWindowAt(sat(5)), sat(6));
    });

    test('Monday morning continues Sunday night', () {
      const s = BlockSchedule(
        id: 'n',
        days: 1 << 6, // Sunday
        startMinutes: 22 * 60,
        endMinutes: 6 * 60,
      );
      expect(s.isActiveAt(DateTime(2026, 11, 30, 5)), isTrue);
      expect(s.isActiveAt(DateTime(2026, 11, 29, 23)), isTrue);
    });
  });

  test('disabled, no days, or zero length never block', () {
    expect(work.copyWith(enabled: false).isActiveAt(fri(10)), isFalse);
    expect(work.copyWith(days: 0).isActiveAt(fri(10)), isFalse);
    expect(
      work.copyWith(startMinutes: 600, endMinutes: 600).isActiveAt(fri(10)),
      isFalse,
    );
  });

  test('blockingUntil takes the latest end of the active windows', () {
    final evening = work.copyWith(startMinutes: 16 * 60, endMinutes: 20 * 60);
    expect(blockingUntil([work, evening], fri(16, 30)), fri(20));
    expect(blockingUntil([work], fri(18)), isNull);
    expect(blockingUntil(const [], fri(10)), isNull);
  });

  test('json round trip; bad data is skipped', () {
    final text = encodeSchedules([work, work.copyWith(enabled: false)]);
    final back = decodeSchedules(text);
    expect(back, hasLength(2));
    expect(back.first.days, BlockSchedule.weekdays);
    expect(back.last.enabled, isFalse);
    expect(decodeSchedules('not json'), isEmpty);
    expect(decodeSchedules(null), isEmpty);
    expect(
      decodeSchedules('[{"id":"x","days":1,"start":5000,"end":1}, 3]'),
      isEmpty,
    );
  });

  test('days are described in words', () {
    expect(describeDays(BlockSchedule.everyDay), 'Every day');
    expect(describeDays(BlockSchedule.weekdays), 'Weekdays');
    expect(describeDays(BlockSchedule.weekend), 'Weekends');
    expect(describeDays(0x15), 'Mon, Wed, Fri');
    expect(describeDays(0), 'No days');
  });
}
