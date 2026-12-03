import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/theme/wallpaper.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/undo_popup.dart';
import '../domain/habit.dart';
import 'habit_providers.dart';

const habitColors = <int>[
  0xFF26A69A,
  0xFF42A5F5,
  0xFFAB47BC,
  0xFFEC407A,
  0xFFFFA726,
  0xFF66BB6A,
  0xFFEF5350,
  0xFF8D6E63,
];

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
          if (list.isEmpty) return const _Empty();
          final doneToday = [
            for (final h in list)
              if (h.scheduledOn(today) &&
                  (done[h.id]?.contains(dayKey(today)) ?? false))
                h,
          ].length;
          final dueToday = list.where((h) => h.scheduledOn(today)).length;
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
                    child: Text(
                      dueToday == 0
                          ? 'Nothing due today. Enjoy the rest day.'
                          : 'Today: $doneToday of $dueToday done',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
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

class _Empty extends StatelessWidget {
  const _Empty();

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
              Icons.local_fire_department_outlined,
              size: 56,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text('No habits yet', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Tap + to add one, like "Drink water" or "Read 10 pages".',
              textAlign: TextAlign.center,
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

    // Monday of this week .. today (last 7 days, oldest first).
    final days = [
      for (var i = 6; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];

    return Pressable(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Material(
          color: cardSurface(context),
          shape: cardShape(context),
          elevation: 6,
          shadowColor: cardShadow(context),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showHabitDialog(context, ref, habit: habit),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 38,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      const SizedBox(width: 12),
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
                            Text(
                              '${stats.current} day streak · best ${stats.best} '
                              '· ${(stats.rate30 * 100).round()}% this month',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (scheduledToday)
                        IconButton.filled(
                          tooltip: stats.doneToday
                              ? 'Undo today'
                              : 'Mark ${habit.name} done today',
                          style: IconButton.styleFrom(
                            backgroundColor: stats.doneToday
                                ? color
                                : scheme.onSurface.withValues(alpha: 0.08),
                            foregroundColor: stats.doneToday
                                ? Colors.white
                                : scheme.onSurface,
                          ),
                          icon: const Icon(Icons.check),
                          onPressed: () => repo.setDone(
                            habit.id,
                            dayKey(today),
                            !stats.doneToday,
                          ),
                        )
                      else
                        Text('Rest day', style: theme.textTheme.labelMedium),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final d in days)
                        _DayDot(
                          letter: _weekdayLetters[d.weekday - 1],
                          scheduled: habit.scheduledOn(d),
                          done: done.contains(dayKey(d)),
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
    required this.color,
    required this.onTap,
  });

  final String letter;
  final bool scheduled;
  final bool done;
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
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done
                      ? color
                      : scheduled
                      ? scheme.onSurface.withValues(alpha: 0.12)
                      : Colors.transparent,
                  border: scheduled || done
                      ? null
                      : Border.all(
                          color: scheme.onSurface.withValues(alpha: 0.15),
                        ),
                ),
                child: done
                    ? const Icon(Icons.check, size: 15, color: Colors.white)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Add (habit == null) or edit a habit; edit can also delete it.
Future<void> showHabitDialog(
  BuildContext context,
  WidgetRef ref, {
  Habit? habit,
}) {
  final repo = ref.read(habitRepositoryProvider);
  final name = TextEditingController(text: habit?.name ?? '');
  var color = habit?.colorValue ?? habitColors.first;
  var weekdays = habit?.weekdays ?? everyWeekday;
  String? error;

  return showDialog<void>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) => AlertDialog(
        scrollable: true,
        title: Text(habit == null ? 'New habit' : 'Edit habit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: name,
              autofocus: habit == null,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Habit name',
                errorText: error,
              ),
            ),
            const SizedBox(height: 8),
            const Text('Colour'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in habitColors)
                  Semantics(
                    button: true,
                    selected: c == color,
                    label: 'Colour',
                    child: GestureDetector(
                      onTap: () => setState(() => color = c),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: c == color
                              ? Border.all(width: 3, color: Colors.white)
                              : null,
                          boxShadow: c == color
                              ? const [
                                  BoxShadow(
                                    blurRadius: 4,
                                    color: Colors.black38,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Repeat on'),
            const SizedBox(height: 8),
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
              if (name.text.trim().isEmpty) {
                setState(() => error = 'Give the habit a name.');
                return;
              }
              if (weekdays == 0) {
                setState(() => error = 'Pick at least one day.');
                return;
              }
              if (habit == null) {
                await repo.createHabit(
                  name: name.text,
                  colorValue: color,
                  weekdays: weekdays,
                );
              } else {
                await repo.updateHabit(
                  habit.id,
                  name: name.text,
                  colorValue: color,
                  weekdays: weekdays,
                );
              }
              if (dialog.mounted) Navigator.of(dialog).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}
