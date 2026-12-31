import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/clock_provider.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/providers/category_providers.dart';
import '../../review/domain/weekly_review.dart' show formatFocus;
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_providers.dart';
import '../../shell/presentation/top_nav.dart';
import '../../tasks/domain/calendar.dart' show startOfWeek;
import '../domain/pomodoro.dart';
import 'focus_providers.dart';
import 'focus_widgets.dart';

/// Every saved timer, one week at a time. Wide: a stack of
/// blocks per day, and the timers of the chosen day. Narrow: a list per day.
class FocusHistoryScreen extends ConsumerStatefulWidget {
  const FocusHistoryScreen({super.key});

  @override
  ConsumerState<FocusHistoryScreen> createState() => _FocusHistoryScreenState();
}

class _FocusHistoryScreenState extends ConsumerState<FocusHistoryScreen> {
  /// Weeks back from this one.
  int _back = 0;

  /// 0 = Monday; null = today, or the last day with a timer.
  int? _day;

  void _shift(int by) => setState(() {
    _back += by;
    _day = null;
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final today = ref.watch(todayProvider);
    final thisWeek = startOfWeek(today);
    final monday = DateTime(
      thisWeek.year,
      thisWeek.month,
      thisWeek.day - 7 * _back,
    );
    final loaded = ref.watch(focusWeekProvider(monday)).value;
    final sessions = loaded ?? const <FocusSession>[];
    final byDay = [
      for (var i = 0; i < 7; i++)
        [
          for (final s in sessions)
            if (s.startedAt.weekday == i + 1) s,
        ],
    ];
    String nameOf(int i) =>
        _back == 0 && i == today.weekday - 1 ? 'Today' : weekdayNames[i];
    final last = byDay.lastIndexWhere((x) => x.isNotEmpty);
    final day =
        _day ?? (_back == 0 ? today.weekday - 1 : (last < 0 ? 0 : last));

    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final wide = MediaQuery.sizeOf(context).width / scale >= 900;
    final sunday = DateTime(monday.year, monday.month, monday.day + 6);
    final week = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Previous week',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => _shift(1),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${DateFormat.MMMd().format(monday)} to '
              '${(sunday.month == monday.month ? DateFormat.d() : DateFormat.MMMd()).format(sunday)}',
              style: t.textTheme.titleSmall,
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Next week',
          icon: const Icon(Icons.chevron_right),
          onPressed: _back == 0 ? null : () => _shift(-1),
        ),
      ],
    );
    final title = Row(
      children: [
        IconButton(
          tooltip: 'Back to the timer',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => context.go(
            GoRouterState.of(context).uri.replace(path: '/pomodoro').toString(),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(child: PageTitle('Focus history')),
      ],
    );
    const gap = SizedBox(height: 14);
    final where = _WhereCard(sessions: sessions);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            if (wide)
              MainPageHeader(left: title, right: week)
            else ...[
              title,
              const SizedBox(height: 8),
              Row(
                children: [
                  Flexible(child: week),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      formatFocus(sessions.fold(0, (a, s) => a + s.seconds)),
                      textAlign: TextAlign.end,
                      style: t.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ],
            gap,
            if (loaded != null && sessions.isEmpty)
              const FocusPanel(
                title: 'No timers this week',
                children: [
                  FocusNote('Timers of one minute or more are kept here.'),
                ],
              )
            else if (wide) ...[
              _WeekStacks(
                monday: monday,
                byDay: byDay,
                day: day,
                onDay: (i) => setState(() => _day = i),
              ),
              gap,
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 2,
                      child: FocusDayCard(
                        name: nameOf(day),
                        sessions: byDay[day],
                        range: true,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: where),
                  ],
                ),
              ),
            ] else ...[
              for (var i = 6; i >= 0; i--)
                if (byDay[i].isNotEmpty) ...[
                  FocusDayCard(name: nameOf(i), sessions: byDay[i]),
                  gap,
                ],
              if (sessions.isNotEmpty) where,
            ],
          ],
        ),
      ),
    );
  }
}

/// A stack per day: one block per timer, first at the bottom, as high as it
/// was long. Hollow = stopped early. Tap a day for its list.
class _WeekStacks extends ConsumerWidget {
  const _WeekStacks({
    required this.monday,
    required this.byDay,
    required this.day,
    required this.onDay,
  });

  final DateTime monday;
  final List<List<FocusSession>> byDay;
  final int day;
  final ValueChanged<int> onDay;

  static const _height = 244.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final on = t.colorScheme.onPrimary;
    final soft = on.withValues(alpha: 0.78);
    final all = [for (final d in byDay) ...d];
    final cats = ref.watch(categoriesProvider).value ?? const <Category>[];
    final light = on.computeLuminance() > 0.5;
    // Readable on the dark card.
    Color tone(String? id) {
      final h = HSLColor.fromColor(focusCategory(context, cats, id).color);
      return h
          .withLightness(
            light
                ? h.lightness.clamp(0.60, 0.72)
                : h.lightness.clamp(0.3, 0.45),
          )
          .toColor();
    }

    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final goal =
        (ref.watch(appSettingsControllerProvider).value ?? const AppSettings())
            .focusGoalMinutes *
        60;
    final totals = [
      for (final d in byDay) d.fold<int>(0, (a, s) => a + s.seconds),
    ];
    final top = totals.fold<int>(goal, (a, b) => b > a ? b : a);
    double high(int seconds) => _height * seconds / top;
    final label = 22 * scale, foot = 36 * scale, axis = 64 * scale;
    // Lines every 1, 2 or 4 hours, not on top of the goal line.
    final step = 3600 * (top <= 3 * 3600 ? 1 : (top <= 7 * 3600 ? 2 : 4));
    final lines = [
      for (var h = step; h <= top; h += step)
        if ((high(h) - high(goal)).abs() > 24 * scale) h,
    ];
    final finished = all.where((s) => !s.stoppedEarly).length;

    Widget swatch(String label, Color color, {bool hollow = false}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 12,
          decoration: BoxDecoration(
            color: hollow ? null : color,
            border: Border.all(color: color, width: 2),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.textTheme.bodyMedium?.copyWith(color: on),
          ),
        ),
      ],
    );

    return Material(
      color: t.colorScheme.primary,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 24,
                runSpacing: 8,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 14,
                    children: [
                      Text(
                        formatFocus(all.fold(0, (a, s) => a + s.seconds)),
                        style: t.textTheme.headlineMedium?.copyWith(
                          color: on,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${timerCount(all.length)}, $finished finished',
                        style: t.textTheme.bodyMedium?.copyWith(color: soft),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 20,
                    runSpacing: 6,
                    children: [
                      for (final c in focusByCategory(all))
                        swatch(
                          focusCategory(context, cats, c.key).name,
                          tone(c.key),
                        ),
                      if (finished < all.length)
                        swatch('Stopped early', soft, hollow: true),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: label + _height + 7 + foot + 4,
              child: Stack(
                children: [
                  for (final h in [...lines, goal])
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: foot + 11 + high(h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ExcludeSemantics(
                            child: Text(
                              h == goal
                                  ? 'Goal ${shortFocus(h)}'
                                  : shortFocus(h),
                              maxLines: 1,
                              style: t.textTheme.bodySmall?.copyWith(
                                color: soft,
                              ),
                            ),
                          ),
                          if (h == goal)
                            SizedBox(
                              height: 2,
                              width: double.infinity,
                              child: CustomPaint(
                                painter: DashPainter(
                                  on.withValues(alpha: 0.45),
                                ),
                              ),
                            )
                          else
                            Container(
                              height: 1,
                              color: on.withValues(alpha: 0.12),
                            ),
                        ],
                      ),
                    ),
                  Positioned.fill(
                    left: 12 + axis,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, list) in byDay.indexed) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: _day(
                              context,
                              i,
                              list,
                              total: totals[i],
                              high: high,
                              tone: tone,
                              label: label,
                              foot: foot,
                              scale: scale,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _day(
    BuildContext context,
    int i,
    List<FocusSession> list, {
    required int total,
    required double Function(int seconds) high,
    required Color Function(String? category) tone,
    required double label,
    required double foot,
    required double scale,
  }) {
    final t = Theme.of(context);
    final on = t.colorScheme.onPrimary;
    final soft = on.withValues(alpha: 0.78);
    final card = t.colorScheme.primary;
    return Semantics(
      button: true,
      selected: i == day,
      label:
          '${weekdayNames[i]}, ${timerCount(list.length)}, '
          '${formatFocus(total)}',
      child: ExcludeSemantics(
        child: Material(
          // Opaque, so that the lines stay behind the chosen day.
          color: i == day
              ? Color.alphaBlend(on.withValues(alpha: 0.12), card)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onDay(i),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: label,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        list.isEmpty ? 'No timers' : shortFocus(total),
                        style: t.textTheme.titleSmall?.copyWith(
                          color: list.isEmpty ? soft : on,
                        ),
                      ),
                    ),
                  ),
                  for (final s in list.reversed)
                    _tile(
                      context,
                      s,
                      height: high(s.seconds),
                      color: tone(s.categoryId),
                      ink: s.stoppedEarly ? on : card,
                      scale: scale,
                    ),
                  Container(
                    height: 4,
                    margin: const EdgeInsets.only(top: 3),
                    decoration: BoxDecoration(
                      color: on.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  SizedBox(
                    height: foot,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text.rich(
                          TextSpan(
                            text: weekdayNames[i].substring(0, 3),
                            style: t.textTheme.titleSmall?.copyWith(color: on),
                            children: [
                              TextSpan(
                                text:
                                    '  ${DateFormat.MMMd().format(DateTime(monday.year, monday.month, monday.day + i))}',
                                style: t.textTheme.bodyMedium?.copyWith(
                                  color: soft,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Start time and task, as far as they fit into the block.
  Widget _tile(
    BuildContext context,
    FocusSession s, {
    required double height,
    required Color color,
    required Color ink,
    required double scale,
  }) {
    final t = Theme.of(context);
    final style = t.textTheme.bodySmall?.copyWith(color: ink, height: 1.25);
    Widget line(String text, [FontWeight? weight]) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style?.copyWith(fontWeight: weight),
    );
    final gap = height > 8 ? 3.0 : height / 4;
    final room = (height - gap - 4) / scale;
    return Container(
      height: height - gap,
      margin: EdgeInsets.only(top: gap),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: s.stoppedEarly ? t.colorScheme.primary : color,
        border: Border.all(color: color, width: height > 8 ? 2 : height / 4),
        borderRadius: BorderRadius.circular(height > 20 ? 9 : height / 3),
      ),
      child: room < 16
          ? null
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                line(DateFormat.jm().format(s.startedAt), FontWeight.w700),
                if (room >= 31) line(s.title ?? 'No task'),
              ],
            ),
    );
  }
}

/// Focus time per category, and the hours that work best.
class _WhereCard extends ConsumerWidget {
  const _WhereCard({required this.sessions});

  final List<FocusSession> sessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final cats = ref.watch(categoriesProvider).value ?? const <Category>[];
    final split = focusByCategory(sessions);
    final total = split.fold<int>(0, (a, e) => a + e.value);
    final best = bestFocusHours(sessions);
    String at(int h) => DateFormat.j().format(DateTime(2026, 1, 1, h % 24));
    return FocusPanel(
      title: 'Where your focus goes',
      children: [
        for (final e in split) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  focusCategory(context, cats, e.key).name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatFocus(e.value),
                    style: t.textTheme.titleSmall,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : e.value / total,
              minHeight: 8,
              color: focusCategory(context, cats, e.key).color,
              backgroundColor: t.colorScheme.onSurface.withValues(alpha: 0.07),
            ),
          ),
        ],
        if (best != null) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: t.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'You focus best from ${at(best.hour)} to ${at(best.hour + 2)}',
                  style: t.textTheme.titleSmall?.copyWith(
                    color: t.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${best.count} of ${timerCount(sessions.length)} started then.',
                  style: t.textTheme.bodyMedium?.copyWith(
                    color: t.colorScheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
