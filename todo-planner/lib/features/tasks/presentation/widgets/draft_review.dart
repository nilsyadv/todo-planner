import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/undo_popup.dart';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../categories/domain/category.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../domain/task.dart';
import '../providers/task_providers.dart';
import '../reminder_permission_helper.dart';
import 'subtask_editor.dart';
import 'task_details_fields.dart';

class _Suggestion {
  _Suggestion(this.draft) : selected = true;

  TaskDraft draft;
  bool selected;
}

/// Suggested tasks to review before they are created: tick or untick each,
/// edit one with the normal task form, then add the selection.
///
/// Used by the AI planner and by templates. Creating the tasks, the one
/// notification-permission prompt and the "Added N tasks" message live here;
/// the screen is closed afterwards.
class DraftReview extends ConsumerStatefulWidget {
  const DraftReview({
    super.key,
    required this.drafts,
    required this.onBack,
    this.summary,
    this.hint = 'Untick what you do not want. Tap the pencil to edit.',
  });

  final List<TaskDraft> drafts;
  final VoidCallback onBack;
  final String? summary;
  final String hint;

  @override
  ConsumerState<DraftReview> createState() => _DraftReviewState();
}

class _DraftReviewState extends ConsumerState<DraftReview> {
  late final List<_Suggestion> _suggestions = [
    for (final d in widget.drafts) _Suggestion(d),
  ];
  bool _adding = false;

  Future<void> _edit(_Suggestion s) async {
    final categories = ref.read(categoriesProvider).value ?? const <Category>[];
    final edited = await showModalBottomSheet<TaskDraft>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          _EditSuggestionSheet(draft: s.draft, categories: categories),
    );
    if (edited != null && mounted) setState(() => s.draft = edited);
  }

  Future<void> _addSelected() async {
    final chosen = _suggestions
        .where((s) => s.selected)
        .map((s) => s.draft)
        .toList();
    if (chosen.isEmpty || _adding) return;
    setState(() => _adding = true);

    final repo = ref.read(taskRepositoryProvider);
    final router = GoRouter.of(context);
    for (final d in chosen) {
      await repo.createTask(d);
    }
    // One permission prompt for the whole batch.
    final withReminder = chosen.where((d) => d.reminderOffsets.isNotEmpty);
    if (withReminder.isNotEmpty) {
      await ensureReminderPermission(ref, withReminder.first);
    }

    // This page closes right away, so the message needs a context that stays:
    // the app's navigator.
    if (!mounted) return;
    final host = Navigator.of(context, rootNavigator: true).context;
    router.pop();
    if (host.mounted) {
      showNoticePopup(
        host,
        'Added ${chosen.length} ${chosen.length == 1 ? 'task' : 'tasks'}.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categories =
        ref.watch(categoriesProvider).value ?? const <Category>[];
    final names = {for (final c in categories) c.id: c.name};
    final count = _suggestions.where((s) => s.selected).length;

    return Column(
      children: [
        // Summary and hint scroll with the tasks: with a large font on a
        // small phone they would otherwise leave no room for the list.
        Expanded(
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  widget.summary ?? 'Suggested tasks',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  widget.hint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final s in _suggestions)
                _SuggestionTile(
                  draft: s.draft,
                  categoryName: names[s.draft.categoryId],
                  selected: s.selected,
                  onSelected: (v) => setState(() => s.selected = v),
                  onEdit: () => _edit(s),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              OutlinedButton(
                onPressed: _adding ? null : widget.onBack,
                child: const Text('Back'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: count == 0 || _adding ? null : _addSelected,
                  child: Text(
                    count == 0
                        ? 'Nothing selected'
                        : 'Add $count ${count == 1 ? 'task' : 'tasks'}',
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({
    required this.draft,
    required this.categoryName,
    required this.selected,
    required this.onSelected,
    required this.onEdit,
  });

  final TaskDraft draft;
  final String? categoryName;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final due = draft.dueAt;
    final lines = <String>[
      if (due != null)
        draft.hasDueTime
            ? '${DateFormat.MMMEd().format(due)}, ${DateFormat.jm().format(due)}'
            : DateFormat.MMMEd().format(due),
      if (draft.repeat != null) draft.repeat!.describe(),
      ?categoryName,
      if (draft.priority != Priority.none) '${draft.priority.name} priority',
      if (draft.subtaskTitles.isNotEmpty)
        '${draft.subtaskTitles.length} checklist '
            '${draft.subtaskTitles.length == 1 ? 'item' : 'items'}',
    ];

    return ListTile(
      leading: Checkbox(
        value: selected,
        onChanged: (v) => onSelected(v ?? false),
      ),
      title: Text(draft.title),
      subtitle: lines.isEmpty
          ? null
          : Text(
              lines.join(' · '),
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
      trailing: IconButton(
        tooltip: 'Edit "${draft.title}"',
        icon: const Icon(Icons.edit_outlined),
        onPressed: onEdit,
      ),
      onTap: () => onSelected(!selected),
    );
  }
}

/// Edits a suggestion with the same fields as the normal task form.
class _EditSuggestionSheet extends StatefulWidget {
  const _EditSuggestionSheet({required this.draft, required this.categories});

  final TaskDraft draft;
  final List<Category> categories;

  @override
  State<_EditSuggestionSheet> createState() => _EditSuggestionSheetState();
}

class _EditSuggestionSheetState extends State<_EditSuggestionSheet> {
  late TaskDraft _draft = widget.draft;
  late final TextEditingController _title = TextEditingController(
    text: widget.draft.title,
  );

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final items = [
      for (var i = 0; i < _draft.subtaskTitles.length; i++)
        SubtaskItem(id: '$i', title: _draft.subtaskTitles[i], isDone: false),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + inset),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _title,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 8),
            TaskDetailsFields(
              draft: _draft,
              categories: widget.categories,
              onChanged: (d) => setState(() => _draft = d),
            ),
            const SizedBox(height: 16),
            SubtaskEditor(
              items: items,
              onAdd: (t) => setState(
                () => _draft = _draft.copyWith(
                  subtaskTitles: [..._draft.subtaskTitles, t],
                ),
              ),
              onDelete: (id) => setState(() {
                final list = [..._draft.subtaskTitles]..removeAt(int.parse(id));
                _draft = _draft.copyWith(subtaskTitles: list);
              }),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _title.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(
                      context,
                      _draft.copyWith(title: _title.text.trim()),
                    ),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}
