import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/holidays/domain/holiday.dart';
import 'package:planner/features/holidays/presentation/holiday_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../support/fake_holidays.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  icsTests();

  group('parsing', () {
    test('reads the Nager.Date shape and skips bad rows', () {
      final list = parseHolidays([
        {
          'date': '2026-12-25',
          'localName': 'Christmas',
          'name': 'Christmas Day',
        },
        {'date': 'nope', 'name': 'Bad'},
        {'date': '2026-01-26', 'name': ''},
        'junk',
      ]);
      expect(list, hasLength(1));
      expect(list.single.date, DateTime(2026, 12, 25));
      expect(list.single.name, 'Christmas Day');
      expect(parseHolidays({'not': 'a list'}), isEmpty);
    });

    test('json round trip and grouping by day', () {
      final h = Holiday(date: DateTime(2026, 8, 15), name: 'Independence Day');
      expect(Holiday.fromJson(h.toJson())!.name, 'Independence Day');
      expect(holidaysByDay([h])[DateTime(2026, 8, 15)], hasLength(1));
    });
  });

  group('provider', () {
    final h = Holiday(date: DateTime(2026, 12, 25), name: 'Christmas Day');

    test('asks the internet every time it is read fresh', () async {
      final gateway = FakeHolidayGateway(live: [h]);
      for (var i = 0; i < 2; i++) {
        final c = ProviderContainer(
          overrides: [holidayGatewayProvider.overrideWithValue(gateway)],
        );
        expect(await c.read(holidaysProvider(2026).future), [h]);
        c.dispose();
      }
      expect(gateway.fetches, 2);
    });

    test('offline: falls back to the saved copy, never throws', () async {
      final c = ProviderContainer(
        overrides: [
          holidayGatewayProvider.overrideWithValue(
            FakeHolidayGateway(failing: true, saved: [h]),
          ),
        ],
      );
      addTearDown(c.dispose);
      expect(await c.read(holidaysProvider(2026).future), [h]);
    });
  });
}

void icsTests() {
  group('iCalendar feed (India)', () {
    const ics = '''BEGIN:VCALENDAR\r
BEGIN:VEVENT\r
DTSTART;VALUE=DATE:20261108\r
SUMMARY:Diwali\r
DESCRIPTION:Public holiday\r
END:VEVENT\r
BEGIN:VEVENT\r
DTSTART;VALUE=DATE:20261224\r
SUMMARY:Christmas Eve\r
DESCRIPTION:Observance\\nTo hide observances\\, go to Settings\r
END:VEVENT\r
BEGIN:VEVENT\r
DTSTART;VALUE=DATE:20271225\r
SUMMARY:Next year\r
DESCRIPTION:Public holiday\r
END:VEVENT\r
BEGIN:VEVENT\r
DTSTART;VALUE=DATE:20261225\r
SUMMARY:Christmas\r
DESCRIPTION:Public holiday\r
END:VEVENT\r
END:VCALENDAR\r
''';
    test('keeps public holidays of the year only, sorted', () {
      final list = parseHolidayIcs(ics, 2026);
      expect([for (final h in list) h.name], ['Diwali', 'Christmas']);
      expect(list.first.date, DateTime(2026, 11, 8));
    });
  });
}
