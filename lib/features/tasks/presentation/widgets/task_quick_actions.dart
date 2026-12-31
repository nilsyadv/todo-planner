import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../../../core/widgets/date_time_popup.dart';
import '../../../../core/widgets/popup.dart';
import '../../../../core/widgets/undo_popup.dart';
import '../../domain/reschedule.dart';
import '../../domain/task.dart';
import '../providers/task_providers.dart';

/// Moves [task] to [dueAt] and offers undo. [timed] = the time of day was
/// chosen too; like picking a time by hand, that adds a reminder at that time
/// when the task has none.
Future<void> rescheduleTask(
  BuildContext context,
  WidgetRef ref,
  Task task,
  DateTime dueAt, {
  bool timed = false,
}) async {
  final repo = ref.read(taskRepositoryProvider);
  final host = Navigator.of(context, rootNavigator: true).context;
  final before = TaskDraft.fromTask(task);
  if (task.dueAt?.toLocal() == dueAt && (!timed || task.hasDueTime)) return;
  await repo.updateTask(
    task.id,
    before.copyWith(
      dueAt: dueAt,
      hasDueTime: timed ? true : null,
      reminderOffsets: timed && before.reminderOffsets.isEmpty
          ? const [0]
          : null,
    ),
  );
  if (!host.mounted) return;
  final day = DateFormat.MMMEd().format(dueAt);
  await showUndoPopup(
    host,
    message: timed
        ? 'Planned for $day, ${DateFormat('h:mm a').format(dueAt)}'
        : 'Planned for $day',
    onUndo: () => repo.updateTask(task.id, before),
  );
}

/// Long press on a task: move it to another day, tick it, star it or delete
/// it, without opening the editor.
Future<void> showTaskQuickActions(
  BuildContext context,
  WidgetRef ref,
  Task task,
) {
  final repo = ref.read(taskRepositoryProvider);
  final today = ref.read(todayProvider);
  final host = Navigator.of(context, rootNavigator: true).context;

  Future<void> moveTo(DateTime day, String label) async {
    final before = TaskDraft.fromTask(task);
    await repo.updateTask(
      task.id,
      before.copyWith(dueAt: moveToDay(task, day)),
    );
    if (!host.mounted) return;
    showUndoPopup(
      host,
      message: 'Moved to $label',
      onUndo: () => repo.updateTask(task.id, before),
    );
  }

  return showPopup<void>(
    context,
    builder: (popup) {
      final tomorrow = DateTime(today.year, today.month, today.day + 1);
      final monday = nextWeekday(today, DateTime.monday);
      final due = task.dueAt?.toLocal();
      Widget row(
        IconData icon,
        String label,
        VoidCallback onTap, {
        String? note,
        bool danger = false,
      }) => PopupRow(
        icon: icon,
        title: label,
        subtitle: note,
        danger: danger,
        onTap: () {
          Navigator.of(popup).pop();
          onTap();
        },
      );
      return Popup(
        title: task.title,
        subtitle: due == null
            ? 'No date'
            : task.hasDueTime
            ? '${DateFormat.MMMEd().format(due)}, '
                  '${DateFormat('h:mm a').format(due)}'
            : DateFormat.MMMEd().format(due),
        children: [
          if (!task.isRecurring) ...[
            row(
              CupertinoIcons.calendar_today,
              'Move to today',
              () => moveTo(today, 'today'),
            ),
            row(
              CupertinoIcons.sun_max,
              'Move to tomorrow',
              note: DateFormat.EEEE().format(tomorrow),
              () => moveTo(tomorrow, 'tomorrow'),
            ),
            row(
              CupertinoIcons.forward_end,
              'Move to Monday',
              note: DateFormat.MMMMd().format(monday),
              () => moveTo(monday, DateFormat.MMMd().format(monday)),
            ),
            row(CupertinoIcons.calendar, 'Pick a date', () async {
              final picked = await pickDate(
                host,
                initial: today,
                first: today,
                last: DateTime(today.year + 5),
              );
              if (picked != null) {
                await moveTo(picked, DateFormat.MMMd().format(picked));
              }
            }),
          ],
          row(
            task.isStarred ? CupertinoIcons.star_slash : CupertinoIcons.star,
            task.isStarred ? 'Remove star' : 'Star it',
            () => repo.setStarred(task.id, !task.isStarred),
          ),
          const Divider(height: 13),
          row(CupertinoIcons.trash, 'Delete', danger: true, () async {
            await repo.deleteTask(task.id);
            if (!host.mounted) return;
            showUndoPopup(
              host,
              message: 'Task deleted',
              onUndo: () => repo.restoreTask(task.id),
            );
          }),
        ],
      );
    },
  );
}
