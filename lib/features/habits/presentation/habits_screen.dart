import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/popup.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/theme/harmonize.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../goals/domain/goal.dart' show GoalStatus, monthKey;
import '../../goals/presentation/goal_providers.dart';
import '../../goals/presentation/goal_widgets.dart' show GoalBar;
import '../../home/presentation/home_cards.dart' show TickCircle, routineHabits;
import '../../shell/presentation/top_nav.dart';
import '../../tasks/domain/calendar.dart' show startOfWeek;
import '../../tasks/presentation/widgets/status_colors.dart';
import '../domain/habit.dart';
import '../domain/habit_color.dart';
import 'habit_providers.dart';

const _weekdayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Icon of a habit: the one the daily routine uses, a plain one otherwise.
IconData _iconOf(String name) =>
    routineHabits
        .where((r) => name.toLowerCase().startsWith(r.$5))
        .firstOrNull
        ?.$3 ??
    CupertinoIcons.repeat;

/// Habits: what is left today, this week day by day, and the monthly goal a
/// habit works for.
class HabitsScreen extends ConsumerWidget {
  const HabitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habits = ref.watch(habitsProvider);
    final done = ref.watch(habitDoneDaysProvider).value ?? const {};
    final today = ref.watch(todayProvider);
    final list = habits.value ?? const <Habit>[];
    final goals =
        ref.watch(monthGoalsProvider(monthKey(today))) ?? const <GoalStatus>[];
    // The daily routine of the Today page that is not a habit yet.
    final ideas = [
      for (final r in routineHabits)
        if (!list.any((h) => h.name.toLowerCase().startsWith(r.$5))) r,
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context)
                .scale(1)
                .clamp(1.0, 2.0);
            final columns = Responsive.columns(
              box.maxWidth / scale,
              minTile: 360,
              max: 3,
            );
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
              children: [
                MainPageHeader(
                  left: const PageTitle('Habits'),
                  right: PageAction(
                    'New habit',
                    tooltip: 'New habit',
                    onPressed: () => showHabitDialog(context, ref),
                  ),
                ),
                const SizedBox(height: 14),
                if (habits.hasError)
                  Text('Could not load habits: ${habits.error}')
                else if (!habits.hasValue)
                  const Center(child: CircularProgressIndicator())
                else ...[
                  if (list.isEmpty)
                    _Empty(
                      onPick: (n, c) =>
                          showHabitDialog(context, ref, name: n, color: c),
                    )
                  else ...[
                    _TodayCard(habits: list, done: done, today: today),
                    const SizedBox(height: 14),
                    TileRows(
                      columns: columns,
                      gap: 14,
                      children: [
                        for (final h in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _HabitCard(
                              key: ValueKey(h.id),
                              habit: h,
                              done: done[h.id] ?? const {},
                              today: today,
                              goal: goals
                                  .where((g) => g.goal.habitId == h.id)
                                  .firstOrNull,
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (ideas.isNotEmpty) ...[
                    if (list.isEmpty) const SizedBox(height: 14),
                    _Routine(ideas),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Today in one line, and how full each day of this week was.
class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.habits,
    required this.done,
    required this.today,
  });

  final List<Habit> habits;
  final Map<String, Set<String>> done;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final on = t.colorScheme.onPrimary;
    final accent = on.computeLuminance() > 0.5 ? doneColor : on;
    bool ticked(Habit h, DateTime d) =>
        done[h.id]?.contains(dayKey(d)) ?? false;

    final due = habits.where((h) => h.scheduledOn(today)).toList();
    final left = [
      for (final h in due)
        if (!ticked(h, today)) h.name,
    ];
    final monday = startOfWeek(today);
    final days = [
      for (var i = 0; i < 7; i++)
        DateTime(monday.year, monday.month, monday.day + i),
    ];

    return Material(
      color: t.colorScheme.primary,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 32,
          runSpacing: 20,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Today',
                    style: t.textTheme.titleSmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    due.isEmpty
                        ? 'Rest day'
                        : '${due.length - left.length} of ${due.length} done',
                    style: t.textTheme.headlineMedium?.copyWith(
                      color: on,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    due.isEmpty
                        ? 'No habit is planned for today.'
                        : left.isEmpty
                        ? 'Everything is ticked.'
                        : 'Left: ${left.join(', ')}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.bodyLarge?.copyWith(
                      color: on.withValues(alpha: 0.80),
                    ),
                  ),
                ],
              ),
            ),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                for (final (i, d) in days.indexed)
                  () {
                    final planned = habits.where((h) => h.scheduledOn(d));
                    final n = planned.where((h) => ticked(h, d)).length;
                    final ratio = planned.isEmpty ? 0.0 : n / planned.length;
                    return Semantics(
                      label: d.isAfter(today)
                          ? '${_weekdayNames[i]}, still to come'
                          : '${_weekdayNames[i]}, $n of ${planned.length}',
                      child: ExcludeSemantics(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 30,
                              height: 30,
                              child: CircularProgressIndicator(
                                value: ratio,
                                strokeWidth: 5,
                                strokeCap: StrokeCap.round,
                                color: accent,
                                backgroundColor: on.withValues(alpha: 0.16),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _weekdayLetters[i],
                              style: t.textTheme.labelMedium?.copyWith(
                                color: on.withValues(
                                  alpha: d == today ? 1 : 0.75,
                                ),
                                fontWeight: d == today ? FontWeight.w800 : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The routine shown on Today, one tap to make a habit of it.
class _Routine extends ConsumerWidget {
  const _Routine(this.ideas);

  final List<(String, String, IconData, int, String)> ideas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    return InnerCard(
      radius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'From your daily routine',
            style: t.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'These are on your Today page. Add one to follow it here.',
            style: t.textTheme.bodyMedium?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (name, target, icon, color, _) in ideas)
                ActionChip(
                  avatar: Icon(
                    icon,
                    size: 18,
                    color: harmonize(Color(color), t.colorScheme),
                  ),
                  label: Text('$name, $target'),
                  tooltip: 'Add $name',
                  onPressed: () => ref
                      .read(habitRepositoryProvider)
                      .createHabit(name: name, colorValue: color),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onPick});

  final void Function(String name, int color) onPick;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return InnerCard(
      radius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'No habits yet',
            style: t.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Start with one small thing you can do every day:',
            style: t.textTheme.bodyMedium?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final i in habitIdeas)
                ActionChip(
                  avatar: CircleAvatar(radius: 7, backgroundColor: Color(i.$2)),
                  label: Text(i.$1),
                  onPressed: () => onPick(i.$1, i.$2),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One habit: tick today, this week Monday to Sunday, streak, and the monthly
/// goal it counts for. Tap to edit.
class _HabitCard extends ConsumerWidget {
  const _HabitCard({
    super.key,
    required this.habit,
    required this.done,
    required this.today,
    this.goal,
  });

  final Habit habit;
  final Set<String> done;
  final DateTime today;
  final GoalStatus? goal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final scheme = t.colorScheme;
    final muted = scheme.onSurfaceVariant;
    final color = harmonize(Color(habit.colorValue), scheme);
    final stats = computeHabitStats(habit, done, today);
    final repo = ref.read(habitRepositoryProvider);
    final monday = startOfWeek(today);
    final week = [
      for (var i = 0; i < 7; i++)
        DateTime(monday.year, monday.month, monday.day + i),
    ];
    final planned = week.where(habit.scheduledOn).length;
    final ticks = week.where((d) => done.contains(dayKey(d))).length;
    final label = stats.doneToday
        ? 'Undo today'
        : 'Mark ${habit.name} done today';
    final g = goal;

    return InnerCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => showHabitDialog(context, ref, habit: habit),
                  child: Row(
                    children: [
                      IconBadge(_iconOf(habit.name), color: color),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              habit.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${stats.current} day streak, best ${stats.best}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.bodyMedium?.copyWith(
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (habit.scheduledOn(today))
                Semantics(
                  button: true,
                  checked: stats.doneToday,
                  label: label,
                  child: IconButton(
                    tooltip: label,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.transparent,
                    ),
                    onPressed: () =>
                        repo.setDone(habit.id, dayKey(today), !stats.doneToday),
                    icon: TickCircle(done: stats.doneToday),
                  ),
                )
              else
                Text('Rest day', style: t.textTheme.labelMedium),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final (i, d) in week.indexed)
                Expanded(
                  child: _DayDot(
                    letter: _weekdayLetters[i],
                    name: _weekdayNames[i],
                    scheduled: habit.scheduledOn(d),
                    done: done.contains(dayKey(d)),
                    isToday: d == today,
                    color: color,
                    onTap: d.isAfter(today)
                        ? null
                        : () => repo.setDone(
                            habit.id,
                            dayKey(d),
                            !done.contains(dayKey(d)),
                          ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'This week $ticks of $planned. '
            'Last 30 days ${(stats.rate30 * 100).round()}%.',
            style: t.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          if (g != null) ...[
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.push('/goals/${g.goal.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Goal: ${g.amountText} this month',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  GoalBar(g),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.letter,
    required this.name,
    required this.scheduled,
    required this.done,
    required this.isToday,
    required this.color,
    required this.onTap,
  });

  final String letter, name;
  final bool scheduled, done, isToday;
  final Color color;

  /// Null for days still to come.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final scheme = t.colorScheme;
    return Semantics(
      button: onTap != null,
      label: '$name, ${done ? 'done' : 'not done'}',
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  letter,
                  style: t.textTheme.labelMedium?.copyWith(
                    color: isToday ? scheme.onSurface : scheme.onSurfaceVariant,
                    fontWeight: isToday ? FontWeight.w800 : null,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done
                        ? color
                        : scheduled && onTap != null
                        ? scheme.onSurface.withValues(alpha: 0.07)
                        : Colors.transparent,
                    border: done || !scheduled
                        ? null
                        : Border.all(
                            width: isToday ? 2 : 1,
                            color: isToday
                                ? color
                                : scheme.onSurface.withValues(alpha: 0.12),
                          ),
                  ),
                  child: done
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Add (habit == null) or edit a habit; edit can also delete it. [name] and
/// [color] pre-fill a new habit (from the idea chips).
Future<void> showHabitDialog(
  BuildContext context,
  WidgetRef ref, {
  Habit? habit,
  String? name,
  int? color,
}) {
  final repo = ref.read(habitRepositoryProvider);
  final used = [
    for (final h in ref.read(habitsProvider).value ?? const <Habit>[])
      if (h.id != habit?.id) h.colorValue,
  ];
  final free = unusedHabitColors(used);
  final nameField = TextEditingController(text: habit?.name ?? name ?? '');
  var picked =
      habit?.colorValue ??
      color ??
      (free.isEmpty ? habitPalette.first.value : free.first);
  // A new habit follows the suggestion until the person picks a colour.
  var manual = habit != null || color != null;
  var weekdays = habit?.weekdays ?? everyWeekday;
  String? error;

  return showPopup<void>(
    context,
    form: true,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) {
        final suggestion = suggestHabitColor(nameField.text);
        return Popup(
          title: habit == null ? 'New habit' : 'Edit habit',
          side: habit == null
              ? null
              : PopupDeleteButton(
                  onPressed: () async {
                    Navigator.of(dialog).pop();
                    await repo.deleteHabit(habit.id);
                    if (!context.mounted) return;
                    showUndoPopup(
                      context,
                      message: 'Habit deleted',
                      onUndo: () => repo.restoreHabit(habit.id),
                    );
                  },
                ),
          main: FilledButton(
            onPressed: () async {
              if (nameField.text.trim().isEmpty) {
                setState(() => error = 'Give the habit a name.');
                return;
              }
              if (weekdays == 0) {
                setState(() => error = 'Pick at least one day.');
                return;
              }
              if (habit == null) {
                await repo.createHabit(
                  name: nameField.text,
                  colorValue: picked,
                  weekdays: weekdays,
                );
              } else {
                await repo.updateHabit(
                  habit.id,
                  name: nameField.text,
                  colorValue: picked,
                  weekdays: weekdays,
                );
              }
              if (dialog.mounted) Navigator.of(dialog).pop();
            },
            child: const Text('Save habit'),
          ),
          children: [
            TextField(
              controller: nameField,
              autofocus: habit == null && name == null,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {
                final sg = suggestHabitColor(nameField.text);
                if (!manual && sg != null) picked = sg.value;
              }),
              decoration: InputDecoration(
                labelText: 'Habit name',
                counterText: '',
                errorText: error,
              ),
            ),
            const PopupLabel('Colour'),
            if (suggestion != null && suggestion.value != picked)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ActionChip(
                    avatar: CircleAvatar(
                      radius: 8,
                      backgroundColor: Color(suggestion.value),
                    ),
                    label: Text('Suggested: ${suggestion.reason}'),
                    onPressed: () => setState(() {
                      picked = suggestion.value;
                      manual = true;
                    }),
                  ),
                ),
              ),
            PopupSwatches(
              colors: [for (final sw in habitPalette) sw.value],
              selected: picked,
              used: used.toSet(),
              onPick: (c) => setState(() {
                picked = c;
                manual = true;
              }),
            ),
            if (used.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'A small dot marks a colour another habit already uses.',
                style: Theme.of(dialog).textTheme.bodySmall?.copyWith(
                  color: Theme.of(dialog).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const PopupLabel('Repeat on'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in const [
                  ('Every day', 127),
                  ('Weekdays', 31),
                  ('Weekends', 96),
                ])
                  ChoiceChip(
                    label: Text(p.$1),
                    selected: weekdays == p.$2,
                    onSelected: (_) => setState(() => weekdays = p.$2),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            PopupDays(
              isOn: (i) => weekdays & (1 << i) != 0,
              onTap: (i, on) => setState(
                () =>
                    weekdays = on ? weekdays | (1 << i) : weekdays & ~(1 << i),
              ),
            ),
          ],
        );
      },
    ),
  );
}
