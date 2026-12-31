import '../../../../core/widgets/popup.dart';
import '../../../../core/widgets/date_time_popup.dart';
import '../../../../core/theme/harmonize.dart';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../categories/domain/category.dart';
import '../../domain/category_suggestion.dart';
import '../../domain/recurrence.dart';
import '../../domain/reminder.dart';
import '../../domain/task.dart';
import 'repeat_dialog.dart';

/// Notes, category, priority, star and due date/time. Reports every change
/// through [onChanged]; the owner keeps the [TaskDraft].
class TaskDetailsFields extends StatefulWidget {
  const TaskDetailsFields({
    super.key,
    required this.draft,
    required this.categories,
    required this.onChanged,
    this.title,
  });

  /// The task's title, used to suggest a category when none is picked.
  final String? title;

  final TaskDraft draft;
  final List<Category> categories;
  final ValueChanged<TaskDraft> onChanged;

  @override
  State<TaskDetailsFields> createState() => _TaskDetailsFieldsState();
}

class _TaskDetailsFieldsState extends State<TaskDetailsFields> {
  late final TextEditingController _notes = TextEditingController(
    text: widget.draft.notes,
  );

  /// The user touched a reminder chip in this form: stop adding one for them.
  bool _remindersEdited = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  TaskDraft get _d => widget.draft;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final current = _d.dueAt ?? now;
    final picked = await pickDate(
      context,
      initial: current,
      first: DateTime(now.year - 1),
      last: DateTime(now.year + 10),
      quick: true,
    );
    if (picked == null) return;
    final time = _d.hasDueTime ? current : null;
    widget.onChanged(
      _d.copyWith(
        dueAt: DateTime(
          picked.year,
          picked.month,
          picked.day,
          time?.hour ?? 0,
          time?.minute ?? 0,
        ),
      ),
    );
  }

  Future<void> _pickTime() async {
    final base = _d.dueAt ?? DateTime.now();
    final picked = await pickTime(
      context,
      minutes: base.hour * 60 + base.minute,
    );
    if (picked == null) return;
    widget.onChanged(
      _d.copyWith(
        dueAt: DateTime(
          base.year,
          base.month,
          base.day,
          picked ~/ 60,
          picked % 60,
        ),
        hasDueTime: true,
        // Giving a task a time almost always means "tell me then": when a
        // time is picked and there is no reminder, add "At time" (visible,
        // untickable). Not after the user chose reminders themselves in this
        // form, so unticking it sticks.
        reminderOffsets: _d.reminderOffsets.isEmpty && !_remindersEdited
            ? const [0]
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final due = _d.dueAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Notes'),
          onChanged: (v) => widget.onChanged(
            v.isEmpty ? _d.copyWith(clearNotes: true) : _d.copyWith(notes: v),
          ),
        ),
        const SizedBox(height: 16),
        Text('Category', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        if (_d.categoryId == null && widget.title != null)
          Builder(
            builder: (context) {
              final guess = suggestCategory(widget.title!, widget.categories);
              if (guess == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.lightbulb_outline, size: 18),
                    label: Text('Suggested: ${guess.name}'),
                    onPressed: () =>
                        widget.onChanged(_d.copyWith(categoryId: guess.id)),
                  ),
                ),
              );
            },
          ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ChoiceChip(
              label: const Text('None'),
              selected: _d.categoryId == null,
              onSelected: (_) =>
                  widget.onChanged(_d.copyWith(clearCategory: true)),
            ),
            for (final c in widget.categories)
              ChoiceChip(
                avatar: CircleAvatar(
                  backgroundColor: harmonize(
                    Color(c.colorValue),
                    Theme.of(context).colorScheme,
                  ),
                  radius: 6,
                ),
                label: Text(c.name),
                selected: _d.categoryId == c.id,
                onSelected: (_) =>
                    widget.onChanged(_d.copyWith(categoryId: c.id)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Priority', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<Priority>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: Priority.none, label: Text('None')),
            ButtonSegment(value: Priority.low, label: Text('Low')),
            ButtonSegment(value: Priority.medium, label: Text('Med')),
            ButtonSegment(value: Priority.high, label: Text('High')),
          ],
          selected: {_d.priority},
          onSelectionChanged: (s) =>
              widget.onChanged(_d.copyWith(priority: s.first)),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Star'),
          secondary: const Icon(Icons.star_border),
          value: _d.isStarred,
          onChanged: (v) => widget.onChanged(_d.copyWith(isStarred: v)),
        ),
        Text('Due', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.event),
              label: Text(
                due == null ? 'Set date' : DateFormat.yMMMd().format(due),
              ),
              onPressed: _pickDate,
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.schedule),
              label: Text(
                _d.hasDueTime && due != null
                    ? DateFormat.jm().format(due)
                    : 'Set time',
              ),
              onPressed: _pickTime,
            ),
            if (_d.hasDueTime)
              TextButton(
                onPressed: () {
                  final d = due!;
                  widget.onChanged(
                    _d.copyWith(
                      dueAt: DateTime(d.year, d.month, d.day),
                      hasDueTime: false,
                    ),
                  );
                },
                child: const Text('Clear time'),
              ),
            if (due != null)
              TextButton(
                onPressed: () => widget.onChanged(_d.copyWith(clearDue: true)),
                child: const Text('Clear due'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        _repeatSection(context),
        const SizedBox(height: 16),
        _reminderSection(context),
      ],
    );
  }

  // ---------------------------------------------------------------- repeat

  void _setRepeat(RepeatRule? rule) {
    if (rule == null) {
      widget.onChanged(_d.copyWith(clearRepeat: true));
      return;
    }
    // A repeat needs a start date: default to today.
    final now = DateTime.now();
    widget.onChanged(
      _d.copyWith(
        repeat: rule,
        dueAt: _d.dueAt ?? DateTime(now.year, now.month, now.day),
      ),
    );
  }

  Future<void> _customRepeat() async {
    final start = _d.dueAt ?? DateTime.now();
    final result = await showPopup<RepeatRule>(
      context,
      form: true,
      builder: (_) => RepeatDialog(
        initial:
            _d.repeat ?? const RepeatRule(frequency: RepeatFrequency.daily),
        start: start,
      ),
    );
    if (result != null) _setRepeat(result);
  }

  Widget _repeatSection(BuildContext context) {
    final repeat = _d.repeat;
    final custom = repeat != null && !repeat.isSimple;
    const presets = [
      (RepeatFrequency.daily, 'Daily'),
      (RepeatFrequency.weekly, 'Weekly'),
      (RepeatFrequency.monthly, 'Monthly'),
      (RepeatFrequency.yearly, 'Yearly'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Repeat', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ChoiceChip(
              label: const Text('Never'),
              selected: repeat == null,
              onSelected: (_) => _setRepeat(null),
            ),
            for (final (freq, label) in presets)
              ChoiceChip(
                label: Text(label),
                selected:
                    repeat != null &&
                    repeat.isSimple &&
                    repeat.frequency == freq,
                onSelected: (_) => _setRepeat(RepeatRule(frequency: freq)),
              ),
            ChoiceChip(
              label: Text(custom ? repeat.describe() : 'Custom…'),
              selected: custom,
              onSelected: (_) => _customRepeat(),
            ),
          ],
        ),
      ],
    );
  }

  // -------------------------------------------------------------- reminders

  Widget _reminderSection(BuildContext context) {
    final theme = Theme.of(context);
    final offsets = _d.reminderOffsets;
    final choices = {...reminderOffsetPresets, ...offsets}.toList()..sort();
    final hasDue = _d.dueAt != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Reminders', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        if (!hasDue)
          Text(
            'Set a due date to add reminders.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else ...[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final m in choices)
                FilterChip(
                  label: Text(reminderOffsetLabel(m)),
                  selected: offsets.contains(m),
                  onSelected: (on) {
                    _remindersEdited = true;
                    final next = {...offsets};
                    on ? next.add(m) : next.remove(m);
                    widget.onChanged(
                      _d.copyWith(reminderOffsets: next.toList()..sort()),
                    );
                  },
                ),
            ],
          ),
          if (offsets.isNotEmpty && !_d.hasDueTime)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'No time set: reminders count from $dateOnlyReminderHour:00 AM.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ],
    );
  }
}
