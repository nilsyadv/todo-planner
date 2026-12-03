import 'package:timezone/timezone.dart' as tz;

import '../../../core/time/zone_location.dart';
import 'recurrence.dart';
import 'reminder.dart';
import 'task.dart';

class PlannedNotification {
  const PlannedNotification({
    required this.id,
    required this.taskId,
    required this.title,
    required this.body,
    required this.fireAt,
    required this.occurrenceMs,
    required this.recurring,
  });

  /// Stable across runs, so rescheduling the same plan is idempotent.
  final int id;
  final String taskId;
  final String title;
  final String body;
  final tz.TZDateTime fireAt;

  /// Epoch millis of the occurrence this is for (the due time), which
  /// identifies it for repeating tasks.
  final int occurrenceMs;
  final bool recurring;
}

/// Works out which notifications should exist right now.
///
/// - One-off task: one notification per reminder.
/// - Recurring task: the next [occurrencesPerTask] open occurrences.
/// - Date-only tasks fire at [dateOnlyReminderHour]:00 on the due date,
///   minus the offset.
/// - Everything is capped at [maxTotal] soonest notifications (iOS keeps at
///   most 64 pending); the plan is rebuilt on every task change, app start
///   and resume, so later ones get scheduled as earlier ones pass.
List<PlannedNotification> planNotifications({
  required List<Task> tasks,
  required DateTime now,
  required String localZoneId,
  int maxTotal = 50,
  int occurrencesPerTask = 5,
}) {
  final local = zoneLocation(localZoneId);
  final out = <PlannedNotification>[];

  for (final t in tasks) {
    if (t.isDone || t.reminders.isEmpty || t.dueAt == null) continue;

    final occurrences = t.isRecurring
        ? _openOccurrences(t, now, occurrencesPerTask)
        : [tz.TZDateTime.from(t.dueAt!, local)];

    for (final occ in occurrences) {
      for (final r in t.reminders) {
        final fire = _fireTime(t, occ, r.offsetMinutes);
        if (!fire.isAfter(now)) continue;
        out.add(
          PlannedNotification(
            id: stableNotificationId(
              '${t.id}|${r.id}|${occ.millisecondsSinceEpoch}',
            ),
            taskId: t.id,
            title: t.title,
            body: reminderBody(r.offsetMinutes, t.hasDueTime),
            fireAt: tz.TZDateTime.from(fire, local),
            occurrenceMs: occ.millisecondsSinceEpoch,
            recurring: t.isRecurring,
          ),
        );
      }
    }
  }

  out.sort((a, b) {
    final c = a.fireAt.compareTo(b.fireAt);
    return c != 0 ? c : a.id.compareTo(b.id);
  });
  return out.length > maxTotal ? out.sublist(0, maxTotal) : out;
}

/// Open occurrences that still have at least one reminder in the future.
List<tz.TZDateTime> _openOccurrences(Task t, DateTime now, int limit) {
  final zoneId = t.timezone ?? 'UTC';
  final loc = zoneLocation(zoneId);
  final n = tz.TZDateTime.from(now, loc);
  final startOfToday = tz.TZDateTime(loc, n.year, n.month, n.day);
  final latestOffset = t.reminders
      .map((r) => r.offsetMinutes)
      .reduce((a, b) => a < b ? a : b); // smallest offset fires latest

  final result = <tz.TZDateTime>[];
  var guard = 0;
  for (final occ in occurrencesOf(
    rrule: t.rrule!,
    start: t.seriesStart!,
    zoneId: zoneId,
    from: startOfToday,
  )) {
    if (++guard > 400 + t.handledOccurrences.length) break;
    if (t.handledOccurrences.contains(occ.millisecondsSinceEpoch)) continue;
    if (!_fireTime(t, occ, latestOffset).isAfter(now)) continue;
    result.add(occ);
    if (result.length >= limit) break;
  }
  return result;
}

tz.TZDateTime _fireTime(Task t, tz.TZDateTime occ, int offsetMinutes) {
  final base = t.hasDueTime
      ? occ
      : tz.TZDateTime(
          occ.location,
          occ.year,
          occ.month,
          occ.day,
          dateOnlyReminderHour,
        );
  return base.subtract(Duration(minutes: offsetMinutes));
}

String reminderBody(int offsetMinutes, bool hasTime) {
  if (!hasTime) {
    if (offsetMinutes >= 1440) {
      final d = offsetMinutes ~/ 1440;
      return d == 1 ? 'Due tomorrow' : 'Due in $d days';
    }
    return 'Due today';
  }
  if (offsetMinutes == 0) return 'Due now';
  if (offsetMinutes % 1440 == 0) {
    final d = offsetMinutes ~/ 1440;
    return d == 1 ? 'Due in 1 day' : 'Due in $d days';
  }
  if (offsetMinutes % 60 == 0) {
    final h = offsetMinutes ~/ 60;
    return h == 1 ? 'Due in 1 hour' : 'Due in $h hours';
  }
  return 'Due in $offsetMinutes minutes';
}

/// FNV-1a, folded to a positive 31-bit int (Android notification ids are int).
int stableNotificationId(String key) {
  var h = 0x811c9dc5;
  for (final c in key.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return h & 0x7FFFFFFF;
}
