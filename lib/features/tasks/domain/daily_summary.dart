import 'calendar.dart';
import 'task.dart';

/// One morning or evening summary notification, planned for a given moment.
class SummaryNotification {
  const SummaryNotification({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
  });

  final int id;

  /// Local time it should appear.
  final DateTime at;
  final String title;
  final String body;
}

/// Summary ids live in their own range, so reminder syncs can leave them alone
/// (and the other way round).
const summaryIdBase = 1900000000;
const summaryIdCount = 100;

bool isSummaryId(int id) =>
    id >= summaryIdBase && id < summaryIdBase + summaryIdCount;

/// `9:00 AM` with a plain space.
String _clock(DateTime d) {
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h12:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

String _plural(int n, String one, String many) =>
    n == 1 ? '1 $one' : '$n $many';

/// The summaries to schedule for the next [days] days. Pure.
///
/// - Morning: "Today: 4 tasks. First: Team sync at 9:00 AM." Only on days
///   that have something planned.
/// - Evening, today: "2 tasks left today. Open the app to move them." when
///   something is still open. Later days: a generic nudge on days that have
///   tasks (what will be left is not known yet).
///
/// Only moments after [now] are returned. Because the plan is rebuilt on
/// every task change and app start, the numbers stay current.
List<SummaryNotification> planDailySummaries({
  required List<Task> tasks,
  required DateTime now,
  required bool morning,
  required int morningMinutes,
  required bool evening,
  required int eveningMinutes,
  int days = 7,
}) {
  if (!morning && !evening) return const [];
  final today = dateOnly(now);
  final out = <SummaryNotification>[];

  for (var i = 0; i < days; i++) {
    final day = DateTime(today.year, today.month, today.day + i);
    final next = DateTime(day.year, day.month, day.day + 1);
    final entries = [
      for (final e in entriesInRange(tasks, day, next))
        if (e.status != OccurrenceStatus.skipped) e,
    ];
    final open = [
      for (final e in entries)
        if (e.status == OccurrenceStatus.open) e,
    ]..sort((a, b) => a.at.compareTo(b.at));

    if (morning) {
      final at = DateTime(
        day.year,
        day.month,
        day.day,
        morningMinutes ~/ 60,
        morningMinutes % 60,
      );
      if (at.isAfter(now) && open.isNotEmpty) {
        final timed = open.where((e) => e.isTimed).toList();
        final first = timed.isNotEmpty ? timed.first : open.first;
        final firstText = first.isTimed
            ? '${first.task.title} at ${_clock(first.at)}'
            : first.task.title;
        out.add(
          SummaryNotification(
            id: summaryIdBase + i * 2,
            at: at,
            title: 'Good morning',
            body:
                'Today: ${_plural(open.length, 'task', 'tasks')}. '
                'First: $firstText.',
          ),
        );
      }
    }

    if (evening) {
      final at = DateTime(
        day.year,
        day.month,
        day.day,
        eveningMinutes ~/ 60,
        eveningMinutes % 60,
      );
      if (at.isAfter(now)) {
        if (i == 0) {
          if (open.isNotEmpty) {
            out.add(
              SummaryNotification(
                id: summaryIdBase + 1,
                at: at,
                title: 'Evening check-in',
                body:
                    '${_plural(open.length, 'task', 'tasks')} left today. '
                    'Finish them or move them to tomorrow.',
              ),
            );
          }
        } else if (entries.isNotEmpty) {
          out.add(
            SummaryNotification(
              id: summaryIdBase + i * 2 + 1,
              at: at,
              title: 'Evening check-in',
              body: 'How did today go? Tick off what you finished.',
            ),
          );
        }
      }
    }
  }
  return out;
}
