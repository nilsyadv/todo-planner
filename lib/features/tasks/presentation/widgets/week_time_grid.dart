import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/harmonize.dart';
import '../../../../core/widgets/glass.dart';
import '../../../categories/domain/category.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../domain/calendar.dart';
import '../../domain/reschedule.dart';
import '../../domain/task.dart';
import '../providers/calendar_providers.dart';
import 'calendar_entry_tile.dart' show setEntryDone;
import 'plan_list.dart';
import 'task_quick_actions.dart' show rescheduleTask;

/// How long a timed task fills on the grid (tasks have no end time).
const _slot = Duration(hours: 1);

/// Clock label without the narrow no-break space DateFormat.jm uses.
String _clock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute == 0 ? '' : ':${t.minute.toString().padLeft(2, '0')}';
  return '$h$m ${t.hour < 12 ? 'AM' : 'PM'}';
}

/// An icon for a category, guessed from its name (Work = briefcase...).
IconData categoryIcon(String? name) {
  final n = (name ?? '').toLowerCase();
  bool has(List<String> w) => w.any(n.contains);
  if (has(['work', 'office', 'job', 'meeting'])) {
    return CupertinoIcons.briefcase_fill;
  }
  if (has(['family', 'kids', 'home'])) return CupertinoIcons.person_2_fill;
  if (has(['health', 'doctor', 'medic'])) return CupertinoIcons.heart_fill;
  if (has(['fit', 'gym', 'sport', 'run', 'yoga'])) {
    return CupertinoIcons.sportscourt_fill;
  }
  if (has(['study', 'learn', 'school', 'read', 'book'])) {
    return CupertinoIcons.book_fill;
  }
  if (has(['shop', 'buy', 'grocer'])) return CupertinoIcons.cart_fill;
  if (has(['social', 'friend', 'party'])) return CupertinoIcons.sparkles;
  if (has(['personal', 'me'])) return CupertinoIcons.person_fill;
  return CupertinoIcons.circle_fill;
}

/// A week (or one day: [single]) as a time grid: days across, hours down. Timed tasks are blocks
/// coloured by category; tasks without a time sit in the "All day" lane.
/// Categories at the top filter what is shown. Tap a free half hour to add a
/// task there; hold a task and drag it to another day or time.
class WeekTimeGrid extends ConsumerStatefulWidget {
  const WeekTimeGrid({
    super.key,
    required this.day,
    required this.today,
    required this.onSelect,
    this.single = false,
  });

  /// Any day of the week to show; it is highlighted.
  final DateTime day;
  final DateTime today;
  final ValueChanged<DateTime> onSelect;

  /// Only [day], full width, with check boxes.
  final bool single;

  @override
  ConsumerState<WeekTimeGrid> createState() => _WeekTimeGridState();
}

class _WeekTimeGridState extends ConsumerState<WeekTimeGrid> {
  final _hidden = <String?>{};
  final _vertical = ScrollController();
  final _bodyH = ScrollController();
  final _headH = ScrollController();
  bool _scrolledToStart = false;
  bool _scrolledAcross = false;
  bool _syncing = false;

  /// The half hour a dragged task is over.
  final _over = ValueNotifier<DateTime?>(null);
  final _bodyKey = GlobalKey();

  static const _timeCol = 56.0;

  @override
  void initState() {
    super.initState();
    void link(ScrollController from, ScrollController to) {
      from.addListener(() {
        if (_syncing || !to.hasClients) return;
        _syncing = true;
        to.jumpTo(from.offset.clamp(0, to.position.maxScrollExtent));
        _syncing = false;
      });
    }

    link(_bodyH, _headH);
    link(_headH, _bodyH);
  }

  @override
  void dispose() {
    _over.dispose();
    _vertical.dispose();
    _bodyH.dispose();
    _headH.dispose();
    super.dispose();
  }

  double _hourHeight(BuildContext context) =>
      64 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);

  /// The half hour under a point on the screen.
  DateTime? _slotAt(Offset global, List<DateTime> days, double colW, double h) {
    final box = _bodyKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final p = box.globalToLocal(global);
    final i = (p.dx / colW).floor().clamp(0, days.length - 1);
    return halfHourAt(days[i], p.dy / h);
  }

  void _scrollToStart(List<DayEntry> timed, double hour, bool hasToday) {
    if (_scrolledToStart) return;
    _scrolledToStart = true;
    final first = hasToday
        ? DateTime.now().hour - 1
        : timed.isEmpty
        ? 8
        : timed.map((e) => e.at.hour).reduce(math.min);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_vertical.hasClients) return;
      _vertical.jumpTo(
        (math.max(0, (hasToday ? first : math.min(first, 8)) - 1) * hour).clamp(
          0,
          _vertical.position.maxScrollExtent,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final scheme = t.colorScheme;
    final count = widget.single ? 1 : 7;
    final start = widget.single ? widget.day : startOfWeek(widget.day);
    final end = DateTime(start.year, start.month, start.day + count);
    final all =
        ref.watch(entriesForRangeProvider(start, end)).value ?? const [];
    final cats = {
      for (final c in ref.watch(categoriesProvider).value ?? const <Category>[])
        c.id: c,
    };
    final shown = [
      for (final e in all)
        if (!_hidden.contains(e.task.categoryId)) e,
    ];
    final byDay = groupByDay(shown);
    final timed = shown.where((e) => e.isTimed).toList();
    final hour = _hourHeight(context);

    Color colorOf(String? id) {
      final c = id == null ? null : cats[id];
      return c == null
          ? scheme.primary
          : harmonize(Color(c.colorValue), scheme);
    }

    final days = [
      for (var i = 0; i < count; i++)
        DateTime(start.year, start.month, start.day + i),
    ];
    _scrollToStart(timed, hour, days.contains(widget.today));
    final usedCats = {for (final e in all) e.task.categoryId};

    return LayoutBuilder(
      builder: (context, box) {
        final colW = math.max(118.0, (box.maxWidth - _timeCol - 16) / count);
        final gridW = colW * count;
        if (!_scrolledAcross) {
          _scrolledAcross = true;
          // A narrow screen shows three days: start at the chosen one.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!_bodyH.hasClients) return;
            _bodyH.jumpTo(
              (colW * days.indexOf(widget.day)).clamp(
                0,
                _bodyH.position.maxScrollExtent,
              ),
            );
          });
        }

        Widget dayHeader(DateTime d) {
          final isToday = d == widget.today;
          final selected = d == widget.day;
          return SizedBox(
            width: colW,
            // Dropped on the day itself: the time of day stays.
            child: DragTarget<Task>(
              onAcceptWithDetails: (x) =>
                  rescheduleTask(context, ref, x.data, moveToDay(x.data, d)),
              builder: (context, over, _) => InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => widget.onSelect(d),
                child: Container(
                  decoration: BoxDecoration(
                    color: over.isEmpty
                        ? null
                        : scheme.secondary.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      Text(
                        DateFormat.E().format(d),
                        style: t.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isToday ? scheme.primary : null,
                          border: selected && !isToday
                              ? Border.all(color: scheme.primary, width: 1.6)
                              : null,
                        ),
                        child: Text(
                          '${d.day}',
                          style: t.textTheme.titleSmall?.copyWith(
                            color: isToday
                                ? scheme.onPrimary
                                : scheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        Widget allDayLane(DateTime d) {
          final list = (byDay[d] ?? const <DayEntry>[])
              .where((e) => !e.isTimed)
              .toList();
          return SizedBox(
            width: colW,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                children: [
                  for (final e in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: TimeGridEvent(
                        entry: e,
                        color: colorOf(e.task.categoryId),
                        icon: categoryIcon(cats[e.task.categoryId]?.name),
                        compact: true,
                        tick: widget.single,
                      ),
                    ),
                ],
              ),
            ),
          );
        }

        final hasAllDay = shown.any((e) => !e.isTimed);
        final header = SingleChildScrollView(
          controller: _headH,
          scrollDirection: Axis.horizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!widget.single)
                Row(children: [for (final d in days) dayHeader(d)]),
              if (hasAllDay)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (final d in days) allDayLane(d)],
                ),
            ],
          ),
        );

        final now = DateTime.now();
        final body = DragTarget<Task>(
          onMove: (x) => _over.value = _slotAt(x.offset, days, colW, hour),
          onLeave: (_) => _over.value = null,
          onAcceptWithDetails: (x) {
            _over.value = null;
            final at = _slotAt(x.offset, days, colW, hour);
            if (at != null) {
              rescheduleTask(context, ref, x.data, at, timed: true);
            }
          },
          builder: (context, _, _) => SizedBox(
            key: _bodyKey,
            width: gridW,
            height: hour * 24,
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTapUp: (x) {
                      final at = _slotAt(x.globalPosition, days, colW, hour);
                      if (at == null) return;
                      context.push(
                        '/tasks/new?date='
                        "${DateFormat("yyyy-MM-dd'T'HH:mm").format(at)}",
                      );
                    },
                    child: CustomPaint(
                      painter: _GridPainter(
                        hour: hour,
                        colW: colW,
                        line: scheme.onSurface.withValues(alpha: 0.07),
                        highlight: widget.single
                            ? -1
                            : days.indexOf(widget.day),
                        highlightColor: scheme.primary.withValues(alpha: 0.05),
                      ),
                    ),
                  ),
                ),
                ValueListenableBuilder(
                  valueListenable: _over,
                  builder: (context, at, _) {
                    final i = at == null ? -1 : days.indexOf(dateOnly(at));
                    if (i < 0) return const SizedBox.shrink();
                    return Positioned(
                      left: colW * i + 2,
                      width: colW - 4,
                      top: hour * (at!.hour + at.minute / 60),
                      height: hour,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: scheme.secondary.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _clock(at),
                            style: t.textTheme.labelLarge,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                for (var i = 0; i < count; i++)
                  ..._blocks(
                    (byDay[days[i]] ?? const <DayEntry>[])
                        .where((e) => e.isTimed)
                        .toList(),
                    left: colW * i,
                    colW: colW,
                    hour: hour,
                    colorOf: colorOf,
                    iconOf: (id) => categoryIcon(cats[id]?.name),
                  ),
                if (days.contains(widget.today))
                  Positioned(
                    left: colW * days.indexOf(widget.today),
                    width: colW,
                    top: hour * (now.hour + now.minute / 60) - 5,
                    child: IgnorePointer(
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: scheme.error,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Expanded(
                            child: Container(height: 2, color: scheme.error),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

        final timeLabels = SizedBox(
          width: _timeCol,
          height: hour * 24,
          child: Stack(
            children: [
              for (var h = 1; h < 24; h++)
                Positioned(
                  top: hour * h - 8,
                  right: 8,
                  child: Text(
                    _clock(DateTime(2000, 1, 1, h)),
                    style: t.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        );

        final top = [
          if (usedCats.length > 1)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final id in usedCats)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        avatar: Icon(
                          categoryIcon(cats[id]?.name),
                          size: 16,
                          color: colorOf(id),
                        ),
                        label: Text(cats[id]?.name ?? 'No category'),
                        selected: !_hidden.contains(id),
                        showCheckmark: false,
                        onSelected: (on) => setState(
                          () => on ? _hidden.remove(id) : _hidden.add(id),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _timeCol,
                  child: hasAllDay
                      ? Padding(
                          padding: EdgeInsets.only(top: widget.single ? 6 : 66),
                          child: Text(
                            'All day',
                            style: t.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      : null,
                ),
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: SingleChildScrollView(child: header),
                  ),
                ),
              ],
            ),
          ),
          if (widget.single && all.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Column(
                children: [
                  Text('Nothing scheduled', style: t.textTheme.titleSmall),
                  Text(
                    'Tap an hour to add a task there.',
                    textAlign: TextAlign.center,
                    style: t.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ];
        final hours = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            timeLabels,
            Expanded(
              child: SingleChildScrollView(
                controller: _bodyH,
                scrollDirection: Axis.horizontal,
                child: body,
              ),
            ),
          ],
        );
        Widget card(Widget child) => Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: GlassCard(
            padding: EdgeInsets.zero,
            radius: 22,
            blur: false,
            child: child,
          ),
        );
        // Little height (small phone, big font): everything scrolls together,
        // otherwise the days stay on top and only the hours scroll.
        if (box.maxHeight < 6 * hour) {
          return SingleChildScrollView(
            controller: _vertical,
            padding: const EdgeInsets.only(bottom: 88),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [...top, card(hours)],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...top,
            Expanded(
              child: card(
                SingleChildScrollView(
                  controller: _vertical,
                  padding: const EdgeInsets.only(bottom: 88),
                  child: hours,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Places one day's timed entries; overlapping ones share the width.
  List<Widget> _blocks(
    List<DayEntry> list, {
    required double left,
    required double colW,
    required double hour,
    required Color Function(String?) colorOf,
    required IconData Function(String?) iconOf,
  }) {
    list.sort((a, b) => a.at.compareTo(b.at));
    final lanes = <DateTime>[]; // end time per lane
    final laneOf = <DayEntry, int>{};
    final groups = <List<DayEntry>>[];
    DateTime? groupEnd;
    for (final e in list) {
      if (groupEnd == null || !e.at.isBefore(groupEnd)) {
        groups.add([]);
        lanes.clear();
      }
      groups.last.add(e);
      final endAt = e.at.add(_slot);
      var lane = lanes.indexWhere((l) => !e.at.isBefore(l));
      if (lane == -1) {
        lanes.add(endAt);
        lane = lanes.length - 1;
      } else {
        lanes[lane] = endAt;
      }
      laneOf[e] = lane;
      groupEnd = groupEnd == null || endAt.isAfter(groupEnd) ? endAt : groupEnd;
    }
    final out = <Widget>[];
    for (final g in groups) {
      final n = g.map((e) => laneOf[e]!).reduce(math.max) + 1;
      final w = (colW - 6) / n;
      for (final e in g) {
        final top = hour * (e.at.hour + e.at.minute / 60);
        out.add(
          Positioned(
            left: left + 3 + w * laneOf[e]!,
            top: top + 2,
            width: w - 3,
            height: hour * _slot.inMinutes / 60 - 4,
            child: TimeGridEvent(
              entry: e,
              color: colorOf(e.task.categoryId),
              icon: iconOf(e.task.categoryId),
              tick: widget.single,
              width: w,
            ),
          ),
        );
      }
    }
    return out;
  }
}

/// One task on the time grid: a tinted card with a coloured left edge, the
/// title, the time and the category icon. Tap opens the task.
class TimeGridEvent extends ConsumerWidget {
  const TimeGridEvent({
    super.key,
    required this.entry,
    required this.color,
    required this.icon,
    this.compact = false,
    this.tick = false,
    this.width = double.infinity,
  });

  final DayEntry entry;
  final Color color;
  final IconData icon;

  /// The all-day lane: one line, no time.
  final bool compact;

  /// Show a check box (the day view has room for it).
  final bool tick;

  /// Of the block; a narrow one drops its icon.
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final done = entry.status == OccurrenceStatus.done;
    final skipped = entry.status == OccurrenceStatus.skipped;
    final title = Text(
      entry.task.title,
      maxLines: compact ? 1 : 2,
      overflow: TextOverflow.ellipsis,
      style: t.textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        decoration: done || skipped ? TextDecoration.lineThrough : null,
        color: t.colorScheme.onSurface.withValues(alpha: done ? 0.6 : 1),
      ),
    );
    final box = tick && !skipped
        ? Checkbox(
            semanticLabel: entry.task.title,
            shape: const CircleBorder(),
            value: done,
            onChanged: (v) => setEntryDone(ref, entry, v ?? false),
          )
        : null;
    final card = Semantics(
      button: true,
      label:
          '${entry.task.title}${compact ? '' : ', ${_clock(entry.at)}'}'
          '${done ? ', done' : ''}',
      child: Material(
        color: Color.alphaBlend(
          color.withValues(
            alpha: t.brightness == Brightness.dark ? 0.22 : 0.14,
          ),
          t.colorScheme.surface.withValues(alpha: 0.85),
        ),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/tasks/${entry.task.id}'),
          child: ExcludeSemantics(
            child: Container(
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: color, width: 3)),
              ),
              padding: EdgeInsets.fromLTRB(
                box == null ? 8 : 48,
                compact ? (box == null ? 5 : 13) : 6,
                6,
                compact && box != null ? 13 : 4,
              ),
              child: compact
                  ? Row(
                      children: [
                        Expanded(child: title),
                        Icon(
                          done ? CupertinoIcons.check_mark_circled_solid : icon,
                          size: 13,
                          color: color,
                        ),
                      ],
                    )
                  : ClipRect(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: title),
                              if (width >= 90)
                                Icon(
                                  done
                                      ? CupertinoIcons.check_mark_circled_solid
                                      : icon,
                                  size: 14,
                                  color: color,
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Flexible(
                            child: Text(
                              '${_clock(entry.at)} - '
                              '${_clock(entry.at.add(_slot))}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.labelSmall?.copyWith(
                                color: t.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
    return PlanDraggable(
      task: entry.task,
      child: box == null
          ? card
          // Beside, not inside, the card's own tap area.
          : Stack(
              children: [
                compact ? card : Positioned.fill(child: card),
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  child: Center(child: box),
                ),
              ],
            ),
    );
  }
}

/// Hour lines and column lines.
class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.hour,
    required this.colW,
    required this.line,
    required this.highlight,
    required this.highlightColor,
  });

  final double hour, colW;
  final Color line, highlightColor;
  final int highlight;

  @override
  void paint(Canvas canvas, Size size) {
    if (highlight >= 0) {
      canvas.drawRect(
        Rect.fromLTWH(colW * highlight, 0, colW, size.height),
        Paint()..color = highlightColor,
      );
    }
    final p = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var i = 1; i < 24; i++) {
      canvas.drawLine(Offset(0, hour * i), Offset(size.width, hour * i), p);
    }
    for (var i = 1; colW * i < size.width - 1; i++) {
      canvas.drawLine(Offset(colW * i, 0), Offset(colW * i, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.hour != hour ||
      old.colW != colW ||
      old.highlight != highlight ||
      old.line != line;
}
