import 'package:intl/intl.dart';

import 'recurrence.dart';
import 'task.dart';

/// What [parseQuickAdd] found in a line like
/// "Call mum tomorrow at 6pm !high" or "Gym every monday 7am".
class QuickAddResult {
  const QuickAddResult({
    required this.title,
    this.dueAt,
    this.hasTime = false,
    this.repeat,
    this.priority,
    this.found = const [],
  });

  /// The text without the words that were understood (never empty).
  final String title;
  final DateTime? dueAt;
  final bool hasTime;
  final RepeatRule? repeat;
  final Priority? priority;

  /// What was understood, as short labels for chips: "Tomorrow", "6:00 PM".
  final List<String> found;

  bool get isEmpty => found.isEmpty;
}

const _months = {
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'apr': 4,
  'may': 5,
  'jun': 6,
  'jul': 7,
  'aug': 8,
  'sep': 9,
  'sept': 9,
  'oct': 10,
  'nov': 11,
  'dec': 12,
};

const _weekdays = {
  'mon': DateTime.monday,
  'tue': DateTime.tuesday,
  'tues': DateTime.tuesday,
  'wed': DateTime.wednesday,
  'thu': DateTime.thursday,
  'thur': DateTime.thursday,
  'thurs': DateTime.thursday,
  'fri': DateTime.friday,
  'sat': DateTime.saturday,
  'sun': DateTime.sunday,
};

int? _weekday(String word) {
  final w = word.toLowerCase();
  // monday -> mon, tuesday -> tue ...
  final key = w.length > 3 && !_weekdays.containsKey(w) ? w.substring(0, 3) : w;
  if (!_weekdays.containsKey(key)) return null;
  // Reject look-alikes: "month", "sunny", "monkey".
  const full = {
    'mon',
    'monday',
    'tue',
    'tues',
    'tuesday',
    'wed',
    'wednesday',
    'thu',
    'thur',
    'thurs',
    'thursday',
    'fri',
    'friday',
    'sat',
    'saturday',
    'sun',
    'sunday',
  };
  return full.contains(w) ? _weekdays[key] : null;
}

const _wd =
    r'(?:mon(?:day)?|tue(?:s(?:day)?)?|wed(?:nesday)?|thu(?:r(?:s(?:day)?)?)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)';
const _mo =
    r'(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)';

class _Span {
  _Span(this.start, this.end);
  final int start;
  final int end;
  bool overlaps(_Span o) => start < o.end && o.start < end;
}

/// Reads dates, times, repeats and priority out of a typed task line. Pure:
/// [now] is passed in. English only. Understands, for example: today,
/// tonight, tomorrow, "day after tomorrow", monday / next friday, "in 3 days",
/// "in 2 hours", "dec 5", "5th march", "at 6pm", "18:30", noon, "every day",
/// "every monday", "every 2 weeks", weekly, "!high".
QuickAddResult parseQuickAdd(String text, DateTime now) {
  final spans = <_Span>[];
  final found = <String>[];

  /// The first match of [pattern] that does not overlap what is taken.
  RegExpMatch? take(RegExp pattern) {
    for (final m in pattern.allMatches(text)) {
      final s = _Span(m.start, m.end);
      if (spans.any(s.overlaps)) continue;
      spans.add(s);
      return m;
    }
    return null;
  }

  RegExp re(String p) => RegExp(p, caseSensitive: false);
  final today = DateTime(now.year, now.month, now.day);
  DateTime? day;
  int? minutes; // minutes after midnight
  DateTime? exact; // "in 2 hours": a moment, not a day + time
  RepeatRule? repeat;
  Priority? priority;

  // ---- priority
  final pr = take(re(r'(?<!\S)!(high|medium|med|low)\b'));
  if (pr != null) {
    priority = switch (pr.group(1)!.toLowerCase()) {
      'high' => Priority.high,
      'low' => Priority.low,
      _ => Priority.medium,
    };
    found.add(
      '${toBeginningOfSentenceCase(pr.group(1)!.toLowerCase() == 'med' ? 'medium' : pr.group(1)!.toLowerCase())} priority',
    );
  }

  // ---- repeat
  final everyN = take(re(r'\bevery\s+(\d{1,2})\s+(day|week|month|year)s?\b'));
  if (everyN != null) {
    final n = int.parse(everyN.group(1)!).clamp(1, 99);
    final f = switch (everyN.group(2)!.toLowerCase()) {
      'day' => RepeatFrequency.daily,
      'week' => RepeatFrequency.weekly,
      'month' => RepeatFrequency.monthly,
      _ => RepeatFrequency.yearly,
    };
    repeat = RepeatRule(frequency: f, interval: n);
    found.add('Every $n ${everyN.group(2)!.toLowerCase()}s');
  }
  final every = repeat != null
      ? null
      : take(
          re(
            r'\bevery\s+(?:other\s+)?(day|week|month|year|weekday|' +
                _wd +
                r')\b|\b(daily|weekly|monthly|yearly)\b',
          ),
        );
  if (every != null) {
    final word = (every.group(1) ?? every.group(2))!.toLowerCase();
    final other = every.group(0)!.toLowerCase().contains('other');
    final interval = other ? 2 : 1;
    switch (word) {
      case 'day' || 'daily':
        repeat = RepeatRule(
          frequency: RepeatFrequency.daily,
          interval: interval,
        );
        found.add(other ? 'Every other day' : 'Every day');
      case 'week' || 'weekly':
        repeat = RepeatRule(
          frequency: RepeatFrequency.weekly,
          interval: interval,
        );
        found.add(other ? 'Every other week' : 'Every week');
      case 'month' || 'monthly':
        repeat = RepeatRule(
          frequency: RepeatFrequency.monthly,
          interval: interval,
        );
        found.add('Every month');
      case 'year' || 'yearly':
        repeat = RepeatRule(
          frequency: RepeatFrequency.yearly,
          interval: interval,
        );
        found.add('Every year');
      case 'weekday':
        repeat = const RepeatRule(
          frequency: RepeatFrequency.weekly,
          weekdays: {1, 2, 3, 4, 5},
        );
        found.add('Every weekday');
      default:
        final wd = _weekday(word);
        if (wd != null) {
          repeat = RepeatRule(
            frequency: RepeatFrequency.weekly,
            interval: interval,
            weekdays: {wd},
          );
          found.add(
            'Every ${DateFormat.EEEE().format(DateTime(2026, 11, 22 + wd))}',
          );
          day = nextWeekdayFrom(today, wd, includeToday: true);
        }
    }
  }

  // ---- "in 2 hours", "in 3 days"
  final rel = take(
    re(
      r'\bin\s+(\d{1,3})\s+(minutes?|mins?|hours?|hrs?|days?|weeks?|months?)\b',
    ),
  );
  if (rel != null) {
    final n = int.parse(rel.group(1)!);
    final unit = rel.group(2)!.toLowerCase();
    if (unit.startsWith('min')) {
      exact = now.add(Duration(minutes: n));
      found.add('In $n min');
    } else if (unit.startsWith('h')) {
      exact = now.add(Duration(hours: n));
      found.add('In $n h');
    } else if (unit.startsWith('d')) {
      day = DateTime(today.year, today.month, today.day + n);
      found.add(n == 1 ? 'Tomorrow' : 'In $n days');
    } else if (unit.startsWith('w')) {
      day = DateTime(today.year, today.month, today.day + 7 * n);
      found.add('In $n ${n == 1 ? 'week' : 'weeks'}');
    } else {
      day = DateTime(today.year, today.month + n, today.day);
      found.add('In $n ${n == 1 ? 'month' : 'months'}');
    }
  }

  // ---- time of day
  final ampm = take(re(r'\b(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b'));
  if (ampm != null) {
    var h = int.parse(ampm.group(1)!);
    final m = int.parse(ampm.group(2) ?? '0');
    if (h >= 1 && h <= 12 && m < 60) {
      final pm = ampm.group(3)!.toLowerCase() == 'pm';
      if (h == 12) h = 0;
      minutes = (pm ? h + 12 : h) * 60 + m;
    } else {
      spans.removeLast();
    }
  }
  if (minutes == null) {
    final h24 = take(re(r'\b(?:at\s+)?([01]?\d|2[0-3]):([0-5]\d)\b'));
    if (h24 != null) {
      minutes = int.parse(h24.group(1)!) * 60 + int.parse(h24.group(2)!);
    }
  }
  if (minutes == null) {
    final word = take(re(r'\b(?:at\s+)?(noon|midnight)\b'));
    if (word != null) {
      minutes = word.group(1)!.toLowerCase() == 'noon' ? 12 * 60 : 0;
    }
  }

  // ---- days
  if (day == null && exact == null) {
    final dayAfter = take(re(r'\bday\s+after\s+tomorrow\b'));
    if (dayAfter != null) {
      day = DateTime(today.year, today.month, today.day + 2);
      found.add('In 2 days');
    }
  }
  if (day == null && exact == null) {
    final w = take(re(r'\b(today|tonight|tomorrow|tmrw|tmr)\b'));
    if (w != null) {
      final word = w.group(1)!.toLowerCase();
      if (word == 'today' || word == 'tonight') {
        day = today;
        found.add(word == 'tonight' ? 'Tonight' : 'Today');
        if (word == 'tonight') minutes ??= 20 * 60;
      } else {
        day = DateTime(today.year, today.month, today.day + 1);
        found.add('Tomorrow');
      }
    }
  }
  if (day == null && exact == null) {
    final nextWeek = take(re(r'\bnext\s+week\b'));
    if (nextWeek != null) {
      day = nextWeekdayFrom(today, DateTime.monday);
      found.add('Next week');
    }
  }
  if (day == null && exact == null) {
    final md = take(
      re(r'\b(?:on\s+)?(' + _mo + r')\.?\s+(\d{1,2})(?:st|nd|rd|th)?\b'),
    );
    final dm =
        md ??
        take(re(r'\b(?:on\s+)?(\d{1,2})(?:st|nd|rd|th)?\s+(' + _mo + r')\b'));
    if (dm != null) {
      final monthWord = (md != null ? dm.group(1)! : dm.group(2)!)
          .toLowerCase();
      final dayNum = int.parse(md != null ? dm.group(2)! : dm.group(1)!);
      final month =
          _months[monthWord.substring(0, monthWord.startsWith('sept') ? 4 : 3)];
      if (month != null && dayNum >= 1 && dayNum <= 31) {
        var d = DateTime(today.year, month, dayNum);
        if (d.month != month) {
          spans.removeLast(); // 31 feb: not a date
        } else {
          if (d.isBefore(today)) d = DateTime(today.year + 1, month, dayNum);
          day = d;
          found.add(DateFormat.MMMd().format(d));
        }
      } else {
        spans.removeLast();
      }
    }
  }
  if (day == null && exact == null) {
    final wd = take(re(r'\b(?:(on|this|next)\s+)?(' + _wd + r')\b'));
    if (wd != null) {
      final n = _weekday(wd.group(2)!);
      if (n == null) {
        spans.removeLast();
      } else {
        final next = (wd.group(1) ?? '').toLowerCase() == 'next';
        var d = nextWeekdayFrom(today, n, includeToday: !next);
        // "next friday" is the one in next week, not later this week.
        if (next && _monday(d) == _monday(today)) {
          d = DateTime(d.year, d.month, d.day + 7);
        }
        day = d;
        found.add(DateFormat.EEEE().format(day));
      }
    }
  }

  // ---- combine
  DateTime? due;
  var hasTime = false;
  if (exact != null) {
    due = DateTime(
      exact.year,
      exact.month,
      exact.day,
      exact.hour,
      exact.minute,
    );
    hasTime = true;
  } else if (day != null || minutes != null) {
    var d = day;
    if (d == null) {
      // A time alone: today, or tomorrow when it has passed.
      final at = DateTime(
        today.year,
        today.month,
        today.day,
        minutes! ~/ 60,
        minutes % 60,
      );
      d = at.isAfter(now)
          ? today
          : DateTime(today.year, today.month, today.day + 1);
    }
    due = minutes == null
        ? d
        : DateTime(d.year, d.month, d.day, minutes ~/ 60, minutes % 60);
    hasTime = minutes != null;
  }
  if (minutes != null) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    found.add(_clock(h, m));
  }
  if (exact != null) {
    // Replace the "In 2 h" label with the clock time it means.
    found.add(_clock(exact.hour, exact.minute));
  }

  // A repeat needs a start; with only "every monday" it starts on that day.
  if (repeat != null && due == null) {
    due = today;
  }

  // ---- title: the text without the understood words
  spans.sort((a, b) => a.start.compareTo(b.start));
  final b = StringBuffer();
  var at = 0;
  for (final s in spans) {
    b.write(text.substring(at, s.start));
    b.write(' ');
    at = s.end;
  }
  b.write(text.substring(at));
  var title = b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  // Words left hanging by what was removed: "Call mum on", "Pay rent by".
  title = title
      .replaceAll(
        RegExp(r'^(?:on|at|by|for|due|every|in)\s+', caseSensitive: false),
        '',
      )
      .replaceAll(
        RegExp(r'\s+(?:on|at|by|for|due|every|in|from)$', caseSensitive: false),
        '',
      )
      .replaceAll(RegExp(r'[,;:\-–]+$'), '')
      .trim();
  if (title.isEmpty) {
    // Everything was a date word ("tomorrow"): keep what was typed.
    return QuickAddResult(title: text.trim());
  }
  return QuickAddResult(
    title: title,
    dueAt: due,
    hasTime: hasTime,
    repeat: repeat,
    priority: priority,
    found: found,
  );
}

/// `6:00 PM`, with a plain space (locale formats may use a narrow one).
String _clock(int h, int m) {
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
}

/// Monday of the week containing [d].
DateTime _monday(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));

/// The next [weekday] on or after [from] ([includeToday]) or strictly after.
DateTime nextWeekdayFrom(
  DateTime from,
  int weekday, {
  bool includeToday = false,
}) {
  final start = DateTime(from.year, from.month, from.day);
  var ahead = (weekday - start.weekday) % 7;
  if (ahead == 0 && !includeToday) ahead = 7;
  return DateTime(start.year, start.month, start.day + ahead);
}
