import 'package:intl/intl.dart';
import 'package:rrule/rrule.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/time/zone_location.dart';

enum RepeatFrequency { daily, weekly, monthly, yearly }

/// User-facing repeat rule. Stored on the task as an RFC 5545 RRULE string.
///
/// Supported subset: FREQ (daily..yearly), INTERVAL, BYDAY (weekly only),
/// and either UNTIL (a date) or COUNT. Anything else parses to null and is
/// treated as "custom, not editable".
class RepeatRule {
  const RepeatRule({
    required this.frequency,
    this.interval = 1,
    this.weekdays = const {},
    this.untilDate,
    this.count,
  }) : assert(interval >= 1),
       assert(count == null || count >= 1),
       assert(untilDate == null || count == null);

  final RepeatFrequency frequency;
  final int interval;

  /// DateTime.monday .. DateTime.sunday. Only used when weekly.
  final Set<int> weekdays;

  /// Last day (inclusive, date only).
  final DateTime? untilDate;
  final int? count;

  bool get isSimple =>
      interval == 1 && weekdays.isEmpty && untilDate == null && count == null;

  RepeatRule copyWith({
    RepeatFrequency? frequency,
    int? interval,
    Set<int>? weekdays,
    DateTime? untilDate,
    int? count,
    bool clearEnd = false,
  }) {
    return RepeatRule(
      frequency: frequency ?? this.frequency,
      interval: interval ?? this.interval,
      weekdays: weekdays ?? this.weekdays,
      untilDate: clearEnd ? null : (untilDate ?? this.untilDate),
      count: clearEnd ? null : (count ?? this.count),
    );
  }

  RecurrenceRule toRecurrenceRule() {
    return RecurrenceRule(
      frequency: switch (frequency) {
        RepeatFrequency.daily => Frequency.daily,
        RepeatFrequency.weekly => Frequency.weekly,
        RepeatFrequency.monthly => Frequency.monthly,
        RepeatFrequency.yearly => Frequency.yearly,
      },
      interval: interval,
      byWeekDays: frequency == RepeatFrequency.weekly
          ? [for (final d in (weekdays.toList()..sort())) ByWeekDayEntry(d)]
          : const [],
      until: untilDate == null
          ? null
          : DateTime.utc(
              untilDate!.year,
              untilDate!.month,
              untilDate!.day,
              23,
              59,
              59,
            ),
      count: count,
    );
  }

  String toRruleString() => toRecurrenceRule().toString();

  /// Null when the string is invalid or uses parts this app cannot edit.
  static RepeatRule? tryParse(String rrule) {
    final RecurrenceRule r;
    try {
      r = RecurrenceRule.fromString(rrule);
    } catch (_) {
      return null;
    }
    final freq = switch (r.frequency) {
      Frequency.daily => RepeatFrequency.daily,
      Frequency.weekly => RepeatFrequency.weekly,
      Frequency.monthly => RepeatFrequency.monthly,
      Frequency.yearly => RepeatFrequency.yearly,
      _ => null,
    };
    if (freq == null) return null;
    if (r.bySeconds.isNotEmpty ||
        r.byMinutes.isNotEmpty ||
        r.byHours.isNotEmpty ||
        r.byMonthDays.isNotEmpty ||
        r.byYearDays.isNotEmpty ||
        r.byWeeks.isNotEmpty ||
        r.byMonths.isNotEmpty ||
        r.bySetPositions.isNotEmpty) {
      return null;
    }
    if (r.byWeekDays.any((e) => e.occurrence != null)) return null;
    if (freq != RepeatFrequency.weekly && r.byWeekDays.isNotEmpty) return null;
    final until = r.until;
    return RepeatRule(
      frequency: freq,
      interval: r.interval ?? 1,
      weekdays: {for (final e in r.byWeekDays) e.day},
      untilDate: until == null
          ? null
          : DateTime(until.year, until.month, until.day),
      count: r.count,
    );
  }

  /// English summary, e.g. "Every 2 weeks on Mon, Wed, until Jun 30, 2026".
  String describe() {
    final unit = switch (frequency) {
      RepeatFrequency.daily => 'day',
      RepeatFrequency.weekly => 'week',
      RepeatFrequency.monthly => 'month',
      RepeatFrequency.yearly => 'year',
    };
    final buf = StringBuffer(
      interval == 1 ? 'Every $unit' : 'Every $interval ${unit}s',
    );
    if (frequency == RepeatFrequency.weekly && weekdays.isNotEmpty) {
      const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final days = (weekdays.toList()..sort()).map((d) => names[d - 1]);
      buf.write(' on ${days.join(', ')}');
    }
    if (untilDate != null) {
      buf.write(', until ${DateFormat.yMMMd().format(untilDate!)}');
    }
    if (count != null) buf.write(', $count times');
    return buf.toString();
  }

  @override
  bool operator ==(Object other) =>
      other is RepeatRule && other.toRruleString() == toRruleString();

  @override
  int get hashCode => toRruleString().hashCode;
}

// ---------------------------------------------------------------- engine
//
// Occurrences are computed on "floating" wall-clock time (the local clock
// reading stored as a UTC DateTime, which is what package:rrule expects) and
// then mapped into the task's IANA zone. That keeps "9:00 every day" at 9:00
// across daylight-saving changes.

DateTime _floating(tz.TZDateTime t) =>
    DateTime.utc(t.year, t.month, t.day, t.hour, t.minute);

tz.TZDateTime _fromFloating(tz.Location loc, DateTime f) =>
    tz.TZDateTime(loc, f.year, f.month, f.day, f.hour, f.minute);

/// Instants of every occurrence of [rrule] that starts at [start], in zone
/// [zoneId]. When [from] is given, earlier occurrences are skipped
/// (inclusive). Lazy: infinite rules are fine as long as callers `take`.
Iterable<tz.TZDateTime> occurrencesOf({
  required String rrule,
  required DateTime start,
  required String zoneId,
  DateTime? from,
}) {
  final loc = zoneLocation(zoneId);
  final rule = RecurrenceRule.fromString(rrule);
  final startFloating = _floating(tz.TZDateTime.from(start, loc));
  var fromFloating = from == null
      ? null
      : _floating(tz.TZDateTime.from(from, loc));
  // package:rrule requires after >= start; an earlier `from` changes nothing.
  if (fromFloating != null && !fromFloating.isAfter(startFloating)) {
    fromFloating = null;
  }
  return rule
      .getInstances(
        start: startFloating,
        after: fromFloating,
        includeAfter: true,
      )
      .map((f) => _fromFloating(loc, f));
}

/// First occurrence on or after the start of today (in [zoneId]) that is not
/// in [handled] (epoch millis of completed or skipped occurrences). Null when
/// a finite series has no occurrence left.
tz.TZDateTime? currentOccurrence({
  required String rrule,
  required DateTime start,
  required String zoneId,
  required Set<int> handled,
  required DateTime now,
}) {
  final loc = zoneLocation(zoneId);
  final n = tz.TZDateTime.from(now, loc);
  final startOfToday = tz.TZDateTime(loc, n.year, n.month, n.day);
  var guard = 0;
  for (final o in occurrencesOf(
    rrule: rrule,
    start: start,
    zoneId: zoneId,
    from: startOfToday,
  )) {
    if (!handled.contains(o.millisecondsSinceEpoch)) return o;
    if (++guard > handled.length + 1) break;
  }
  return null;
}

/// Number of occurrences strictly before [before].
int countOccurrencesBefore({
  required String rrule,
  required DateTime start,
  required String zoneId,
  required DateTime before,
}) {
  var n = 0;
  for (final o in occurrencesOf(rrule: rrule, start: start, zoneId: zoneId)) {
    if (!o.isBefore(before)) break;
    n++;
  }
  return n;
}
