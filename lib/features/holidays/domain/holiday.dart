/// A public holiday on one calendar day.
class Holiday {
  const Holiday({required this.date, required this.name});

  /// Date only (local midnight).
  final DateTime date;
  final String name;

  Map<String, Object?> toJson() => {
    'date':
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}',
    'name': name,
  };

  /// Reads `{date: 'yyyy-MM-dd', name | localName}`; null if malformed.
  static Holiday? fromJson(Object? json) {
    if (json is! Map) return null;
    final raw = json['date'];
    final name = json['name'] ?? json['localName'];
    if (raw is! String || name is! String || name.trim().isEmpty) return null;
    final p = raw.split('-');
    if (p.length != 3) return null;
    final y = int.tryParse(p[0]),
        m = int.tryParse(p[1]),
        d = int.tryParse(p[2]);
    if (y == null || m == null || d == null) return null;
    return Holiday(date: DateTime(y, m, d), name: name.trim());
  }
}

/// Parses a list, skipping bad rows; newest data wins no matter the order.
List<Holiday> parseHolidays(Object? json) {
  if (json is! List) return const [];
  return [for (final row in json) ?Holiday.fromJson(row)];
}

/// Holidays grouped by their (date-only) day.
Map<DateTime, List<Holiday>> holidaysByDay(Iterable<Holiday> all) {
  final map = <DateTime, List<Holiday>>{};
  for (final h in all) {
    (map[h.date] ??= []).add(h);
  }
  return map;
}

/// Public holidays from an iCalendar feed (Google's public holiday calendars):
/// all-day events whose description starts with "Public holiday" (the feed
/// also lists "Observance" days, which are not days off). Only [year].
List<Holiday> parseHolidayIcs(String ics, int year) {
  // Unfold continuation lines (a line starting with a space continues).
  final text = ics.replaceAll('\r\n', '\n').replaceAll(RegExp(r'\n[ \t]'), '');
  final out = <Holiday>[];
  for (final block in text.split('BEGIN:VEVENT').skip(1)) {
    final end = block.indexOf('END:VEVENT');
    final body = end < 0 ? block : block.substring(0, end);
    String? field(String name) {
      final m = RegExp(
        '^$name[^:\\n]*:(.*)\$',
        multiLine: true,
      ).firstMatch(body);
      return m?.group(1)?.trim();
    }

    final start = field('DTSTART');
    final name = field('SUMMARY');
    final desc = field('DESCRIPTION') ?? '';
    if (start == null || name == null || name.isEmpty) continue;
    if (!desc.startsWith('Public holiday')) continue;
    final m = RegExp(r'^(\d{4})(\d{2})(\d{2})').firstMatch(start);
    if (m == null) continue;
    final y = int.parse(m.group(1)!);
    if (y != year) continue;
    out.add(
      Holiday(
        date: DateTime(y, int.parse(m.group(2)!), int.parse(m.group(3)!)),
        name: name.replaceAll(r'\,', ',').replaceAll(r'\;', ';'),
      ),
    );
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}
