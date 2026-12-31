import '../../tasks/domain/calendar.dart';
import '../../tasks/domain/task.dart';

/// Timed, still-open entries after [now], soonest first, looking
/// [lookAheadDays] ahead. Pure: everything derives from the arguments.
List<DayEntry> upcomingEntries(
  List<Task> tasks,
  DateTime now, {
  int lookAheadDays = 30,
  int limit = 6,
}) {
  final start = dateOnly(now);
  final end = DateTime(start.year, start.month, start.day + lookAheadDays);
  final list =
      entriesInRange(tasks, start, end)
          .where(
            (e) =>
                e.status == OccurrenceStatus.open &&
                e.task.hasDueTime &&
                e.at.isAfter(now),
          )
          .toList()
        ..sort((a, b) => a.at.compareTo(b.at));
  return list.take(limit).toList();
}

/// The free time around [now]: from the last timed thing of today (or 6 AM)
/// to the next one (or [endOfDay], minutes after midnight). [next] is null
/// when the day just ends. Null when nothing more comes today. Pure.
({DateTime from, DateTime to, DayEntry? next})? freeWindow(
  List<Task> tasks,
  DateTime now, {
  required int endOfDay,
}) {
  final day = dateOnly(now);
  final timed = [
    for (final e in entriesInRange(
      tasks,
      day,
      DateTime(day.year, day.month, day.day + 1),
    ))
      if (e.task.hasDueTime && e.status != OccurrenceStatus.skipped) e,
  ]..sort((a, b) => a.at.compareTo(b.at));
  final next = timed
      .where((e) => e.status == OccurrenceStatus.open && e.at.isAfter(now))
      .firstOrNull;
  final to =
      next?.at ??
      DateTime(day.year, day.month, day.day, endOfDay ~/ 60, endOfDay % 60);
  if (!to.isAfter(now)) return null;
  final morning = DateTime(day.year, day.month, day.day, 6);
  final from =
      timed.where((e) => !e.at.isAfter(now)).lastOrNull?.at ??
      (now.isBefore(morning) ? day : morning);
  return (from: from, to: to, next: next);
}

/// Days / hours / minutes / seconds left until [target]; zeros once past.
class TimeLeft {
  const TimeLeft(this.days, this.hours, this.minutes, this.seconds);

  factory TimeLeft.between(DateTime now, DateTime target) {
    var s = target.difference(now).inSeconds;
    if (s < 0) s = 0;
    return TimeLeft(s ~/ 86400, (s % 86400) ~/ 3600, (s % 3600) ~/ 60, s % 60);
  }

  final int days;
  final int hours;
  final int minutes;
  final int seconds;

  bool get isZero => days + hours + minutes + seconds == 0;

  /// "2 days 3 h", "1 h 05 min", "12 min", "45 s": for spoken/semantic text.
  String get spoken {
    if (days > 0) return '$days day${days == 1 ? '' : 's'} $hours h';
    if (hours > 0) return '$hours h $minutes min';
    if (minutes > 0) return '$minutes min';
    return '$seconds s';
  }
}
