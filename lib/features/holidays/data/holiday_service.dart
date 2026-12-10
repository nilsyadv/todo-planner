import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/holiday.dart';

/// Where holidays come from. A seam so tests never touch the network.
abstract class HolidayGateway {
  /// Public holidays of [year] in [country] (ISO 3166 alpha-2). Throws when
  /// offline or the country is unknown.
  Future<List<Holiday>> fetch(int year, String country);

  /// The last good answer, if any (shown when offline).
  Future<List<Holiday>> cached(int year, String country);
}

/// date.nager.at: free public-holiday data, no key. Only the year and the
/// country code are sent: nothing about the user or their tasks.
class NagerHolidayGateway implements HolidayGateway {
  NagerHolidayGateway({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  String _key(int year, String country) => 'holidays.$country.$year';

  /// Countries date.nager.at does not cover (India answers 204 with nothing):
  /// Google's public holiday calendar, a plain iCalendar file, no key.
  static const _googleCalendars = {'IN': 'en.indian'};

  @override
  Future<List<Holiday>> fetch(int year, String country) async {
    var list = <Holiday>[];
    Object? nagerError;
    try {
      final response = await _client
          .get(
            Uri.https('date.nager.at', '/api/v3/PublicHolidays/$year/$country'),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        list = parseHolidays(jsonDecode(utf8.decode(response.bodyBytes)));
      } else if (response.statusCode != 204 && response.statusCode != 404) {
        nagerError = http.ClientException(
          'Holidays: HTTP ${response.statusCode}',
        );
      }
    } catch (e) {
      nagerError = e;
    }
    final google = _googleCalendars[country];
    if (list.isEmpty && google != null) {
      final response = await _client
          .get(
            Uri.parse(
              'https://calendar.google.com/calendar/ical/'
              '${google.replaceAll('.', '.')}%23holiday%40group.v.calendar.google.com'
              '/public/basic.ics',
            ),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        throw http.ClientException('Holidays: HTTP ${response.statusCode}');
      }
      list = parseHolidayIcs(utf8.decode(response.bodyBytes), year);
    } else if (list.isEmpty && nagerError != null) {
      throw nagerError;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key(year, country),
        jsonEncode([for (final h in list) h.toJson()]),
      );
    } catch (_) {
      // No cache is fine.
    }
    return list;
  }

  @override
  Future<List<Holiday>> cached(int year, String country) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(year, country));
      return raw == null ? const [] : parseHolidays(jsonDecode(raw));
    } catch (_) {
      return const [];
    }
  }
}
