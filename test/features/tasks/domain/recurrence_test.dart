import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tz_data.initializeTimeZones);

  group('RepeatRule', () {
    test('round-trips through RRULE string', () {
      final rules = [
        const RepeatRule(frequency: RepeatFrequency.daily),
        const RepeatRule(
          frequency: RepeatFrequency.weekly,
          interval: 2,
          weekdays: {DateTime.monday, DateTime.wednesday},
        ),
        const RepeatRule(frequency: RepeatFrequency.monthly, count: 6),
        RepeatRule(
          frequency: RepeatFrequency.yearly,
          untilDate: DateTime(2030, 5, 20),
        ),
      ];
      for (final r in rules) {
        final parsed = RepeatRule.tryParse(r.toRruleString());
        expect(parsed, equals(r), reason: r.toRruleString());
        expect(parsed!.weekdays, r.weekdays);
        expect(parsed.untilDate, r.untilDate);
        expect(parsed.count, r.count);
      }
    });

    test('unsupported or invalid rules parse to null', () {
      expect(RepeatRule.tryParse('RRULE:FREQ=MONTHLY;BYMONTHDAY=15'), isNull);
      expect(RepeatRule.tryParse('RRULE:FREQ=HOURLY'), isNull);
      expect(RepeatRule.tryParse('RRULE:FREQ=MONTHLY;BYDAY=1MO'), isNull);
      expect(RepeatRule.tryParse('not a rule'), isNull);
    });

    test('isSimple only for plain frequency', () {
      expect(const RepeatRule(frequency: RepeatFrequency.daily).isSimple, true);
      expect(
        const RepeatRule(
          frequency: RepeatFrequency.daily,
          interval: 2,
        ).isSimple,
        false,
      );
      expect(
        const RepeatRule(frequency: RepeatFrequency.daily, count: 3).isSimple,
        false,
      );
    });

    test('describe', () {
      expect(
        const RepeatRule(frequency: RepeatFrequency.daily).describe(),
        'Every day',
      );
      expect(
        const RepeatRule(
          frequency: RepeatFrequency.weekly,
          interval: 2,
          weekdays: {DateTime.wednesday, DateTime.monday},
        ).describe(),
        'Every 2 weeks on Mon, Wed',
      );
      expect(
        const RepeatRule(
          frequency: RepeatFrequency.monthly,
          count: 3,
        ).describe(),
        'Every month, 3 times',
      );
      expect(
        RepeatRule(
          frequency: RepeatFrequency.yearly,
          untilDate: DateTime(2030, 5, 20),
        ).describe(),
        'Every year, until May 20, 2030',
      );
    });
  });

  group('occurrencesOf', () {
    List<tz.TZDateTime> take(
      RepeatRule rule,
      DateTime start,
      String zone,
      int n, {
      DateTime? from,
    }) => occurrencesOf(
      rrule: rule.toRruleString(),
      start: start,
      zoneId: zone,
      from: from,
    ).take(n).toList();

    test('daily', () {
      final r = take(
        const RepeatRule(frequency: RepeatFrequency.daily),
        DateTime.utc(2026, 6, 10, 9),
        'UTC',
        3,
      );
      expect(r.map((e) => e.day), [10, 11, 12]);
      expect(r.every((e) => e.hour == 9), isTrue);
    });

    test('weekly on Mon and Wed, every 2 weeks', () {
      // 2026-06-08 is a Monday.
      final r = take(
        const RepeatRule(
          frequency: RepeatFrequency.weekly,
          interval: 2,
          weekdays: {DateTime.monday, DateTime.wednesday},
        ),
        DateTime.utc(2026, 6, 8, 9),
        'UTC',
        4,
      );
      expect(r.map((e) => '${e.month}-${e.day}'), [
        '6-8',
        '6-10',
        '6-22',
        '6-24',
      ]);
    });

    test('weekly without weekdays uses the start date weekday', () {
      final r = take(
        const RepeatRule(frequency: RepeatFrequency.weekly),
        DateTime.utc(2026, 6, 10, 9), // Wednesday
        'UTC',
        3,
      );
      expect(r.map((e) => e.weekday), everyElement(DateTime.wednesday));
      expect(r.map((e) => e.day), [10, 17, 24]);
    });

    test('monthly on the 31st skips months without a 31st (RFC 5545)', () {
      final r = take(
        const RepeatRule(frequency: RepeatFrequency.monthly),
        DateTime.utc(2026, 1, 31, 9),
        'UTC',
        3,
      );
      expect(r.map((e) => e.month), [1, 3, 5]);
    });

    test('count and until limits; until is inclusive', () {
      final byCount = occurrencesOf(
        rrule: const RepeatRule(
          frequency: RepeatFrequency.daily,
          count: 3,
        ).toRruleString(),
        start: DateTime.utc(2026, 6, 10, 9),
        zoneId: 'UTC',
      ).toList();
      expect(byCount, hasLength(3));

      final byUntil = occurrencesOf(
        rrule: RepeatRule(
          frequency: RepeatFrequency.daily,
          untilDate: DateTime(2026, 6, 12),
        ).toRruleString(),
        start: DateTime.utc(2026, 6, 10, 9),
        zoneId: 'UTC',
      ).toList();
      expect(byUntil.map((e) => e.day), [10, 11, 12]);
    });

    test('from skips earlier occurrences (inclusive)', () {
      final r = take(
        const RepeatRule(frequency: RepeatFrequency.daily),
        DateTime.utc(2026, 6, 1, 9),
        'UTC',
        2,
        from: DateTime.utc(2026, 6, 10, 9),
      );
      expect(r.map((e) => e.day), [10, 11]);
    });

    test('keeps wall-clock time across a daylight-saving change', () {
      // US clocks went forward on 2026-03-08.
      final start = tz.TZDateTime(
        tz.getLocation('America/New_York'),
        2026,
        3,
        6,
        9,
      );
      final r = take(
        const RepeatRule(frequency: RepeatFrequency.daily),
        start,
        'America/New_York',
        4,
      );
      expect(r.map((e) => e.hour), [9, 9, 9, 9]);
      // 9:00 EST = 14:00 UTC, 9:00 EDT = 13:00 UTC.
      expect(r.map((e) => e.toUtc().hour), [14, 14, 13, 13]);
    });

    test('the same series lands on different instants per zone', () {
      final ny = take(
        const RepeatRule(frequency: RepeatFrequency.daily),
        tz.TZDateTime(tz.getLocation('America/New_York'), 2026, 6, 10, 9),
        'America/New_York',
        1,
      ).first;
      final tokyo = take(
        const RepeatRule(frequency: RepeatFrequency.daily),
        tz.TZDateTime(tz.getLocation('Asia/Tokyo'), 2026, 6, 10, 9),
        'Asia/Tokyo',
        1,
      ).first;
      expect(ny.isAtSameMomentAs(tokyo), isFalse);
      expect(ny.hour, 9);
      expect(tokyo.hour, 9);
    });
  });

  group('currentOccurrence', () {
    final start = DateTime.utc(2026, 6, 10, 9);
    final rrule = const RepeatRule(frequency: RepeatFrequency.daily)
        .toRruleString();

    tz.TZDateTime? cur(Set<int> handled, DateTime now, {String? rule}) =>
        currentOccurrence(
          rrule: rule ?? rrule,
          start: start,
          zoneId: 'UTC',
          handled: handled,
          now: now,
        );

    int ms(int day) => DateTime.utc(2026, 6, day, 9).millisecondsSinceEpoch;

    test('start in the future: the first occurrence', () {
      expect(cur({}, DateTime.utc(2026, 6, 1))!.day, 10);
    });

    test('skips handled occurrences', () {
      expect(cur({ms(10), ms(11)}, DateTime.utc(2026, 6, 10, 8))!.day, 12);
    });

    test('an occurrence earlier today still counts (shows as overdue)', () {
      expect(cur({}, DateTime.utc(2026, 6, 12, 20))!.day, 12);
    });

    test('missed past occurrences do not pile up', () {
      expect(cur({}, DateTime.utc(2026, 6, 20, 8))!.day, 20);
    });

    test('finite series with nothing left returns null', () {
      final finite = const RepeatRule(
        frequency: RepeatFrequency.daily,
        count: 2,
      ).toRruleString();
      expect(
        cur({ms(10), ms(11)}, DateTime.utc(2026, 6, 10), rule: finite),
        isNull,
      );
      expect(
        cur({}, DateTime.utc(2026, 7, 1), rule: finite),
        isNull,
        reason: 'series ended in the past',
      );
    });
  });

  test('countOccurrencesBefore', () {
    final n = countOccurrencesBefore(
      rrule: const RepeatRule(frequency: RepeatFrequency.daily).toRruleString(),
      start: DateTime.utc(2026, 6, 10, 9),
      zoneId: 'UTC',
      before: DateTime.utc(2026, 6, 13, 9),
    );
    expect(n, 3);
  });
}
