import 'package:intl/intl.dart';

import '../../tasks/domain/task.dart';

/// One printable row per task. Pure: no files, no clock.
class ExportRow {
  const ExportRow({
    required this.title,
    required this.category,
    required this.due,
    required this.priority,
    required this.status,
    required this.repeats,
    required this.subtasks,
    required this.notes,
  });

  final String title;
  final String category;
  final String due;
  final String priority;
  final String status;
  final String repeats;
  final String subtasks;
  final String notes;

  static const headers = [
    'Title',
    'Category',
    'Due',
    'Priority',
    'Status',
    'Repeats',
    'Subtasks done',
    'Notes',
  ];

  List<String> get cells => [
    title,
    category,
    due,
    priority,
    status,
    repeats,
    subtasks,
    notes,
  ];
}

/// Rows for [tasks], oldest due date first (undated last).
List<ExportRow> exportRows(
  List<Task> tasks,
  Map<String, String> categoryNames, {
  required DateTime now,
}) {
  final sorted = [...tasks]
    ..sort((a, b) {
      final x = a.dueAt;
      final y = b.dueAt;
      if (x == null && y == null) return a.title.compareTo(b.title);
      if (x == null) return 1;
      if (y == null) return -1;
      return x.compareTo(y);
    });
  final date = DateFormat('yyyy-MM-dd');
  final time = DateFormat('yyyy-MM-dd HH:mm');
  return [
    for (final t in sorted)
      ExportRow(
        title: t.title,
        category: categoryNames[t.categoryId] ?? '',
        due: t.dueAt == null
            ? ''
            : (t.hasDueTime ? time : date).format(t.dueAt!.toLocal()),
        priority: switch (t.priority) {
          Priority.none => '',
          Priority.low => 'Low',
          Priority.medium => 'Medium',
          Priority.high => 'High',
        },
        status: t.isDone
            ? 'Done'
            : t.isOverdue(now)
            ? 'Overdue'
            : 'Open',
        repeats: t.isRecurring ? (t.repeat?.describe() ?? 'Repeats') : '',
        subtasks: t.subtasks.isEmpty
            ? ''
            : '${t.doneSubtaskCount}/${t.subtasks.length}',
        notes: t.notes ?? '',
      ),
  ];
}

/// CSV (RFC 4180): quotes around fields with commas, quotes or line breaks.
/// A leading `= + - @` is prefixed with a quote so a spreadsheet never runs a
/// task title as a formula.
String buildTasksCsv(List<ExportRow> rows) {
  String field(String v) {
    var s = v;
    if (s.isNotEmpty && '=+-@'.contains(s[0])) s = "'$s";
    if (s.contains(RegExp(r'[",\r\n]'))) s = '"${s.replaceAll('"', '""')}"';
    return s;
  }

  final lines = <String>[
    ExportRow.headers.join(','),
    for (final r in rows) r.cells.map(field).join(','),
  ];
  // BOM so Excel opens the UTF-8 file correctly.
  return '﻿${lines.join('\r\n')}\r\n';
}
