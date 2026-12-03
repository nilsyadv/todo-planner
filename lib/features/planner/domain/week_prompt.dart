import 'package:intl/intl.dart';

import '../../tasks/domain/task.dart';

/// The text for "Plan my week": the open tasks (titles and due days) and a
/// clear ask. Shown in the goal field first, so the person sees exactly what
/// will be sent and can edit it. Pure; never longer than [maxLength].
String buildWeekPlanPrompt(
  List<Task> tasks,
  DateTime today, {
  int maxLength = 1900,
}) {
  final open =
      [
        for (final t in tasks)
          if (!t.isDone) t,
      ]..sort((a, b) {
        final x = a.dueAt;
        final y = b.dueAt;
        if (x == null && y == null) return 0;
        if (x == null) return 1;
        if (y == null) return -1;
        return x.compareTo(y);
      });

  final day = DateFormat('EEE d MMM');
  final head =
      'Plan my week starting ${day.format(today)}. Spread the work over the '
      'next 7 days, no more than about 5 tasks a day, keep evenings free, '
      'and add the steps that are missing.';
  if (open.isEmpty) return head;

  final b = StringBuffer(head)..write('\nMy open tasks:');
  for (final t in open) {
    final due = t.dueAt;
    final line =
        '\n- ${t.title.trim()}${due == null ? '' : ' (due ${day.format(due.toLocal())})'}';
    if (b.length + line.length > maxLength - 30) {
      b.write('\n- ...and more');
      break;
    }
    b.write(line);
  }
  return b.toString();
}
