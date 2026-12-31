import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/popup.dart';
import '../../../core/widgets/date_time_popup.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/theme/harmonize.dart';
import '../../../core/widgets/soft_ui.dart';
import '../../daylog/domain/day_log.dart';
import '../../daylog/presentation/day_log_providers.dart';
import '../../habits/domain/habit.dart';
import '../../habits/presentation/habit_providers.dart';
import '../../tasks/presentation/widgets/status_colors.dart'
    show doneColor, lateColor, upcomingColor;
import '../domain/day_plan.dart';
import 'home_screen.dart' show clockLabel;

export '../../daylog/domain/day_log.dart' show mlPerGlass;

const waterColor = Color(0xFF4FA3E0);

/// Text and icons on the lime [doneColor], on every theme.
const inkOnLime = Color(0xFF151A3B);

String hoursLabel(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

String litres(int glasses) => litresOf(glasses);

/// The white card every Today panel uses: title, an optional short note and
/// an optional button on one line, then the content.
class HomePanel extends StatelessWidget {
  const HomePanel({
    super.key,
    required this.title,
    required this.child,
    this.meta,
    this.trailing,
  });

  final String title;
  final String? meta;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return InnerCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Flexible(
                  flex: 2,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (meta != null)
                        Flexible(
                          child: Text(
                            meta!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.textTheme.bodyMedium?.copyWith(
                              color: t.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ?trailing,
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

/// Small text link for a panel's top-right corner.
class PanelLink extends StatelessWidget {
  const PanelLink(this.text, {super.key, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      textStyle: Theme.of(context).textTheme.labelLarge
          ?.copyWith(fontWeight: FontWeight.w600),
    ),
    child: Text(text),
  );
}

DayLog todayLogOf(WidgetRef ref) =>
    ref.watch(todayLogProvider).value ??
    DayLog(day: dayKey(ref.watch(todayProvider)));

// ------------------------------------------------------------------ water

/// Glasses you should have had by [now] to stay on pace: the goal spread
/// from 8 AM to 8 PM.
int waterExpectedBy(DateTime now, int goal) {
  final m = now.hour * 60 + now.minute;
  final k = ((m - 8 * 60) / (12 * 60)).clamp(0.0, 1.0);
  return (goal * k).floor();
}

/// One of the three check-ins at the bottom of the Today page.
class _CheckIn extends StatelessWidget {
  const _CheckIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => InnerCard(
    radius: 24,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72),
      child: Center(child: child),
    ),
  );
}

/// Text and its button side by side; the button goes below when there is
/// little room (large fonts, narrow cards).
class _TextAndAction extends StatelessWidget {
  const _TextAndAction({required this.text, required this.action});

  final Widget text, action;

  @override
  Widget build(BuildContext context) {
    // Not a LayoutBuilder: the wide row measures its cards' own height,
    // which a LayoutBuilder cannot answer. Three cards share a wide row.
    final screen = MediaQuery.sizeOf(context).width;
    final width = screen >= 932 ? (screen - 60) / 3 - 40 : screen - 72;
    if (width / MediaQuery.textScalerOf(context).scale(1) < 230) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          text,
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(fit: BoxFit.scaleDown, child: action),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: text),
        const SizedBox(width: 12),
        action,
      ],
    );
  }
}

/// Bold line + muted line, the text part of a check-in.
class _CheckInText extends StatelessWidget {
  const _CheckInText(this.title, this.sub, {this.subColor});

  final String title, sub;
  final Color? subColor;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          sub,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.textTheme.bodyMedium?.copyWith(
            color: subColor ?? t.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class WaterCard extends ConsumerWidget {
  const WaterCard({super.key, required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = todayLogOf(ref);
    final repo = ref.read(dayLogRepositoryProvider);
    final key = dayKey(ref.watch(todayProvider));
    final alert = waterAlert(now, log.water, log.waterGoal);
    final behind = waterExpectedBy(now, log.waterGoal) - log.water;
    final left = log.waterGoal - log.water;
    final hint = left <= 0
        ? 'Goal reached. Well done!'
        : alert
        ? '${litres(left)} still to drink today'
        : behind > 0
        ? '${litres(behind)} behind. Time for a sip'
        : log.water == 0
        ? 'Start with a glass'
        : 'On track';

    void add(int glasses) =>
        repo.setWater(key, (log.water + glasses).clamp(0, maxGlasses));

    return _CheckIn(
      child: _TextAndAction(
        text: Tooltip(
          message: 'Change the water goal',
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _editGoal(context, repo, key, log.waterGoal),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _CheckInText(
                  'Water: ${litres(log.water)} of ${litres(log.waterGoal)}',
                  hint,
                  subColor: alert ? Theme.of(context).colorScheme.error : null,
                ),
                const SizedBox(height: 8),
                ExcludeSemantics(
                  child: Row(
                    children: [
                      for (var i = 0; i < log.waterGoal; i++)
                        Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            height: 9,
                            margin: EdgeInsets.only(left: i == 0 ? 0 : 2),
                            decoration: BoxDecoration(
                              color: i < log.water
                                  ? waterColor
                                  : waterColor.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        action: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'One glass less',
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              onPressed: log.water == 0 ? null : () => add(-1),
              icon: const Icon(CupertinoIcons.minus),
            ),
            const SizedBox(width: 4),
            Tooltip(
              message: 'Add a glass',
              child: _PillButton(
                '+$mlPerGlass ml',
                color: waterColor,
                onTap: log.water >= maxGlasses ? null : () => add(1),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editGoal(
    BuildContext context,
    DayLogRepository repo,
    String key,
    int goal,
  ) async {
    var value = goal;
    final saved = await showPopup<int>(
      context,
      builder: (popup) => StatefulBuilder(
        builder: (popup, setState) => Popup(
          title: 'Daily water goal',
          main: FilledButton(
            onPressed: () => Navigator.pop(popup, value),
            child: const Text('Save'),
          ),
          children: [
            PopupStepper(
              value: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  litres(value),
                  style: Theme.of(popup).textTheme.displaySmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              note: '$value glasses of $mlPerGlass ml',
              onLess: value <= 1 ? null : () => setState(() => value--),
              onMore: value >= 20 ? null : () => setState(() => value++),
            ),
          ],
        ),
      ),
    );
    if (saved != null) await repo.setWaterGoal(key, saved);
  }
}

/// Tinted pill button of a check-in; [filled] is the main action.
class _PillButton extends StatelessWidget {
  const _PillButton(
    this.label, {
    required this.onTap,
    this.color,
    this.filled = false,
  });

  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: filled
            ? scheme.primary
            : (color ?? upcomingColor).withValues(alpha: 0.18),
        foregroundColor: filled ? scheme.onPrimary : scheme.onSurface,
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        textStyle: Theme.of(context).textTheme.labelLarge
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}

// ------------------------------------------------------------------ sleep

/// Wake-up in the morning, last night's sleep during the day, wind-down in
/// the evening. Before 4 AM a wind-down counts for the evening before.
class SleepCard extends ConsumerWidget {
  const SleepCard({super.key, required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final repo = ref.read(dayLogRepositoryProvider);
    final log = todayLogOf(ref);
    final key = dayKey(today);
    final lastKey = dayKey(DateTime(today.year, today.month, today.day - 1));
    final bedLast =
        (ref.watch(weekLogsProvider).value ?? const {})[lastKey]?.bedMinutes;
    final wake = log.wakeMinutes, bed = log.bedMinutes;
    final nowMin = minutesOf(now);

    Future<void> pick(
      String help,
      int initial,
      Future<void> Function(int) save,
    ) async {
      final m = await pickTime(context, title: help, minutes: initial);
      if (m != null) await save(m);
    }

    Future<void> pickWake() =>
        pick('Woke up', wake ?? nowMin, (m) => repo.setWake(key, m));
    Future<void> pickBedLast() => pick(
      'Bedtime last night',
      bedLast ?? defaultBedMinutes,
      (m) => repo.setBed(lastKey, m),
    );
    Future<void> pickBed() => pick(
      'Wind-down today',
      bed ?? defaultBedMinutes,
      (m) => repo.setBed(key, m),
    );

    /// Every time of the day in one place, to change or clear.
    Future<void> edit() => showPopup<void>(
      context,
      builder: (popup) {
        Widget row(
          IconData icon,
          String label,
          int? value,
          Future<void> Function() change,
          Future<void> Function() clear,
        ) => PopupRow(
          icon: icon,
          title: label,
          value: value == null ? 'Not set' : clockLabel(value),
          trailing: value == null
              ? null
              : IconButton(
                  tooltip: 'Clear $label',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.transparent,
                  ),
                  icon: const Icon(CupertinoIcons.xmark, size: 16),
                  onPressed: () {
                    Navigator.pop(popup);
                    clear();
                  },
                ),
          onTap: () {
            Navigator.pop(popup);
            change();
          },
        );
        return Popup(
          title: 'Sleep times',
          children: [
            row(
              CupertinoIcons.moon_zzz,
              'Bedtime last night',
              bedLast,
              pickBedLast,
              () => repo.setBed(lastKey, null),
            ),
            row(
              CupertinoIcons.sunrise,
              'Woke up',
              wake,
              pickWake,
              () => repo.setWake(key, null),
            ),
            row(
              CupertinoIcons.moon,
              'Wind-down today',
              bed,
              pickBed,
              () => repo.setBed(key, null),
            ),
          ],
        );
      },
    );

    final String title, sub, action;
    final VoidCallback onTap;
    var main = false;
    final slept = sleepMinutes(bedLast, wake);
    if (now.hour < 4 && wake == null && bedLast == null) {
      title = 'Still up?';
      sub = 'Logs your bedtime for last night';
      action = 'Going to bed';
      onTap = () => repo.setBed(lastKey, nowMin);
      main = true;
    } else if (bed != null) {
      title = 'Wound down at ${clockLabel(bed)}';
      sub = slept == null ? 'Good night' : 'Slept ${hoursLabel(slept)} before';
      action = 'Edit';
      onTap = edit;
    } else if (nowMin >= closeFromMinutes) {
      title = 'Wind-down at ${clockLabel(defaultBedMinutes)}';
      final sleep = sleepMinutes(defaultBedMinutes, wake);
      sub = sleep == null
          ? 'Tap when you stop for the day'
          : 'About ${hoursLabel(sleep)} until ${clockLabel(wake!)}';
      action = 'Start now';
      onTap = () => repo.setBed(key, nowMin);
      main = true;
    } else if (wake == null) {
      title = 'When did you wake up?';
      sub = 'Starts your sleep log';
      action = 'Set time';
      onTap = pickWake;
    } else if (slept == null) {
      title = 'Woke up at ${clockLabel(wake)}';
      sub = 'Bedtime last night?';
      action = 'Add';
      onTap = pickBedLast;
    } else {
      title = 'Slept ${hoursLabel(slept)}';
      sub = '${clockLabel(bedLast!)} to ${clockLabel(wake)}';
      action = 'Edit';
      onTap = edit;
    }

    return _CheckIn(
      child: _TextAndAction(
        text: _CheckInText(title, sub),
        action: _PillButton(action, onTap: onTap, filled: main),
      ),
    );
  }
}

// ------------------------------------------------------------------- mood

const moods = <(String, IconData)>[
  ('Awful', Icons.sentiment_very_dissatisfied_outlined),
  ('Low', Icons.sentiment_dissatisfied_outlined),
  ('Okay', Icons.sentiment_neutral_outlined),
  ('Good', Icons.sentiment_satisfied_outlined),
  ('Great', Icons.sentiment_very_satisfied_outlined),
];

class MoodCard extends ConsumerWidget {
  const MoodCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final mood = todayLogOf(ref).mood;
    final repo = ref.read(dayLogRepositoryProvider);
    final key = dayKey(ref.watch(todayProvider));
    return _CheckIn(
      child: Row(
        children: [
          for (final (i, (label, icon)) in moods.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Tooltip(
                message: 'Mood: $label',
                child: Semantics(
                  button: true,
                  selected: mood == i + 1,
                  child: Material(
                    color: mood == i + 1
                        ? doneColor
                        : t.colorScheme.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      // Tapping the chosen face again clears it.
                      onTap: () =>
                          repo.setMood(key, mood == i + 1 ? null : i + 1),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Column(
                          children: [
                            Icon(
                              icon,
                              size: 26,
                              color: mood == i + 1 ? inkOnLime : null,
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                style: t.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: mood == i + 1 ? inkOnLime : null,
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
            ),
          ],
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- habits

/// Daily routine shown on Home, matched to a habit by name (created on the
/// first tick): name, target, icon, colour, lower-case name prefix.
const routineHabits = <(String, String, IconData, int, String)>[
  ('Meditation', '20 min', CupertinoIcons.moon_stars, 0xFF7C8CF2, 'meditat'),
  ('Reading', '30 min – 1 hour', CupertinoIcons.book, 0xFFE8A13A, 'read'),
  ('Writing', '30 min – 1 hour', CupertinoIcons.pencil, 0xFFD46A9A, 'writ'),
  (
    'Walking',
    '30 min · 1,500 steps',
    Icons.directions_walk,
    0xFF3E9C5A,
    'walk',
  ),
];

/// Suggested times (minutes after midnight) by the same name prefix; Writing
/// has none. Only a hint on the day line until the person plans them.
const routineTimes = <String, int>{
  'meditat': 9 * 60,
  'walk': 17 * 60 + 30,
  'read': 20 * 60 + 30,
};

Habit? _match(List<Habit> all, String prefix) =>
    all.where((h) => h.name.toLowerCase().startsWith(prefix)).firstOrNull;

/// Suggested times of the routine habits not ticked yet today.
Map<String, int> habitIdeas(WidgetRef ref) {
  final key = dayKey(ref.watch(todayProvider));
  final all = ref.watch(habitsProvider).value ?? const <Habit>[];
  final doneDays = ref.watch(habitDoneDaysProvider).value ?? const {};
  final out = <String, int>{};
  for (final (name, _, _, _, prefix) in routineHabits) {
    final at = routineTimes[prefix];
    final h = _match(all, prefix);
    if (at == null || (h != null && (doneDays[h.id]?.contains(key) ?? false))) {
      continue;
    }
    out[h?.name ?? name] = at;
  }
  return out;
}

class HabitsTodayCard extends ConsumerWidget {
  const HabitsTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final key = dayKey(today);
    final all = ref.watch(habitsProvider).value ?? const <Habit>[];
    final doneDays = ref.watch(habitDoneDaysProvider).value ?? const {};
    final repo = ref.read(habitRepositoryProvider);

    int streakOf(Habit h) =>
        computeHabitStats(h, doneDays[h.id] ?? const {}, today).current;

    final rows = <Widget>[];
    final used = <String>{};
    var done = 0, count = 0;
    for (final (name, target, icon, color, prefix) in routineHabits) {
      final h = _match(all, prefix);
      if (h != null) used.add(h.id);
      final isDone = h != null && (doneDays[h.id]?.contains(key) ?? false);
      count++;
      if (isDone) done++;
      rows.add(
        _HabitRow(
          name: h?.name ?? name,
          target: target,
          icon: icon,
          color: Color(h?.colorValue ?? color),
          done: isDone,
          streak: h == null ? 0 : streakOf(h),
          onToggle: (v) async {
            final id =
                h?.id ?? await repo.createHabit(name: name, colorValue: color);
            await repo.setDone(id, key, v);
          },
        ),
      );
    }
    for (final h in all) {
      if (used.contains(h.id) || !h.scheduledOn(today)) continue;
      final isDone = doneDays[h.id]?.contains(key) ?? false;
      count++;
      if (isDone) done++;
      rows.add(
        _HabitRow(
          name: h.name,
          icon: CupertinoIcons.repeat,
          color: Color(h.colorValue),
          done: isDone,
          streak: streakOf(h),
          onToggle: (v) => repo.setDone(h.id, key, v),
        ),
      );
    }

    return HomePanel(
      title: 'Habits',
      meta: '$done of $count done',
      trailing: PanelLink('All', onTap: () => context.go('/habits')),
      child: Column(children: rows),
    );
  }
}

/// The round tick box of task and habit rows.
class TickCircle extends StatelessWidget {
  const TickCircle({super.key, required this.done, this.late = false});

  final bool done, late;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: done ? doneColor : Colors.transparent,
      border: done
          ? null
          : Border.all(
              color: late ? lateColor : Theme.of(context).colorScheme.outline,
              width: 2,
            ),
    ),
    child: done ? const Icon(Icons.check, size: 17, color: inkOnLime) : null,
  );
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({
    required this.name,
    required this.icon,
    required this.color,
    required this.done,
    required this.streak,
    required this.onToggle,
    this.target,
  });

  final String name;
  final String? target;
  final IconData icon;
  final Color color;
  final bool done;
  final int streak;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = harmonize(color, t.colorScheme);
    return Semantics(
      button: true,
      checked: done,
      label: [name, ?target, if (streak > 0) 'streak $streak'].join(', '),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onToggle(!done),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 9),
          child: ExcludeSemantics(
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.withValues(alpha: 0.14),
                  ),
                  child: Icon(icon, size: 21, color: c),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          decoration: done ? TextDecoration.lineThrough : null,
                          color: done
                              ? t.colorScheme.onSurfaceVariant
                              : t.colorScheme.onSurface,
                        ),
                      ),
                      if (target != null)
                        Text(
                          target!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.textTheme.bodySmall?.copyWith(
                            color: t.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (streak > 0) ...[
                  Icon(
                    CupertinoIcons.flame_fill,
                    size: 14,
                    color: streak >= 3
                        ? const Color(0xFFFF8A3D)
                        : t.colorScheme.outline,
                  ),
                  const SizedBox(width: 2),
                  Text('$streak', style: t.textTheme.labelMedium),
                ],
                const SizedBox(width: 10),
                TickCircle(done: done),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
