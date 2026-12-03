import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/undo_popup.dart';
import '../../domain/reschedule.dart';
import '../../domain/task.dart';
import '../providers/task_providers.dart';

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

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) {
      void close() => Navigator.of(sheet).pop();
      final tomorrow = DateTime(today.year, today.month, today.day + 1);
      final monday = nextWeekday(today, DateTime.monday);
      Widget tile(IconData icon, String label, VoidCallback onTap) => ListTile(
        leading: Icon(icon),
        title: Text(label),
        onTap: () {
          close();
          onTap();
        },
      );
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(sheet).textTheme.titleMedium,
                ),
              ),
              if (!task.isRecurring) ...[
                tile(
                  Icons.today,
                  'Move to today',
                  () => moveTo(today, 'today'),
                ),
                tile(
                  Icons.wb_sunny_outlined,
                  'Move to tomorrow',
                  () => moveTo(tomorrow, 'tomorrow'),
                ),
                tile(
                  Icons.event_repeat,
                  'Move to Monday',
                  () => moveTo(monday, DateFormat.MMMd().format(monday)),
                ),
                tile(Icons.event, 'Pick a date…', () async {
                  final picked = await showDatePicker(
                    context: host,
                    initialDate: today,
                    firstDate: today,
                    lastDate: DateTime(today.year + 5),
                  );
                  if (picked != null) {
                    await moveTo(picked, DateFormat.MMMd().format(picked));
                  }
                }),
              ],
              tile(
                task.isStarred ? Icons.star_border : Icons.star,
                task.isStarred ? 'Remove star' : 'Star it',
                () => repo.setStarred(task.id, !task.isStarred),
              ),
              tile(Icons.delete_outline, 'Delete', () async {
                final sure = await confirmDelete(
                  host,
                  title: 'Delete this task?',
                  message: task.title,
                );
                if (!sure) return;
                await repo.deleteTask(task.id);
                if (!host.mounted) return;
                showUndoPopup(
                  host,
                  message: 'Task deleted',
                  onUndo: () => repo.restoreTask(task.id),
                );
              }),
            ],
          ),
        ),
      );
    },
  );
}
