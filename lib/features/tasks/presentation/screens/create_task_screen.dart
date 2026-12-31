import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/clock_provider.dart';

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../categories/presentation/providers/category_providers.dart';
import '../../../goals/presentation/goal_widgets.dart';
import '../../domain/quick_add.dart';
import '../../domain/task.dart';
import '../providers/task_providers.dart';
import '../reminder_permission_helper.dart';
import '../widgets/subtask_editor.dart';
import '../widgets/task_details_fields.dart';

/// Two-step create: (1) title, (2) optional details. Title alone can be saved
/// straight away.
class CreateTaskScreen extends ConsumerStatefulWidget {
  const CreateTaskScreen({
    super.key,
    this.initialDate,
    this.initialHasTime = false,
  });

  /// Pre-fills the due date (no time), e.g. from the calendar's + button.
  final DateTime? initialDate;

  /// [initialDate] has a time of day (a tapped hour): shown under the title.
  final bool initialHasTime;

  @override
  ConsumerState<CreateTaskScreen> createState() => _CreateTaskScreenState();
}

class _CreateTaskScreenState extends ConsumerState<CreateTaskScreen> {
  final _title = TextEditingController();
  TaskDraft _draft = const TaskDraft();
  int _step = 0;
  bool _saving = false;

  /// Understand "tomorrow at 6pm", "every monday", "!high" in the title.
  /// Switched off with "Use as typed".
  bool _understand = true;

  QuickAddResult get _parsed => _understand
      ? parseQuickAdd(_title.text, DateTime.now())
      : QuickAddResult(title: _title.text.trim());

  /// The draft with what the title says folded in.
  TaskDraft _withParsed() {
    final r = _parsed;
    var d = _draft.copyWith(title: r.title);
    if (r.dueAt != null) {
      d = d.copyWith(dueAt: r.dueAt, hasDueTime: r.hasTime);
      if (r.repeat != null) d = d.copyWith(repeat: r.repeat);
      // A time means a reminder at that time, like picking a time by hand.
      if (r.hasTime && d.reminderOffsets.isEmpty) {
        d = d.copyWith(reminderOffsets: const [0]);
      }
    }
    if (r.priority != null) d = d.copyWith(priority: r.priority);
    return d;
  }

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
    _draft = TaskDraft(
      dueAt: widget.initialDate ?? ref.read(todayProvider),
      hasDueTime: widget.initialHasTime,
      reminderOffsets: widget.initialHasTime ? const [0] : const [],
    );
  }

  bool get _hasTitle => _title.text.trim().isNotEmpty;

  /// Moves to the details step with the understood words applied (and taken
  /// out of the title).
  void _toDetails() {
    final d = _withParsed();
    setState(() {
      _draft = d;
      _title.text = d.title;
      _understand = false; // already applied
      _step = 1;
    });
  }

  Future<void> _save() async {
    if (!_hasTitle || _saving) return;
    setState(() => _saving = true);
    final draft = _withParsed();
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
              hintText: 'Try: Call mum tomorrow at 6pm',
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
          if (_draft.hasDueTime && _parsed.dueAt == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                DateFormat("EEE, MMM d 'at' h:mm a").format(_draft.dueAt!),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          if (_understand && !_parsed.isEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final label in _parsed.found)
                  Chip(
                    avatar: const Icon(Icons.auto_awesome, size: 16),
                    label: Text(label),
                    visualDensity: VisualDensity.compact,
                  ),
                TextButton(
                  onPressed: () => setState(() => _understand = false),
                  child: const Text('Use as typed'),
                ),
              ],
            ),
            const SizedBox(height: 4),
          ],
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
                  onPressed: _hasTitle ? _toDetails : null,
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
        GoalPicker(draft: _draft, onChanged: (d) => setState(() => _draft = d)),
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
