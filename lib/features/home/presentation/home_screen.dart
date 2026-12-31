import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/theme/harmonize.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/providers/category_providers.dart';
import '../../tasks/domain/calendar.dart';
import '../../tasks/presentation/providers/calendar_providers.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../../tasks/presentation/widgets/status_colors.dart'
    show doneColor, lateColor, upcomingColor;
import '../../goals/presentation/goals_strip.dart';
import '../../shell/presentation/top_nav.dart';
import '../../tasks/presentation/widgets/missed_tasks_banner.dart';
import '../../tasks/presentation/widgets/reminder_permission_banner.dart';
import '../../tasks/presentation/widgets/task_quick_actions.dart';
import '../domain/day_plan.dart';
import 'day_line.dart';
import 'focus_card.dart';
import 'home_cards.dart';
import '../../daylog/domain/day_log.dart';

/// Activities that can be logged as done with one tap.
const quickActivities = <(String, IconData)>[
  ('Workout', Icons.fitness_center),
  ('Walk', Icons.directions_walk),
  ('Read', CupertinoIcons.book),
  ('Meditate', CupertinoIcons.moon_stars),
  ('Stretch', CupertinoIcons.heart),
];

String clockLabel(int minutes) =>
    DateFormat('h:mm a')
        .format(DateTime(2000, 1, 1, minutes ~/ 60, minutes % 60));

/// The time the Today page works with. Tests set it to a fixed moment.
final homeClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Opens the New task page for [day].
void newTask(BuildContext context, DateTime day) =>
    // The date only: with a "T" it would count as a chosen time of day.
    context.push('/tasks/new?date=${DateFormat('yyyy-MM-dd').format(day)}');

/// Ticks or unticks a task (or one occurrence of a repeating one).
Future<void> toggleEntry(WidgetRef ref, DayEntry e) {
  final repo = ref.read(taskRepositoryProvider);
  final done = e.status == OccurrenceStatus.done;
  final task = e.task;
  if (!task.isRecurring) return repo.setDone(task.id, !done);
  return done
      ? repo.clearOccurrence(task.id, e.at)
      : repo.completeOccurrence(task.id, e.at);
}

/// The start page "Today": the day line, one big card that follows the day
/// (plan, next task, close), tasks, habits and three quick check-ins.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    // Keeps "now" moving, and the page on the right day after midnight.
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      final now = ref.read(homeClockProvider)();
      if (dateOnly(now) != ref.read(todayProvider)) {
        ref.invalidate(todayProvider);
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(homeClockProvider)();
    final evening = dayStage(now, todayEntries(ref)) == DayStage.close;
    final planning = dayStage(now, todayEntries(ref)) == DayStage.plan;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _Header(now: now),
            const ReminderPermissionBanner(),
            const MissedTasksBanner(),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, box) {
                const gap = 14.0;
                const space = SizedBox(height: gap);
                var i = 0;
                Widget card(Widget w) => FadeSlideIn(index: i++, child: w);
                // Cards of one row share the height of the tallest.
                Widget row(List<Widget> cards, {double minHeight = 0}) =>
                    ConstrainedBox(
                      constraints: BoxConstraints(minHeight: minHeight),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var j = 0; j < cards.length; j++) ...[
                              if (j > 0) const SizedBox(width: gap),
                              Expanded(
                                flex: planning && cards.length == 2 && j == 0
                                    ? 2
                                    : 1,
                                child: card(cards[j]),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                final list = evening
                    ? const TomorrowCard()
                    : const TodayTasksCard();
                final wide = box.maxWidth >= 900;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    card(DayLineCard(now: now)),
                    space,
                    if (wide) ...[
                      row(minHeight: 360, [
                        FocusCard(now: now, fill: true),
                        // While planning there is no list yet.
                        if (!planning) list,
                        const HabitsTodayCard(),
                      ]),
                      space,
                      card(const GoalsStrip()),
                      space,
                      row([
                        WaterCard(now: now),
                        SleepCard(now: now),
                        const MoodCard(),
                      ]),
                    ] else ...[
                      card(FocusCard(now: now)),
                      space,
                      if (!planning) ...[card(list), space],
                      card(const GoalsStrip()),
                      space,
                      card(const HabitsTodayCard()),
                      space,
                      card(WaterCard(now: now)),
                      space,
                      card(SleepCard(now: now)),
                      space,
                      card(const MoodCard()),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// The date and how the day stands; on wide screens the navigation sits in
/// the middle of this row (see [topNavInline]).
class _Header extends ConsumerWidget {
  const _Header({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final today = ref.watch(todayProvider);
    final entries = [
      for (final e in todayEntries(ref))
        if (e.status != OccurrenceStatus.skipped) e,
    ];
    final done = entries.where((e) => e.status == OccurrenceStatus.done).length;
    final log = todayLogOf(ref);
    final inline = topNavInline(context);

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          DateFormat('EEEE, MMMM d').format(today),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              entries.isEmpty
                  ? 'Nothing planned yet'
                  : '$done of ${entries.length} '
                        '${entries.length == 1 ? 'task' : 'tasks'} done',
              style: t.textTheme.bodyLarge?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
            if (waterAlert(now, log.water, log.waterGoal))
              TagPill(
                'Water: ${litresOf(log.waterGoal - log.water)} left',
                color: lateColor,
                icon: CupertinoIcons.drop,
              ),
          ],
        ),
      ],
    );

    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Search tasks',
          icon: const Icon(CupertinoIcons.search),
          onPressed: () => context.push('/search'),
        ),
        const SizedBox(width: 8),
        if (inline)
          Tooltip(
            message: 'New task',
            child: FilledButton.icon(
              onPressed: () => newTask(context, today),
              icon: const Icon(Icons.add),
              label: const Text('Add task'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 52),
                padding: const EdgeInsets.symmetric(horizontal: 22),
                textStyle: t.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          )
        else
          IconButton(
            tooltip: 'New task',
            style: IconButton.styleFrom(
              backgroundColor: t.colorScheme.primary,
              foregroundColor: t.colorScheme.onPrimary,
            ),
            icon: const Icon(CupertinoIcons.plus),
            onPressed: () => newTask(context, today),
          ),
      ],
    );

    return Row(
      children: [
        Expanded(child: title),
        if (inline) ...[
          SizedBox(
            width: 500,
            child: TopNav(shell: StatefulNavigationShell.of(context).widget),
          ),
          Expanded(
            child: Align(alignment: Alignment.centerRight, child: buttons),
          ),
        ] else ...[
          const SizedBox(width: 8),
          buttons,
        ],
      ],
    );
  }
}

/// Today's entries (one-off and repeating), newest state.
List<DayEntry> todayEntries(WidgetRef ref) {
  final today = ref.watch(todayProvider);
  return ref
          .watch(
            entriesForRangeProvider(
              today,
              DateTime(today.year, today.month, today.day + 1),
            ),
          )
          .value ??
      const <DayEntry>[];
}

// ------------------------------------------------------------- tasks card

class TodayTasksCard extends ConsumerWidget {
  const TodayTasksCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = [...todayEntries(ref)]
      ..sort((a, b) {
        // Open first, then by time.
        final ao = a.status == OccurrenceStatus.open ? 0 : 1;
        final bo = b.status == OccurrenceStatus.open ? 0 : 1;
        return ao != bo ? ao - bo : a.at.compareTo(b.at);
      });
    final done = entries.where((e) => e.status == OccurrenceStatus.done).length;
    return HomePanel(
      title: 'Tasks',
      meta: '$done of ${entries.length} done',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Rows(entries),
          const SizedBox(height: 10),
          const QuickLog(),
        ],
      ),
    );
  }
}

class _Rows extends ConsumerWidget {
  const _Rows(this.entries);

  final List<DayEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = {
      for (final c in ref.watch(categoriesProvider).value ?? const <Category>[])
        c.id: c,
    };
    return Column(
      children: [
        for (final (i, e) in entries.indexed) ...[
          if (i > 0)
            Divider(
              height: 1,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          HomeTaskRow(entry: e, category: cats[e.task.categoryId]),
        ],
      ],
    );
  }
}

/// Evening: what is planned for tomorrow, and a button to add the first
/// thing.
class TomorrowCard extends ConsumerWidget {
  const TomorrowCard({super.key});

  static const _max = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final today = ref.watch(todayProvider);
    final day = DateTime(today.year, today.month, today.day + 1);
    final entries =
        ref
            .watch(
              entriesForRangeProvider(
                day,
                DateTime(today.year, today.month, today.day + 2),
              ),
            )
            .value ??
        const <DayEntry>[];
    return HomePanel(
      title: 'Tomorrow',
      meta: DateFormat('EEEE, MMMM d').format(day),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Rows(entries.take(_max).toList()),
          if (entries.length > _max)
            Text(
              '+${entries.length - _max} more',
              style: t.textTheme.bodyMedium?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          if (entries.isEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'What is the first thing tomorrow?',
              style: t.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Decide now and the morning starts easier.',
              style: t.textTheme.bodyMedium?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            onPressed: () => newTask(context, day),
            icon: const Icon(Icons.add),
            label: const Text('Add for tomorrow'),
            style: FilledButton.styleFrom(
              textStyle: t.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One of today's tasks: tick box, title, time / category, opens on tap.
class HomeTaskRow extends ConsumerWidget {
  const HomeTaskRow({super.key, required this.entry, this.category});

  final DayEntry entry;
  final Category? category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final task = entry.task;
    final done = entry.status == OccurrenceStatus.done;
    final skipped = entry.status == OccurrenceStatus.skipped;
    final late =
        !done &&
        !skipped &&
        task.hasDueTime &&
        entry.at.isBefore(ref.watch(homeClockProvider)());
    final color = category == null
        ? t.colorScheme.onSurfaceVariant
        : harmonize(Color(category!.colorValue), t.colorScheme);

    return InkWell(
      onTap: () => context.push('/tasks/${task.id}'),
      onLongPress: () => showTaskQuickActions(context, ref, task),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w500,
                      decoration: done || skipped
                          ? TextDecoration.lineThrough
                          : null,
                      color: done || skipped
                          ? t.colorScheme.onSurfaceVariant
                          : t.colorScheme.onSurface,
                    ),
                  ),
                  if (category != null || task.hasDueTime)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (task.hasDueTime)
                            TagPill(
                              DateFormat('h:mm a').format(entry.at),
                              color: done
                                  ? doneColor
                                  : late
                                  ? lateColor
                                  : upcomingColor,
                            ),
                          if (category != null)
                            Text.rich(
                              TextSpan(
                                children: [
                                  WidgetSpan(
                                    alignment: PlaceholderAlignment.middle,
                                    child: Container(
                                      width: 7,
                                      height: 7,
                                      margin: const EdgeInsets.only(right: 6),
                                      decoration: BoxDecoration(
                                        color: color,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                                  TextSpan(text: category!.name),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.bodySmall?.copyWith(
                                color: t.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              checked: done,
              label: done
                  ? 'Mark ${task.title} not done'
                  : 'Mark ${task.title} done',
              child: InkResponse(
                onTap: skipped ? null : () => toggleEntry(ref, entry),
                radius: 24,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: TickCircle(done: done, late: late),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
