import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../tasks/presentation/widgets/today_hero.dart' show ProgressRing;
import '../domain/habit.dart';
import '../domain/habit_color.dart';
import 'habit_providers.dart';

const _weekdayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// Habits: tick today, watch the streak, see the last week at a glance.
class HabitsScreen extends ConsumerWidget {
  const HabitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habits = ref.watch(habitsProvider);
    final done = ref.watch(habitDoneDaysProvider).value ?? const {};
    final today = ref.watch(todayProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Habits')),
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        tooltip: 'New habit',
        onPressed: () => showHabitDialog(context, ref),
        child: const Icon(Icons.add),
      ),
      body: habits.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load habits: $e')),
        data: (list) {
          if (list.isEmpty) {
            return _Empty(
              onPick: (n, c) =>
                  showHabitDialog(context, ref, name: n, color: c),
            );
          }
          final stats = {
            for (final h in list)
              h.id: computeHabitStats(h, done[h.id] ?? const {}, today),
          };
          final dueToday = list.where((h) => h.scheduledOn(today)).length;
          final doneToday = [
            for (final h in list)
              if (h.scheduledOn(today) && stats[h.id]!.doneToday) h,
          ].length;
          // Ticks in the last 7 days across all habits.
          var week = 0;
          for (final h in list) {
            for (var i = 0; i < 7; i++) {
              final d = DateTime(today.year, today.month, today.day - i);
              if ((done[h.id] ?? const {}).contains(dayKey(d))) week++;
            }
          }
          final bestStreak = stats.values.fold<int>(
            0,
            (m, st) => st.current > m ? st.current : m,
          );
          final avgRate =
              stats.values.fold<double>(0, (a, st) => a + st.rate30) /
              list.length;
          return LayoutBuilder(
            builder: (context, box) {
              final columns = Responsive.columns(box.maxWidth, minTile: 460);
              final cards = [
                for (var i = 0; i < list.length; i++)
                  FadeSlideIn(
                    index: i,
                    key: ValueKey(list[i].id),
                    child: _HabitCard(
                      habit: list[i],
                      done: done[list[i].id] ?? const {},
                      today: today,
                    ),
                  ),
              ];
              return ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                children: [
                  _Overview(
                    doneToday: doneToday,
                    dueToday: dueToday,
                    bestStreak: bestStreak,
                    week: week,
                    avgRate: avgRate,
                  ),
                  const SizedBox(height: 10),
                  TileRows(columns: columns, gap: 8, children: cards),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// Today at a glance: a ring and three numbers.
class _Overview extends StatelessWidget {
  const _Overview({
    required this.doneToday,
    required this.dueToday,
    required this.bestStreak,
    required this.week,
    required this.avgRate,
  });

  final int doneToday;
  final int dueToday;
  final int bestStreak;
  final int week;
  final double avgRate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget stat(IconData icon, String value, String label) => Expanded(
      child: Column(
        children: [
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    return GlassCard(
      radius: 30,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              ProgressRing(
                ratio: dueToday == 0 ? 0 : doneToday / dueToday,
                done: doneToday,
                planned: dueToday,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dueToday == 0
                          ? 'Nothing due today. Enjoy the rest day.'
                          : 'Today: $doneToday of $dueToday done',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dueToday > 0 && doneToday == dueToday
                          ? 'Every habit ticked. Well done!'
                          : 'Small steps, every day.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              stat(CupertinoIcons.flame_fill, '$bestStreak', 'Best streak now'),
              stat(CupertinoIcons.checkmark_seal, '$week', 'Ticks this week'),
              stat(
                CupertinoIcons.chart_bar_alt_fill,
                '${(avgRate * 100).round()}%',
                'Last 30 days',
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
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.flame,
              size: 56,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text('No habits yet', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Tap + to add one, or start with an idea:',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final i in habitIdeas)
                  ActionChip(
                    avatar: CircleAvatar(
                      radius: 7,
                      backgroundColor: Color(i.$2),
                    ),
                    label: Text(i.$1),
                    onPressed: () => onPick(i.$1, i.$2),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HabitCard extends ConsumerWidget {
  const _HabitCard({
    required this.habit,
    required this.done,
    required this.today,
  });

  final Habit habit;
  final Set<String> done;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = Color(habit.colorValue);
    final stats = computeHabitStats(habit, done, today);
    final repo = ref.read(habitRepositoryProvider);
    final scheduledToday = habit.scheduledOn(today);

    // The last 7 days, oldest first.
    final days = [
      for (var i = 6; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];

    final check = Semantics(
      button: true,
      label: stats.doneToday ? 'Undo today' : 'Mark ${habit.name} done today',
      child: Tooltip(
        message: stats.doneToday
            ? 'Undo today'
            : 'Mark ${habit.name} done today',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => repo.setDone(habit.id, dayKey(today), !stats.doneToday),
          child: ExcludeSemantics(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: stats.doneToday ? color : Colors.transparent,
                border: Border.all(
                  width: 2.5,
                  color: stats.doneToday
                      ? color
                      : scheme.onSurface.withValues(alpha: 0.28),
                ),
                boxShadow: stats.doneToday
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.45),
                          blurRadius: 14,
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                CupertinoIcons.checkmark_alt,
                size: 26,
                color: stats.doneToday
                    ? Colors.white
                    : scheme.onSurface.withValues(alpha: 0.35),
              ),
            ),
          ),
        ),
      ),
    );

    return Pressable(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: GlassCard(
          radius: 28,
          padding: const EdgeInsets.all(16),
          blur: false,
          tint: color,
          onTap: () => showHabitDialog(context, ref, habit: habit),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          habit.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              CupertinoIcons.flame_fill,
                              size: 15,
                              color: stats.current > 0
                                  ? const Color(0xFFFF8A3D)
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '${stats.current} day streak',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'Best ${stats.best} · ${(stats.rate30 * 100).round()}% this month',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (scheduledToday)
                    check
                  else
                    Text('Rest day', style: theme.textTheme.labelMedium),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: stats.rate30,
                  minHeight: 5,
                  color: color,
                  backgroundColor: scheme.onSurface.withValues(alpha: 0.10),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final d in days)
                    _DayDot(
                      letter: _weekdayLetters[d.weekday - 1],
                      scheduled: habit.scheduledOn(d),
                      done: done.contains(dayKey(d)),
                      isToday: d == today,
                      color: color,
                      onTap: () => repo.setDone(
                        habit.id,
                        dayKey(d),
                        !done.contains(dayKey(d)),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.letter,
    required this.scheduled,
    required this.done,
    required this.isToday,
    required this.color,
    required this.onTap,
  });

  final String letter;
  final bool scheduled;
  final bool done;
  final bool isToday;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: '$letter, ${done ? 'done' : 'not done'}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                letter,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: isToday ? scheme.onSurface : scheme.onSurfaceVariant,
                  fontWeight: isToday ? FontWeight.w800 : null,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done
                      ? color
                      : scheduled
                      ? scheme.onSurface.withValues(alpha: 0.10)
                      : Colors.transparent,
                  border: done
                      ? null
                      : Border.all(
                          width: isToday ? 2 : 1,
                          color: isToday
                              ? color
                              : scheme.onSurface.withValues(alpha: 0.14),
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

  Widget swatch(int c, bool on, bool isFree, void Function() tap) => Semantics(
    button: true,
    selected: on,
    label: 'Colour',
    child: GestureDetector(
      onTap: tap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Color(c),
          shape: BoxShape.circle,
          border: on ? Border.all(width: 3, color: Colors.white) : null,
          boxShadow: on
              ? [
                  BoxShadow(
                    blurRadius: 8,
                    color: Color(c).withValues(alpha: 0.7),
                  ),
                ]
              : null,
        ),
        child: on
            ? const Icon(Icons.check, size: 18, color: Colors.white)
            : (isFree
                  ? null
                  : Align(
                      alignment: Alignment.bottomRight,
                      child: Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          color: Colors.white70,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )),
      ),
    ),
  );

  return showDialog<void>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) {
        final suggestion = suggestHabitColor(nameField.text);
        return AlertDialog(
          scrollable: true,
          title: Text(habit == null ? 'New habit' : 'Edit habit'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
                  errorText: error,
                ),
              ),
              const SizedBox(height: 8),
              const Text('Colour'),
              const SizedBox(height: 8),
              if (suggestion != null && suggestion.value != picked)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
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
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final sw in habitPalette)
                    swatch(
                      sw.value,
                      sw.value == picked,
                      free.contains(sw.value),
                      () => setState(() {
                        picked = sw.value;
                        manual = true;
                      }),
                    ),
                ],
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
              const SizedBox(height: 16),
              const Text('Repeat on'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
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
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (var i = 0; i < 7; i++)
                    FilterChip(
                      label: Text(_weekdayLetters[i]),
                      selected: weekdays & (1 << i) != 0,
                      onSelected: (on) => setState(
                        () => weekdays = on
                            ? weekdays | (1 << i)
                            : weekdays & ~(1 << i),
                      ),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            if (habit != null)
              TextButton(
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
                child: const Text('Delete'),
              ),
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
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
              child: const Text('Save'),
            ),
          ],
        );
      },
    ),
  );
}
