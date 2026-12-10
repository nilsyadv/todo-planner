import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/glass.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../holidays/domain/holiday.dart';
import '../../domain/calendar.dart';

/// The reel's calendar: a month (or one week) of rounded glass tiles. Each tile
/// shows the day number and, when it is wide enough, the first task titles;
/// narrow tiles show a dot per state instead. The selected day is a black tile.
/// Sunday red, public holiday green (brighter shades on dark themes).
Color sundayColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFFFF7A7A)
    : const Color(0xFFD93A3F);
Color holidayColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF63D68F)
    : const Color(0xFF1F8F4E);

class MonthTiles extends StatelessWidget {
  const MonthTiles({
    super.key,
    required this.day,
    required this.today,
    required this.byDay,
    this.holidays = const {},
    required this.weekOnly,
    required this.onSelect,
  });

  final DateTime day;
  final DateTime today;
  final Map<DateTime, List<DayEntry>> byDay;
  final Map<DateTime, List<Holiday>> holidays;
  final bool weekOnly;
  final ValueChanged<DateTime> onSelect;

  List<DateTime> _days() {
    if (weekOnly) {
      final s = startOfWeek(day);
      return [for (var i = 0; i < 7; i++) DateTime(s.year, s.month, s.day + i)];
    }
    final first = DateTime(day.year, day.month, 1);
    final s = startOfWeek(first);
    final last = DateTime(day.year, day.month + 1, 0);
    final weeks = (last.difference(s).inDays / 7).floor() + 1;
    return [
      for (var i = 0; i < weeks * 7; i++) DateTime(s.year, s.month, s.day + i),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final days = _days();
    final scale = MediaQuery.textScalerOf(context);
    final names = [
      for (var i = 0; i < 7; i++)
        DateFormat.E().format(DateTime(2024, 1, 1 + i)), // Monday first
    ];

    return GlassCard(
      radius: 30,
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
      child: LayoutBuilder(
        builder: (context, box) {
          const gap = 5.0;
          final w = (box.maxWidth - gap * 6) / 7;
          final roomy = w >= 74;
          final tileH = roomy ? 96.0 : scale.scale(48).clamp(48.0, 120.0);
          final label = theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  for (var i = 0; i < 7; i++) ...[
                    if (i > 0) const SizedBox(width: gap),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            roomy ? names[i] : names[i].substring(0, 1),
                            style: i == 6
                                ? label?.copyWith(
                                    color: sundayColor(context),
                                    fontWeight: FontWeight.w700,
                                  )
                                : label,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              for (var r = 0; r < days.length ~/ 7; r++) ...[
                if (r > 0) const SizedBox(height: gap),
                SizedBox(
                  height: tileH,
                  child: Row(
                    children: [
                      for (var c = 0; c < 7; c++) ...[
                        if (c > 0) const SizedBox(width: gap),
                        Expanded(
                          child: _Tile(
                            date: days[r * 7 + c],
                            entries:
                                byDay[dateOnly(days[r * 7 + c])] ?? const [],
                            holidays:
                                holidays[dateOnly(days[r * 7 + c])] ?? const [],
                            selected: dateOnly(days[r * 7 + c]) == day,
                            isToday: dateOnly(days[r * 7 + c]) == today,
                            outside:
                                !weekOnly && days[r * 7 + c].month != day.month,
                            past: dateOnly(days[r * 7 + c]).isBefore(today),
                            roomy: roomy,
                            onTap: () => onSelect(dateOnly(days[r * 7 + c])),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.date,
    required this.entries,
    required this.holidays,
    required this.selected,
    required this.isToday,
    required this.outside,
    required this.past,
    required this.roomy,
    required this.onTap,
  });

  final DateTime date;
  final List<DayEntry> entries;
  final List<Holiday> holidays;
  final bool selected;
  final bool isToday;
  final bool outside;
  final bool past;
  final bool roomy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final planned = entries.where((e) => e.status != OccurrenceStatus.skipped);
    final list = planned.toList();
    final done = list.where((e) => e.status == OccurrenceStatus.done).length;
    final allDone = list.isNotEmpty && done == list.length;

    // The selected tile is the strong one (black on light, white on dark).
    final plain = Colors.white.withValues(
      alpha: dark ? 0.06 : (outside ? 0.22 : 0.55),
    );
    final bg = selected
        ? (dark ? scheme.primary : const Color(0xFF151515))
        : holidays.isNotEmpty && !outside
        ? Color.alphaBlend(holidayColor(context).withValues(alpha: 0.16), plain)
        : plain;
    final fg = selected
        ? (dark ? scheme.onPrimary : Colors.white)
        : outside
        ? scheme.onSurface.withValues(alpha: 0.4)
        : scheme.onSurface;
    final isHoliday = holidays.isNotEmpty;
    final special = isHoliday
        ? holidayColor(context)
        : date.weekday == DateTime.sunday
        ? sundayColor(context)
        : null;
    final dot = allDone
        ? scheme.primary
        : past
        ? scheme.error
        : scheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label:
          '${DateFormat.MMMMEEEEd().format(date)}'
          '${holidays.isEmpty ? '' : ', ${holidays.first.name}'}'
          '${list.isEmpty ? '' : ', $done of ${list.length} done'}',
      child: ExcludeSemantics(
        child: Pressable(
          scale: 0.95,
          child: Material(
            color: bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(roomy ? 18 : 14),
              side: isToday && !selected
                  ? BorderSide(color: scheme.primary, width: 1.6)
                  : BorderSide(
                      color: Colors.white.withValues(alpha: dark ? 0.08 : 0.8),
                    ),
            ),
            child: InkWell(
              onTap: onTap,
              customBorder: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(roomy ? 18 : 14),
              ),
              child: Padding(
                padding: EdgeInsets.all(roomy ? 8 : 3),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final scale = MediaQuery.textScalerOf(context);
                    final numH = scale.scale(roomy ? 18 : 16);
                    final chipH = scale.scale(14);
                    final fits = roomy
                        ? ((box.maxHeight - numH - 4) / chipH).floor()
                        : 0;
                    final hol = holidays.isEmpty ? null : holidays.first;
                    final slots = fits - (hol == null ? 0 : 1);
                    final show = list.length <= slots
                        ? list.length
                        : (slots - 1).clamp(0, 3);
                    final more = list.length - show;
                    return Column(
                      crossAxisAlignment: roomy
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: numH,
                          child: Align(
                            alignment: roomy
                                ? Alignment.centerLeft
                                : Alignment.center,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${date.day}',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: selected || special == null
                                      ? fg
                                      : outside
                                      ? special.withValues(alpha: 0.5)
                                      : special,
                                  fontWeight: selected || isToday
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (!roomy && (list.isNotEmpty || holidays.isNotEmpty))
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: selected
                                    ? fg
                                    : isHoliday
                                    ? holidayColor(context)
                                    : dot,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        if (roomy && hol != null && fits > 0)
                          SizedBox(
                            height: chipH,
                            width: double.infinity,
                            child: Text(
                              hol.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: selected ? fg : holidayColor(context),
                              ),
                            ),
                          ),
                        if (roomy) ...[
                          for (var i = 0; i < show && i < list.length; i++)
                            SizedBox(
                              height: chipH,
                              width: double.infinity,
                              child: Text(
                                list[i].task.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10.5,
                                  color: fg.withValues(alpha: 0.85),
                                  decoration:
                                      list[i].status == OccurrenceStatus.done
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                          if (more > 0 && show > 0 && slots > show)
                            SizedBox(
                              height: chipH,
                              child: Text(
                                '+$more more',
                                maxLines: 1,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: fg.withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
