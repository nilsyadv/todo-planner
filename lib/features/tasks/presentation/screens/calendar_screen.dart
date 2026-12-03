// Deliberate: table_calendar is built on flutter/material (see _MonthView).
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as fm show Material, MaterialType;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../../core/layout/responsive.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../domain/calendar.dart';
import '../../../shell/presentation/home_shell.dart';
import '../providers/calendar_providers.dart';
import '../widgets/calendar_entry_tile.dart';

class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(calendarControllerProvider);
    final controller = ref.read(calendarControllerProvider.notifier);

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        tooltip: 'Add task',
        shape: const CircleBorder(),
        onPressed: () {
          final d = state.selectedDay;
          final iso =
              '${d.year.toString().padLeft(4, '0')}-'
              '${d.month.toString().padLeft(2, '0')}-'
              '${d.day.toString().padLeft(2, '0')}';
          context.push('/tasks/new?date=$iso');
        },
        child: const Icon(Icons.add),
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _CalendarHeader(state: state, controller: controller),
              _ModeBar(state: state, controller: controller),
              Expanded(
                child: switch (state.mode) {
                  CalendarViewMode.day => _DayView(day: state.selectedDay),
                  CalendarViewMode.week => _GridView(
                    day: state.selectedDay,
                    weekOnly: true,
                  ),
                  CalendarViewMode.month => _GridView(
                    day: state.selectedDay,
                    weekOnly: false,
                  ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "NOV, 2022" with previous / next, a month <-> week toggle and a menu for
/// Day / Week / Month / Today.
class _CalendarHeader extends StatelessWidget {
  const _CalendarHeader({required this.state, required this.controller});

  final CalendarState state;
  final CalendarController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final day = state.selectedDay;
    final isDay = state.mode == CalendarViewMode.day;
    final title = isDay
        ? DateFormat.yMMMMEEEEd().format(day)
        : DateFormat('MMM, y').format(day).toUpperCase();

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 0, 0),
      child: Row(
        children: [
          const MenuButton(),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.start,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: isDay ? 0 : 1,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Previous',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => controller.step(-1),
          ),
          IconButton(
            tooltip: 'Next',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => controller.step(1),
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

// ------------------------------------------------------------------- day

class _DayView extends ConsumerWidget {
  const _DayView({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(entriesForRangeProvider(day, _addDays(day, 1)));

    return Column(
      children: [
        if (entries.value != null &&
            _summary(DayStat.of(day, entries.value!)).isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              _summary(DayStat.of(day, entries.value!)),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        Expanded(
          child: entries.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Something went wrong: $e')),
            data: (list) => list.isEmpty
                ? ListView(children: const [_NothingScheduled()])
                : ListView(
                    padding: const EdgeInsets.only(bottom: 88),
                    children: [_EntryGrid(entries: list)],
                  ),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------- month / week grid

/// Month grid (or a single week row) with the selected day's tasks below.
class _GridView extends ConsumerWidget {
  const _GridView({required this.day, required this.weekOnly});

  final DateTime day;
  final bool weekOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(calendarControllerProvider.notifier);
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // The visible grid also shows a few days of the neighbouring months.
    final start = DateTime(day.year, day.month, 1 - 7);
    final end = DateTime(day.year, day.month + 1, 1 + 7);
    final entries = ref.watch(entriesForRangeProvider(start, end));
    final byDay = groupByDay(entries.value ?? const []);
    final selected = byDay[day] ?? const <DayEntry>[];

    Widget dayCell(
      DateTime d, {
      bool isSelected = false,
      bool isToday = false,
      bool outside = false,
    }) {
      final stat = DayStat.of(dateOnly(d), byDay[dateOnly(d)] ?? const []);
      final past = dateOnly(d).isBefore(today);
      final Color text = isSelected
          ? scheme.onPrimary
          : outside
          ? scheme.outline.withValues(alpha: 0.6)
          : scheme.onSurface;
      final dotColor = stat.allDone
          ? scheme.primary
          : past
          ? scheme.error
          : scheme.onSurfaceVariant;
      // Circle and dot live in ONE pill so they always move together.
      return Center(
        child: Container(
          width: 40,
          height: 48,
          padding: const EdgeInsets.only(top: 4),
          decoration: BoxDecoration(
            color: isSelected ? scheme.primary : null,
            borderRadius: BorderRadius.circular(22),
            border: isToday && !isSelected
                ? Border.all(color: scheme.primary, width: 1.5)
                : null,
          ),
          child: Column(
            children: [
              SizedBox(
                height: 28,
                child: FittedBox(
                  child: Text(
                    '${d.day}',
                    style: TextStyle(
                      color: text,
                      fontWeight: isSelected || isToday
                          ? FontWeight.bold
                          : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: stat.planned == 0
                      ? Colors.transparent
                      : (isSelected ? scheme.onPrimary : dotColor),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final calendar =
        // table_calendar's InkWells look for flutter/material's Material, which
        // the material_ui Scaffold does not provide. Give them one.
        fm.Material(
          type: fm.MaterialType.transparency,
          child: TableCalendar<DayEntry>(
            firstDay: DateTime(2020),
            lastDay: DateTime(2040, 12, 31),
            focusedDay: day,
            startingDayOfWeek: StartingDayOfWeek.sunday,
            headerVisible: false,
            rowHeight: 56,
            daysOfWeekHeight: MediaQuery.textScalerOf(context).scale(16) + 12,
            calendarFormat: weekOnly
                ? CalendarFormat.week
                : CalendarFormat.month,
            availableCalendarFormats: const {
              CalendarFormat.month: 'Month',
              CalendarFormat.week: 'Week',
            },
            selectedDayPredicate: (d) => isSameDay(d, day),
            eventLoader: (d) => byDay[dateOnly(d)] ?? const [],
            onDaySelected: (selectedDay, _) =>
                controller.selectDay(selectedDay),
            onPageChanged: controller.selectDay,
            calendarBuilders: CalendarBuilders<DayEntry>(
              defaultBuilder: (_, d, _) => dayCell(d),
              // Dots are part of the day cell; hide the plugin's own markers.
              markerBuilder: (_, _, _) => const SizedBox.shrink(),
              outsideBuilder: (_, d, _) => dayCell(d, outside: true),
              todayBuilder: (_, d, _) => dayCell(d, isToday: true),
              selectedBuilder: (_, d, _) =>
                  dayCell(d, isSelected: true, isToday: isSameDay(d, today)),
            ),
          ),
        );

    final dayHeader = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              DateFormat.MMMEd().format(day),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              _summary(DayStat.of(day, selected)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );

    final entriesWidget = selected.isEmpty
        ? const _NothingScheduled()
        : _EntryGrid(entries: selected);

    return LayoutBuilder(
      builder: (context, box) {
        // Wide screens: the calendar on the left, the day's tasks beside it.
        if (box.maxWidth >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 88),
                  children: [calendar],
                ),
              ),
              Expanded(
                flex: 6,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 88),
                  children: [dayHeader, entriesWidget],
                ),
              ),
            ],
          );
        }
        // One scrolling list: on a short screen or with a large font the grid
        // plus the day's tasks must scroll together instead of overflowing.
        return ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            calendar,
            const SizedBox(height: 8),
            dayHeader,
            entriesWidget,
          ],
        );
      },
    );
  }
}

/// A day's tasks as a grid: one column on a phone, more where there is room.
class _EntryGrid extends StatelessWidget {
  const _EntryGrid({required this.entries});

  final List<DayEntry> entries;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final columns = Responsive.columns(box.maxWidth, minTile: 380);
        final inset = columns == 1 ? 16.0 : 8.0;
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: columns == 1 ? 0 : 8),
          child: TileRows(
            columns: columns,
            children: [
              for (var i = 0; i < entries.length; i++)
                FadeSlideIn(
                  key: ValueKey('${entries[i].task.id}@${entries[i].at}'),
                  index: i,
                  child: CalendarEntryTile(entry: entries[i], inset: inset),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- shared

class _NothingScheduled extends StatelessWidget {
  const _NothingScheduled();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.event_available,
              size: 48,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 8),
            Text('Nothing scheduled', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Tasks with a due date show up here.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Day / Week / Month and "Today": plain buttons, no overflow menu.
class _ModeBar extends StatelessWidget {
  const _ModeBar({required this.state, required this.controller});

  final CalendarState state;
  final CalendarController controller;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: SegmentedButton<CalendarViewMode>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: const [
                ButtonSegment(value: CalendarViewMode.day, label: Text('Day')),
                ButtonSegment(
                  value: CalendarViewMode.week,
                  label: Text('Week'),
                ),
                ButtonSegment(
                  value: CalendarViewMode.month,
                  label: Text('Month'),
                ),
              ],
              selected: {state.mode},
              onSelectionChanged: (s) => controller.setMode(s.first),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: 'Go to today',
            icon: const Icon(Icons.today),
            onPressed: controller.goToday,
          ),
        ],
      ),
    );
  }
}
