import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/popup.dart';
import '../../habits/domain/habit.dart';
import '../../habits/domain/habit_color.dart';
import '../../habits/presentation/habit_providers.dart';
import '../domain/goal.dart';
import 'goal_providers.dart';
import 'goal_widgets.dart';

/// A starting point for the form.
class GoalIdea {
  const GoalIdea(this.title, this.kind, {this.target = 0, this.unit = ''});

  final String title;
  final GoalKind kind;
  final double target;
  final String unit;
}

const goalIdeas = <GoalIdea>[
  GoalIdea('Finish one project', GoalKind.steps),
  GoalIdea('Walking', GoalKind.habit, target: 20),
  GoalIdea('Read', GoalKind.number, target: 300, unit: 'pages'),
];

/// Creates a goal for [month], or edits [goal]. Returns the new goal's id.
Future<String?> showGoalForm(
  BuildContext context, {
  required String month,
  Goal? goal,
  GoalIdea? idea,
}) => showPopup<String>(
  context,
  form: true,
  builder: (_) => _GoalForm(month: month, goal: goal, idea: idea),
);

class _GoalForm extends ConsumerStatefulWidget {
  const _GoalForm({required this.month, this.goal, this.idea});

  final String month;
  final Goal? goal;
  final GoalIdea? idea;

  @override
  ConsumerState<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends ConsumerState<_GoalForm> {
  late final _title = TextEditingController(
    text: widget.goal?.title ?? widget.idea?.title,
  );
  late final _target = TextEditingController(
    text: switch (widget.goal?.target ?? widget.idea?.target ?? 0) {
      0 => '',
      final double v => goalNumber(v),
    },
  );
  late final _unit = TextEditingController(
    text: widget.goal?.unit ?? widget.idea?.unit,
  );
  late GoalKind _kind =
      widget.goal?.kind ?? widget.idea?.kind ?? GoalKind.steps;

  /// Null = the habit with the goal's name (made when there is none).
  String? _habitId;
  String? _titleError, _targetError;
  bool _saving = false;

  int get _days {
    final d = DateTime.parse('${widget.month}-01');
    return DateTime(d.year, d.month + 1, 0).day;
  }

  @override
  void dispose() {
    _title.dispose();
    _target.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _title.text.trim();
    final target = parseAmount(_target.text);
    setState(() {
      _titleError = title.isEmpty ? 'Give the goal a name' : null;
      _targetError = _kind == GoalKind.steps
          ? null
          : target == null
          ? 'Enter a number above 0'
          : _kind == GoalKind.habit &&
                (target > _days || target != target.roundToDouble())
          ? 'Whole days, $_days at most'
          : null;
    });
    if (_titleError != null || _targetError != null) return;
    _saving = true;
    final repo = ref.read(goalRepositoryProvider);
    final goal = widget.goal;
    if (goal != null) {
      await repo.updateGoal(
        goal.id,
        title: title,
        // Steps goals count their steps; keep what is stored.
        target: _kind == GoalKind.steps ? goal.target : target!,
        unit: _unit.text,
      );
      if (mounted) Navigator.pop(context, goal.id);
      return;
    }
    String? habitId;
    if (_kind == GoalKind.habit) {
      final all = ref.read(habitsProvider).value ?? const <Habit>[];
      habitId =
          _habitId ??
          all
              .where((h) => h.name.toLowerCase() == title.toLowerCase())
              .firstOrNull
              ?.id ??
          await ref
              .read(habitRepositoryProvider)
              .createHabit(
                name: title.length > 60 ? title.substring(0, 60) : title,
                colorValue:
                    suggestHabitColor(title)?.value ?? habitPalette.first.value,
              );
    }
    final id = await repo.createGoal(
      title: title,
      month: widget.month,
      kind: _kind,
      target: _kind == GoalKind.steps ? 0 : target!,
      unit: _kind == GoalKind.number ? _unit.text : '',
      habitId: habitId,
    );
    if (mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final habits = ref.watch(habitsProvider).value ?? const <Habit>[];
    final edit = widget.goal != null;

    return Popup(
      title: edit ? 'Edit goal' : 'New goal',
      maxWidth: 480,
      main: FilledButton(
        onPressed: _save,
        child: Text(edit ? 'Save' : 'Add goal'),
      ),
      children: [
        TextField(
          controller: _title,
          maxLength: 100,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'What do you want to reach?',
            counterText: '',
            errorText: _titleError,
          ),
        ),
        if (!edit) ...[
          const PopupLabel('How do you count it?'),
          for (final (k, icon, label, note) in const [
            (
              GoalKind.steps,
              CupertinoIcons.list_bullet,
              'Finish steps',
              'You add them next. Each is a task you can put on a day.',
            ),
            (
              GoalKind.habit,
              CupertinoIcons.flame,
              'Days of a habit',
              'Every day you tick the habit counts by itself.',
            ),
            (
              GoalKind.number,
              CupertinoIcons.number,
              'An amount',
              'Log what you did, like pages, km or money saved.',
            ),
          ])
            PopupOption(
              icon: icon,
              title: label,
              subtitle: note,
              selected: _kind == k,
              onTap: () => setState(() {
                _kind = k;
                _targetError = null;
              }),
            ),
        ],
        if (_kind == GoalKind.habit && !edit && habits.isNotEmpty) ...[
          const PopupLabel('Which habit?'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final h in habits)
                ChoiceChip(
                  label: Text(h.name, overflow: TextOverflow.ellipsis),
                  selected: _habitId == h.id,
                  onSelected: (on) =>
                      setState(() => _habitId = on ? h.id : null),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'None picked: a habit with the goal\'s name is used.',
            style: t.textTheme.bodySmall?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (_kind == GoalKind.habit) ...[
          const SizedBox(height: 10),
          _targetField('Days this month'),
        ],
        if (_kind == GoalKind.number) ...[
          const SizedBox(height: 10),
          PopupPair(
            _targetField('Target'),
            TextField(
              controller: _unit,
              maxLength: 12,
              decoration: const InputDecoration(
                labelText: 'Unit',
                hintText: 'pages, km',
                counterText: '',
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _targetField(String label) => TextField(
    controller: _target,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [amountFormatter],
    decoration: InputDecoration(labelText: label, errorText: _targetError),
  );
}
