import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/popup.dart';
import '../../../core/theme/harmonize.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../categories/domain/category.dart';
import '../../categories/presentation/providers/category_providers.dart';
import '../../review/domain/weekly_review.dart' show formatFocus;
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_providers.dart';
import '../../tasks/presentation/widgets/status_colors.dart';
import '../domain/pomodoro.dart';

const weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// "1 h 40" or "25 min": for small places.
String shortFocus(int seconds) {
  final m = (seconds / 60).round();
  if (m < 60) return '$m min';
  return '${m ~/ 60} h${m % 60 == 0 ? '' : ' ${(m % 60).toString().padLeft(2, '0')}'}';
}

String timerCount(int n) => n == 1 ? '1 timer' : '$n timers';

/// White card with a title and something small on its right.
class FocusPanel extends StatelessWidget {
  const FocusPanel({
    super.key,
    required this.title,
    this.trailing,
    required this.children,
  });

  final String title;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return InnerCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: t.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  Flexible(child: trailing!),
                ],
              ],
            ),
          ),
          const SizedBox(height: 4),
          ...children,
        ],
      ),
    );
  }
}

/// Muted text for the right side of a [FocusPanel] and for notes.
class FocusNote extends StatelessWidget {
  const FocusNote(this.text, {super.key, this.small = false});

  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Text(
      text,
      style: (small ? t.textTheme.bodySmall : t.textTheme.bodyMedium)?.copyWith(
        color: t.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// The colour and name of a session's category.
({Color color, String name}) focusCategory(
  BuildContext context,
  List<Category> all,
  String? id,
) {
  final scheme = Theme.of(context).colorScheme;
  final c = all.where((x) => x.id == id).firstOrNull;
  return c == null
      ? (color: scheme.onSurfaceVariant, name: 'No category')
      : (color: harmonize(Color(c.colorValue), scheme), name: c.name);
}

/// One saved timer: start, task, category, how it ended and how long it was.
class FocusSessionRow extends ConsumerWidget {
  const FocusSessionRow(this.session, {super.key, this.range = false});

  final FocusSession session;

  /// Also show when it ended.
  final bool range;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final muted = t.colorScheme.onSurfaceVariant;
    final cats = ref.watch(categoriesProvider).value ?? const <Category>[];
    final c = focusCategory(context, cats, session.categoryId);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final at = DateFormat.jm();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: (range ? 150 : 66) * (scale > 1.3 ? 1.2 : scale),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                range
                    ? '${at.format(session.startedAt)} to '
                          '${at.format(session.endedAt)}'
                    : at.format(session.startedAt),
                style: t.textTheme.bodyMedium?.copyWith(color: muted),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 6,
            height: 34,
            decoration: BoxDecoration(
              color: session.stoppedEarly ? null : c.color,
              border: Border.all(color: c.color, width: 1.5),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.title ?? 'No task',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.titleSmall,
                ),
                Text(
                  [
                    c.name,
                    if (session.plannedSeconds != null)
                      session.stoppedEarly ? 'stopped early' : 'finished',
                  ].join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 72),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                shortFocus(session.seconds),
                style: t.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Focus time of each day of the week against the daily goal. Tap a day to
/// see its timers.
class FocusWeekCard extends ConsumerWidget {
  const FocusWeekCard({
    super.key,
    required this.sessions,
    required this.day,
    required this.onDay,
  });

  final List<FocusSession> sessions;

  /// 0 = Monday.
  final int day;
  final ValueChanged<int> onDay;

  static const _height = 150.0;

  Future<void> _editGoal(BuildContext context, WidgetRef ref, int now) async {
    final picked = await showPopup<int>(
      context,
      builder: (popup) => Popup(
        title: 'Focus goal for a day',
        children: [
          for (final m in {
            30,
            60,
            90,
            120,
            180,
            240,
            300,
            now,
          }.toList()..sort())
            PopupOption(
              title: shortFocus(m * 60),
              selected: m == now,
              onTap: () => Navigator.of(popup).pop(m),
            ),
        ],
      ),
    );
    if (picked == null) return;
    await ref
        .read(appSettingsControllerProvider.notifier)
        .setFocusGoalMinutes(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final muted = t.colorScheme.onSurfaceVariant;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final settings =
        ref.watch(appSettingsControllerProvider).value ?? const AppSettings();
    final goal = settings.focusGoalMinutes * 60;
    final days = focusByWeekday(sessions);
    final top = days.fold<int>(goal, (a, b) => b > a ? b : a);
    final name = 20 * scale;
    final card = t.brightness == Brightness.dark
        ? Colors.transparent
        : Colors.white;

    return FocusPanel(
      title: 'This week',
      trailing: Align(
        alignment: Alignment.centerRight,
        child: FocusNote(formatFocus(days.fold(0, (a, b) => a + b))),
      ),
      children: [
        SizedBox(
          height: 20 * scale + 6 + _height + 6 + name,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: name + 6 + _height * goal / top,
                child: SizedBox(
                  height: 2,
                  child: CustomPaint(
                    painter: DashPainter(muted.withValues(alpha: 0.45)),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, s) in days.indexed)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: i == day,
                        label: '${weekdayNames[i]}, ${formatFocus(s)}',
                        child: ExcludeSemantics(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => onDay(i),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (s >= 60)
                                  SizedBox(
                                    height: 20 * scale,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      // Hides the goal line behind it.
                                      child: ColoredBox(
                                        color: card,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 3,
                                          ),
                                          child: Text(
                                            shortFocus(s),
                                            style: t.textTheme.bodySmall,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 4),
                                Container(
                                  width: 26,
                                  height: s < 60
                                      ? 4
                                      : (_height * s / top).clamp(6, _height),
                                  decoration: BoxDecoration(
                                    color: s < 60
                                        ? t.colorScheme.onSurface.withValues(
                                            alpha: 0.10,
                                          )
                                        : i == day
                                        ? upcomingColor
                                        : t.colorScheme.primary,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(6),
                                      bottom: Radius.circular(3),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                SizedBox(
                                  height: name,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      weekdayNames[i].substring(0, 3),
                                      style: t.textTheme.bodySmall?.copyWith(
                                        color: i == day ? null : muted,
                                        fontWeight: i == day
                                            ? FontWeight.w800
                                            : null,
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
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            onPressed: () => _editGoal(context, ref, settings.focusGoalMinutes),
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: Text('Goal: ${shortFocus(goal)} a day'),
          ),
        ),
      ],
    );
  }
}

/// A dashed line across.
class DashPainter extends CustomPainter {
  const DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, 1), Offset(x + 5, 1), p);
    }
  }

  @override
  bool shouldRepaint(DashPainter old) => old.color != color;
}

/// The timers of one day.
class FocusDayCard extends StatelessWidget {
  const FocusDayCard({
    super.key,
    required this.name,
    required this.sessions,
    this.link = false,
    this.range = false,
  });

  /// "Today" or a weekday.
  final String name;
  final List<FocusSession> sessions;

  /// On the timer page: the latest few, and a way to the whole history.
  final bool link;
  final bool range;

  static const _short = 5;

  @override
  Widget build(BuildContext context) {
    final total = sessions.fold<int>(0, (a, s) => a + s.seconds);
    final shown = link && sessions.length > _short
        ? sessions.sublist(sessions.length - _short)
        : sessions;
    final hidden = sessions.length - shown.length;
    return FocusPanel(
      title: link ? "$name's timers" : name,
      trailing: Align(
        alignment: Alignment.centerRight,
        child: link
            ? TextButton(
                // The address keeps the task of the timer below.
                onPressed: () => context.go(
                  GoRouterState.of(context).uri
                      .replace(path: '/pomodoro/history')
                      .toString(),
                ),
                child: const Text('See all history'),
              )
            : FocusNote(
                sessions.isEmpty
                    ? ''
                    : '${timerCount(sessions.length)}, ${shortFocus(total)}',
              ),
      ),
      children: [
        if (sessions.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: FocusNote('No timers on this day.'),
          ),
        if (hidden > 0) FocusNote('$hidden earlier', small: true),
        for (final s in shown) FocusSessionRow(s, range: range),
        if (link) ...[
          const SizedBox(height: 8),
          const FocusNote('Every timer over 1 minute is saved.', small: true),
        ],
      ],
    );
  }
}
