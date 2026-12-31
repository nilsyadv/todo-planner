import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/popup.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/theme/harmonize.dart';
import '../../../../core/widgets/soft_ui.dart';
import '../../../categories/domain/category.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../../shell/presentation/top_nav.dart';
import '../../domain/calendar.dart';
import '../../domain/reschedule.dart';
import '../providers/calendar_providers.dart';
import '../widgets/calendar_entry_tile.dart';
import '../widgets/month_tiles.dart';
import '../widgets/plan_list.dart';
import '../widgets/task_quick_actions.dart' show rescheduleTask;
import '../widgets/week_time_grid.dart';
import '../../../holidays/domain/holiday.dart';
import '../../../holidays/presentation/holiday_providers.dart';

/// Month, week and day, and the place to plan them: drag a task to another
/// day or hour, tap a free hour to add one, and give a day to everything in
/// "To plan". Wide screens show a side panel, narrow ones a sheet or a list.
class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(calendarControllerProvider);
    final controller = ref.read(calendarControllerProvider.notifier);
    final day = state.selectedDay;
    final wide =
        MediaQuery.sizeOf(context).width /
            MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0) >=
        1000;
    void add() =>
        context.push('/tasks/new?date=${DateFormat('yyyy-MM-dd').format(day)}');

    final view = switch (state.mode) {
      CalendarViewMode.month => _MonthView(day: day, wide: wide),
      final mode => WeekTimeGrid(
        key: ValueKey(mode),
        day: day,
        today: ref.watch(todayProvider),
        onSelect: controller.selectDay,
        single: mode == CalendarViewMode.day,
      ),
    };

    return Scaffold(
      floatingActionButton: wide
          ? null
          : FloatingActionButton(
              heroTag: null,
              tooltip: 'Add task',
              shape: const CircleBorder(),
              onPressed: add,
              child: const Icon(Icons.add),
            ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _CalendarHeader(
              state: state,
              controller: controller,
              onAdd: wide ? add : null,
            ),
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: view),
                        SizedBox(
                          width: 372,
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(4, 4, 16, 24),
                            children: [
                              // The day view already is that list.
                              if (state.mode != CalendarViewMode.day) ...[
                                _DayCard(day: day),
                                const SizedBox(height: 14),
                              ],
                              PlanList(day: day),
                            ],
                          ),
                        ),
                      ],
                    )
                  : view,
            ),
          ],
        ),
      ),
    );
  }
}

/// What is shown, previous / Today / next, and Day / Week / Month.
class _CalendarHeader extends ConsumerWidget {
  const _CalendarHeader({
    required this.state,
    required this.controller,
    required this.onAdd,
  });

  final CalendarState state;
  final CalendarController controller;

  /// Set on wide screens: everything on one row with an Add button.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final day = state.selectedDay;
    final isDay = state.mode == CalendarViewMode.day;
    final weekStart = startOfWeek(day);
    final weekEnd = _addDays(weekStart, 6);
    // The navigation shares this row when it fits.
    final inline = onAdd != null && topNavInline(context, calendar: true);
    final text = isDay
        ? (inline ? DateFormat.yMMMEd() : DateFormat.yMMMMEEEEd()).format(day)
        : state.mode == CalendarViewMode.week
        ? '${DateFormat.MMMd().format(weekStart)} – '
              '${weekStart.month == weekEnd.month ? DateFormat.d().format(weekEnd) : DateFormat.MMMd().format(weekEnd)}, '
              '${weekEnd.year}'
        : DateFormat('MMMM y').format(day);

    final title = Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style:
          (isDay && onAdd == null
                  ? theme.textTheme.titleLarge
                  : theme.textTheme.headlineSmall)
              ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
    );
    final steps = [
      IconButton(
        tooltip: 'Previous',
        icon: const Icon(Icons.chevron_left),
        onPressed: () => controller.step(-1),
      ),
      const SizedBox(width: 6),
      IconButton(
        tooltip: 'Next',
        icon: const Icon(Icons.chevron_right),
        onPressed: () => controller.step(1),
      ),
    ];
    // An icon beside the navigation, which has its own "Today" (the page).
    final goToday = inline
        ? IconButton(
            tooltip: 'Go to today',
            icon: const Icon(Icons.today_outlined),
            onPressed: controller.goToday,
          )
        : Tooltip(
            message: 'Go to today',
            child: TextButton(
              onPressed: controller.goToday,
              child: const Text('Today', maxLines: 1),
            ),
          );
    final modes = SegmentedButton<CalendarViewMode>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        backgroundColor: theme.colorScheme.surfaceContainerHigh,
        selectedBackgroundColor: theme.colorScheme.primary,
        selectedForegroundColor: theme.colorScheme.onPrimary,
        side: BorderSide.none,
      ),
      segments: const [
        ButtonSegment(
          value: CalendarViewMode.day,
          label: Text('Day', maxLines: 1),
        ),
        ButtonSegment(
          value: CalendarViewMode.week,
          label: Text('Week', maxLines: 1),
        ),
        ButtonSegment(
          value: CalendarViewMode.month,
          label: Text('Month', maxLines: 1),
        ),
      ],
      selected: {state.mode},
      onSelectionChanged: (s) => controller.setMode(s.first),
    );

    if (onAdd != null) {
      final right = [
        Flexible(
          flex: inline ? 1 : 0,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: inline ? 226 : 280),
            child: SizedBox(width: double.infinity, child: modes),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Add task'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 52),
            padding: const EdgeInsets.symmetric(horizontal: 20),
          ),
        ),
      ];
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  ...steps,
                  const SizedBox(width: 12),
                  Flexible(child: title),
                  const SizedBox(width: 8),
                  goToday,
                ],
              ),
            ),
            if (inline) ...[
              SizedBox(
                width: 500,
                child: TopNav(
                  shell: StatefulNavigationShell.of(context).widget,
                ),
              ),
              // As wide as the left side, so the navigation stays centred.
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: right,
                ),
              ),
            ] else
              ...right,
          ],
        ),
      );
    }
    final open = ref.watch(toPlanProvider).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: title),
              ...steps,
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: modes),
              const SizedBox(width: 4),
              Flexible(flex: 0, child: goToday),
            ],
          ),
          // The month lists them below; the time grids have no room for that.
          if (open > 0 && state.mode != CalendarViewMode.month)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.playlist_add),
                label: Text('$open to plan'),
                onPressed: () => showPopup<void>(
                  context,
                  builder: (_) => Popup(
                    title: 'Plan your day',
                    maxWidth: 560,
                    children: [PlanList(day: day, canDrag: false)],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

DateTime _addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

String _summary(DayStat s) {
  if (s.planned == 0) return s.skipped > 0 ? '${s.skipped} skipped' : '';
  return '${s.done} of ${s.planned} done';
}

/// Public holidays around [day], from the internet. The month also shows days
/// of its neighbours, so near a year edge that year is fetched too.
Map<DateTime, List<Holiday>> _holidays(WidgetRef ref, DateTime day) =>
    holidaysByDay([
      for (final y in {
        day.year,
        if (day.month == 1) day.year - 1,
        if (day.month == 12) day.year + 1,
      })
        ...?ref.watch(holidaysProvider(y)).value,
    ]);

/// The month as tiles; on a narrow screen the chosen day and what is left to
/// plan follow below, in one scrolling list.
class _MonthView extends ConsumerWidget {
  const _MonthView({required this.day, required this.wide});

  final DateTime day;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    // The visible grid also shows a few days of the neighbouring months.
    final entries = ref.watch(
      entriesForRangeProvider(
        DateTime(day.year, day.month, 1 - 7),
        DateTime(day.year, day.month + 1, 1 + 7),
      ),
    );
    final colors = {
      for (final c in ref.watch(categoriesProvider).value ?? const <Category>[])
        c.id: harmonize(Color(c.colorValue), scheme),
    };

    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: EdgeInsets.fromLTRB(wide ? 16 : 12, 4, 12, wide ? 16 : 88),
        children: [
          MonthTiles(
            day: day,
            today: ref.watch(todayProvider),
            byDay: groupByDay(entries.value ?? const []),
            holidays: _holidays(ref, day),
            weekOnly: false,
            height: wide ? box.maxHeight - 20 : null,
            colorOf: (id) => colors[id] ?? scheme.primary,
            onSelect: ref.read(calendarControllerProvider.notifier).selectDay,
            onDrop: (task, to) =>
                rescheduleTask(context, ref, task, moveToDay(task, to)),
          ),
          if (!wide) ...[
            const SizedBox(height: 12),
            _DayCard(day: day),
            const SizedBox(height: 12),
            PlanList(day: day),
          ],
        ],
      ),
    );
  }
}

/// The chosen day: holidays and its tasks.
class _DayCard extends ConsumerWidget {
  const _DayCard({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final entries =
        ref.watch(entriesForRangeProvider(day, _addDays(day, 1))).value ??
        const <DayEntry>[];
    final holidays = _holidays(ref, day)[day] ?? const <Holiday>[];
    final summary = _summary(DayStat.of(day, entries));
    return InnerCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Text(
                  DateFormat.MMMEd().format(day),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (summary.isNotEmpty)
                  Text(
                    summary,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (holidays.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final h in holidays)
                  Chip(
                    avatar: Icon(
                      Icons.celebration_outlined,
                      size: 18,
                      color: holidayColor(context),
                    ),
                    label: Text(h.name),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
              child: Text(
                'Nothing scheduled',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final e in entries)
            CalendarEntryTile(
              key: ValueKey('${e.task.id}@${e.at}'),
              entry: e,
              inset: 0,
            ),
        ],
      ),
    );
  }
}
