import 'dart:convert';

import 'package:intl/intl.dart';

import '../../tasks/domain/calendar.dart';
import '../../tasks/domain/task.dart';

/// Max items written for the widget. The native side shows the first few and
/// a "+N more" line, so this only needs to be a little larger.
const widgetMaxItems = 20;

class WidgetTaskItem {
  const WidgetTaskItem({
    required this.id,
    required this.title,
    required this.time,
    required this.done,
    required this.recurring,
    required this.occurrenceMs,
  });

  final String id;
  final String title;

  /// "9:00 AM", or empty for all-day tasks.
  final String time;
  final bool done;
  final bool recurring;

  /// Epoch millis of this occurrence (identifies it for repeating tasks).
  final int occurrenceMs;

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'time': time,
    'done': done,
    'rec': recurring,
    'occ': occurrenceMs,
  };
}

/// What the native widget renders. Plain data only: the widget has no logic
/// beyond layout and building tap URIs.
class TodayWidgetPayload {
  const TodayWidgetPayload({
    required this.date,
    required this.label,
    required this.total,
    required this.done,
    required this.items,
  });

  /// yyyy-MM-dd. The widget compares it with its own clock and shows a
  /// "tap to refresh" state when the day has changed since the last push.
  final String date;

  /// "Wed, Jun 10".
  final String label;

  /// Planned today (skipped not counted).
  final int total;
  final int done;
  final List<WidgetTaskItem> items;

  String toJsonString() => jsonEncode({
    'date': date,
    'label': label,
    'total': total,
    'done': done,
    'items': [for (final i in items) i.toJson()],
  });
}

/// Today's tasks for the widget: open ones first (all-day, then by time),
/// completed ones last. Skipped occurrences are left out.
TodayWidgetPayload buildTodayWidgetPayload(
  List<Task> tasks,
  DateTime now, {
  int maxItems = widgetMaxItems,
}) {
  final today = dateOnly(now);
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  final entries = entriesInRange(
    tasks,
    today,
    tomorrow,
  ).where((e) => e.status != OccurrenceStatus.skipped).toList();

  // entriesInRange already orders by time; keep that and move done last.
  final open = entries.where((e) => e.status == OccurrenceStatus.open);
  final done = entries.where((e) => e.status == OccurrenceStatus.done);
  final ordered = [...open, ...done];

  return TodayWidgetPayload(
    date: DateFormat('yyyy-MM-dd').format(today),
    label: DateFormat('EEE, MMM d').format(today),
    total: ordered.length,
    done: done.length,
    items: [
      for (final e in ordered.take(maxItems))
        WidgetTaskItem(
          id: e.task.id,
          title: e.task.title,
          time: e.task.hasDueTime ? DateFormat.jm().format(e.at) : '',
          done: e.status == OccurrenceStatus.done,
          recurring: e.task.isRecurring,
          occurrenceMs: e.at.millisecondsSinceEpoch,
        ),
    ],
  );
}
