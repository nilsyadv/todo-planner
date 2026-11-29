import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/clock_provider.dart';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../categories/presentation/providers/category_providers.dart';
import '../../domain/task.dart';
import '../providers/task_providers.dart';
import '../reminder_permission_helper.dart';
import '../widgets/subtask_editor.dart';
import '../widgets/task_details_fields.dart';

/// Two-step create: (1) title, (2) optional details. Title alone can be saved
/// straight away.
class CreateTaskScreen extends ConsumerStatefulWidget {
  const CreateTaskScreen({super.key, this.initialDate});

  /// Pre-fills the due date (no time), e.g. from the calendar's + button.
  final DateTime? initialDate;

  @override
  ConsumerState<CreateTaskScreen> createState() => _CreateTaskScreenState();
}

class _CreateTaskScreenState extends ConsumerState<CreateTaskScreen> {
  final _title = TextEditingController();
  TaskDraft _draft = const TaskDraft();
  int _step = 0;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // A new task is for today unless a day was picked (or the date is
    // cleared on the details step): the home page lists today's tasks.
    _draft = TaskDraft(dueAt: widget.initialDate ?? ref.read(todayProvider));
  }

  bool get _hasTitle => _title.text.trim().isNotEmpty;

  Future<void> _save() async {
    if (!_hasTitle || _saving) return;
    setState(() => _saving = true);
    final draft = _draft.copyWith(title: _title.text);
    await ref.read(taskRepositoryProvider).createTask(draft);
    await ensureReminderPermission(ref, draft);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step = 0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_step == 0 ? 'New task' : 'Details'),
          leading: _step == 0
              ? null
              : BackButton(onPressed: () => setState(() => _step = 0)),
        ),
        body: SafeArea(child: _step == 0 ? _titleStep() : _detailsStep()),
      ),
    );
  }

  Widget _titleStep() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _title,
            autofocus: true,
            maxLength: 200,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'What needs to be done?',
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _hasTitle && !_saving ? _save : null,
                  child: const Text('Save'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _hasTitle ? () => setState(() => _step = 1) : null,
                  child: const Text('Add details'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _detailsStep() {
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final items = [
      for (var i = 0; i < _draft.subtaskTitles.length; i++)
        SubtaskItem(id: '$i', title: _draft.subtaskTitles[i], isDone: false),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(_title.text.trim(), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        TaskDetailsFields(
          title: _title.text,
          draft: _draft,
          categories: categories,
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
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Save task'),
        ),
      ],
    );
  }
}
