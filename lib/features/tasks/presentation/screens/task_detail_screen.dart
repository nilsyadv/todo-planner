import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../goals/presentation/goal_widgets.dart';
import '../../../../core/widgets/popup.dart';
import '../../../../core/widgets/undo_popup.dart';

import 'package:intl/intl.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../../../categories/presentation/providers/category_providers.dart';
import '../../../attachments/presentation/task_attachments_card.dart';
import '../../../focus/presentation/task_focus_card.dart';
import '../../domain/task.dart';
import '../providers/task_providers.dart';
import '../reminder_permission_helper.dart';
import '../widgets/subtask_editor.dart';
import '../widgets/task_details_fields.dart';
import '../widgets/task_tile.dart' show formatDue;

class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({
    super.key,
    required this.taskId,
    this.embedded = false,
    this.onClosed,
  });

  final String taskId;

  /// Shown inside the tablet pane: no back button, and "close" calls
  /// [onClosed] instead of leaving the page.
  final bool embedded;
  final VoidCallback? onClosed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = ref.watch(taskProvider(taskId));
    return task.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Something went wrong: $e')),
      ),
      data: (t) => t == null
          ? (embedded
                ? const TaskDetailPlaceholder()
                : Scaffold(
                    appBar: AppBar(),
                    body: const Center(child: Text('Task not found')),
                  ))
          : _TaskEditor(
              key: ValueKey(t.id),
              task: t,
              embedded: embedded,
              onClosed: onClosed,
            ),
    );
  }
}

enum _EditScope { following, all }

/// Holds the edit draft. Scalar fields save on "Save"; checklist changes
/// are written immediately.
class _TaskEditor extends ConsumerStatefulWidget {
  const _TaskEditor({
    super.key,
    required this.task,
    this.embedded = false,
    this.onClosed,
  });

  final Task task;
  final bool embedded;
  final VoidCallback? onClosed;

  @override
  ConsumerState<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends ConsumerState<_TaskEditor> {
  late final TextEditingController _title = TextEditingController(
    text: widget.task.title,
  );
  late TaskDraft _draft = TaskDraft.fromTask(widget.task);
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _saving) return;
    final task = widget.task;
    final draft = _draft.copyWith(title: _title.text);

    var scope = _EditScope.all;
    if (task.isRecurring && !task.isDone && task.dueAt != null) {
      final choice = await showPopup<_EditScope>(
        context,
        builder: (popup) => Popup(
          title: 'Edit repeating task',
          subtitle: 'Which ones should change?',
          children: [
            PopupRow(
              icon: CupertinoIcons.arrow_right,
              title: 'This and following',
              subtitle: 'From this one on',
              onTap: () => Navigator.pop(popup, _EditScope.following),
            ),
            PopupRow(
              icon: CupertinoIcons.repeat,
              title: 'All of them',
              subtitle: 'Every time it repeats',
              onTap: () => Navigator.pop(popup, _EditScope.all),
            ),
          ],
        ),
      );
      if (choice == null) return;
      scope = choice;
    }

    setState(() => _saving = true);
    final repo = ref.read(taskRepositoryProvider);
    if (scope == _EditScope.following) {
      await repo.updateFromOccurrence(task.id, task.dueAt!, draft);
    } else {
      await repo.updateTask(task.id, draft);
    }
    await ensureReminderPermission(ref, draft);
    if (mounted) _close();
  }

  Future<void> _occurrenceAction({required bool complete}) async {
    final task = widget.task;
    final occ = task.dueAt;
    if (occ == null) return;
    final repo = ref.read(taskRepositoryProvider);
    if (complete) {
      await repo.completeOccurrence(task.id, occ);
    } else {
      await repo.skipOccurrence(task.id, occ);
    }
    if (!mounted) return;
    showUndoPopup(
      context,
      message:
          '${complete ? 'Done' : 'Skipped'}: ${DateFormat.MMMd().format(occ)}',
      onUndo: () => repo.clearOccurrence(task.id, occ),
    );
  }

  Future<void> _delete() async {
    final repo = ref.read(taskRepositoryProvider);
    // The page is about to close: keep a context that outlives it.
    final overlay = Navigator.of(context, rootNavigator: true).context;
    final id = widget.task.id;
    await repo.deleteTask(id);
    if (!mounted) return;
    _close();
    if (overlay.mounted) {
      showUndoPopup(
        overlay,
        message: 'Task deleted',
        onUndo: () => repo.restoreTask(id),
      );
    }
  }

  /// Leaves the editor: the page closes, or the tablet pane empties.
  void _close() {
    if (widget.embedded) {
      widget.onClosed?.call();
    } else {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(taskRepositoryProvider);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final task = widget.task;
    final items = [
      for (final s in task.subtasks)
        SubtaskItem(id: s.id, title: s.title, isDone: s.isDone),
    ];

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: const Text('Edit task'),
        actions: [
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: _delete,
          ),
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (task.isRecurring)
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.isDone
                            ? 'Series finished'
                            : 'Next: ${formatDue(task)}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      if (!task.isDone) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              icon: const Icon(Icons.check),
                              label: const Text('Complete'),
                              onPressed: () =>
                                  _occurrenceAction(complete: true),
                            ),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.skip_next),
                              label: const Text('Skip'),
                              onPressed: () =>
                                  _occurrenceAction(complete: false),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('Completed'),
                value: task.isDone,
                onChanged: (v) => repo.setDone(task.id, v ?? false),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _title,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 8),
            TaskDetailsFields(
              draft: _draft,
              categories: categories,
              onChanged: (d) => setState(() => _draft = d),
            ),
            GoalPicker(
              draft: _draft,
              onChanged: (d) => setState(() => _draft = d),
            ),
            const SizedBox(height: 16),
            SubtaskEditor(
              items: items,
              onAdd: (t) => repo.addSubtask(task.id, t),
              onDelete: repo.deleteSubtask,
              onToggle: repo.setSubtaskDone,
            ),
            const SizedBox(height: 16),
            TaskFocusCard(taskId: task.id),
            const SizedBox(height: 12),
            TaskAttachmentsCard(taskId: task.id),
          ],
        ),
      ),
    );
  }
}

/// The empty right-hand pane on a tablet.
class TaskDetailPlaceholder extends StatelessWidget {
  const TaskDetailPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.touch_app_outlined,
              size: 56,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text('Select a task', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Its details open here.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
