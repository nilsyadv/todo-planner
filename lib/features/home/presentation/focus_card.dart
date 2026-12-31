import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../categories/presentation/providers/category_providers.dart';
import '../../goals/domain/goal.dart';
import '../../goals/presentation/goal_providers.dart';
import '../../goals/presentation/goal_widgets.dart';
import '../../tasks/domain/calendar.dart';
import '../../tasks/domain/quick_add.dart';
import '../../tasks/domain/reschedule.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../../tasks/presentation/reminder_permission_helper.dart';
import '../../tasks/presentation/widgets/status_colors.dart' show doneColor;
import '../../tasks/presentation/widgets/task_quick_actions.dart';
import '../domain/day_plan.dart';
import 'home_cards.dart';
import 'home_screen.dart';

/// The big dark card of the Today page. It follows the day: plan the first
/// task, do the next one, or close the day (see [DayStage]).
class FocusCard extends ConsumerWidget {
  const FocusCard({super.key, required this.now, this.fill = false});

  final DateTime now;

  /// The card has a fixed height (beside other cards): buttons go to the
  /// bottom.
  final bool fill;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = todayEntries(ref);
    final gap = fill
        ? const Expanded(child: SizedBox(height: 20))
        : const SizedBox(height: 20);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primary,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: switch (dayStage(now, entries)) {
          DayStage.plan => _Plan(now: now, gap: gap),
          DayStage.next => _Next(
            now: now,
            entry: nextEntry(now, entries)!,
            gap: gap,
          ),
          DayStage.clear => _Clear(entries: entries, gap: gap),
          DayStage.close => _Close(entries: entries, gap: gap),
        },
      ),
    );
  }
}

/// Small coloured line, big headline, muted text.
class _Head extends StatelessWidget {
  const _Head({this.eyebrow, required this.title, this.text});

  final String? eyebrow, text;
  final String title;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final on = t.colorScheme.onPrimary;
    // Lime reads on a dark card only.
    final accent = on.computeLuminance() > 0.5 ? doneColor : on;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              eyebrow!,
              style: t.textTheme.titleSmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        Text(
          title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: t.textTheme.headlineMedium?.copyWith(
            color: on,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            height: 1.18,
          ),
        ),
        if (text != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              text!,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: t.textTheme.bodyLarge?.copyWith(
                color: on.withValues(alpha: 0.80),
              ),
            ),
          ),
      ],
    );
  }
}

class _Main extends StatelessWidget {
  const _Main(this.label, {required this.onTap, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onTap,
    style: FilledButton.styleFrom(
      backgroundColor: doneColor,
      foregroundColor: inkOnLime,
      minimumSize: const Size(0, 56),
      textStyle: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    ),
  );
}

class _Side extends StatelessWidget {
  const _Side(this.label, {required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final on = Theme.of(context).colorScheme.onPrimary;
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: on.withValues(alpha: 0.12),
        foregroundColor: on,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: Theme.of(context).textTheme.labelLarge
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

/// One tap logs an activity as done now.
class QuickLog extends ConsumerWidget {
  const QuickLog({super.key, this.onDark = false});

  final bool onDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final on = t.colorScheme.onPrimary;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (label, icon) in quickActivities)
          ActionChip(
            visualDensity: VisualDensity.compact,
            avatar: Icon(
              icon,
              size: 15,
              color: onDark ? on : t.colorScheme.onSurface,
            ),
            label: Text(label),
            tooltip: 'Log $label as done',
            // Opaque on purpose: a chip paints the light canvas colour below
            // its own colour, which would show through.
            backgroundColor: onDark
                ? Color.alphaBlend(
                    on.withValues(alpha: 0.12),
                    t.colorScheme.primary,
                  )
                : Color.alphaBlend(
                    t.colorScheme.primary.withValues(alpha: 0.06),
                    t.colorScheme.surface,
                  ),
            labelStyle: t.textTheme.labelLarge?.copyWith(
              color: onDark ? on : t.colorScheme.onSurface,
            ),
            onPressed: () => _log(context, ref, label),
          ),
      ],
    );
  }

  Future<void> _log(BuildContext context, WidgetRef ref, String title) async {
    final repo = ref.read(taskRepositoryProvider);
    final n = DateTime.now();
    // The card may be replaced once the task exists: show the message on
    // the page's navigator.
    final host = Navigator.of(context, rootNavigator: true).context;
    final id = await repo.createTask(
      TaskDraft(
        title: title,
        dueAt: DateTime(n.year, n.month, n.day, n.hour, n.minute),
        hasDueTime: true,
      ),
    );
    await repo.setDone(id, true);
    if (!host.mounted) return;
    await showUndoPopup(
      host,
      message: 'Logged "$title"',
      onUndo: () => repo.deleteTask(id),
    );
  }
}

class _LogLine extends StatelessWidget {
  const _LogLine();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Did something already? Log it',
          style: t.textTheme.bodyMedium?.copyWith(
            color: t.colorScheme.onPrimary.withValues(alpha: 0.80),
          ),
        ),
        const SizedBox(height: 8),
        const QuickLog(onDark: true),
      ],
    );
  }
}

// ------------------------------------------------------------------- plan

class _Plan extends ConsumerStatefulWidget {
  const _Plan({required this.now, required this.gap});

  final DateTime now;
  final Widget gap;

  @override
  ConsumerState<_Plan> createState() => _PlanState();
}

class _PlanState extends ConsumerState<_Plan> {
  final _text = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Adds what was typed, understanding dates and times like the New task
  /// page ("Call the bank at 3pm"); without a date it is for today.
  Future<void> _add() async {
    if (_text.text.trim().isEmpty || _saving) return;
    _saving = true;
    final r = parseQuickAdd(_text.text, DateTime.now());
    final draft = TaskDraft(
      title: r.title,
      dueAt: r.dueAt ?? ref.read(todayProvider),
      hasDueTime: r.hasTime,
      repeat: r.repeat,
      priority: r.priority ?? Priority.none,
      reminderOffsets: r.hasTime ? const [0] : const [],
    );
    final repo = ref.read(taskRepositoryProvider);
    try {
      final asking = ensureReminderPermission(ref, draft);
      await repo.createTask(draft);
      await asking;
    } finally {
      _saving = false;
    }
    if (!mounted) return;
    _text.clear();
    // Still on this card: the task went to another day.
    if (r.dueAt != null) {
      await showNoticePopup(context, 'Added "${r.title}"');
    }
  }

  /// Turns the suggested habit times into tasks (with a reminder).
  Future<void> _planHabits(Map<String, int> ideas) async {
    final repo = ref.read(taskRepositoryProvider);
    final day = ref.read(todayProvider);
    final host = Navigator.of(context, rootNavigator: true).context;
    final drafts = [
      for (final MapEntry(key: name, value: m) in ideas.entries)
        TaskDraft(
          title: name,
          dueAt: DateTime(day.year, day.month, day.day, m ~/ 60, m % 60),
          hasDueTime: true,
          reminderOffsets: const [0],
        ),
    ];
    final asking = ensureReminderPermission(ref, drafts.first);
    final ids = [for (final d in drafts) await repo.createTask(d)];
    await asking;
    if (!host.mounted) return;
    await showUndoPopup(
      host,
      message:
          'Added ${ids.length} habit ${ids.length == 1 ? 'time' : 'times'}',
      onUndo: () async {
        for (final id in ids) {
          await repo.deleteTask(id);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final on = t.colorScheme.onPrimary;
    final nowMin = minutesOf(widget.now);
    final ideas = {
      for (final e in habitIdeas(ref).entries)
        if (e.value > nowMin) e.key: e.value,
    };

    Widget start(IconData icon, String title, String sub, VoidCallback onTap) =>
        Material(
          color: on.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              child: Row(
                children: [
                  Icon(icon, size: 22, color: on),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: t.textTheme.titleSmall?.copyWith(
                            color: on,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          sub,
                          style: t.textTheme.bodySmall?.copyWith(
                            color: on.withValues(alpha: 0.80),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

    final steps = stepsForToday(
      ref.watch(goalStatusesProvider) ?? const [],
      ref.watch(todayProvider),
    );
    final starts = [
      if (steps.isNotEmpty)
        start(
          CupertinoIcons.flag,
          'Your goals',
          '${steps.length} ${steps.length == 1 ? 'step' : 'steps'} ready',
          () => doToday(context, ref, steps),
        ),
      if (ideas.isNotEmpty)
        start(
          CupertinoIcons.sun_max,
          'Habit times',
          'Put them on the day',
          () => _planHabits(ideas),
        ),
      start(
        CupertinoIcons.square_grid_2x2,
        'A template',
        'Ready-made lists',
        () => context.go('/library?tab=templates'),
      ),
      start(
        CupertinoIcons.sparkles,
        'Plan with AI',
        'Describe your goal',
        () => context.push('/planner'),
      ),
    ];
    final wide = MediaQuery.sizeOf(context).width >= 700;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Head(
          title: 'What matters most today?',
          text: 'Add one thing. Type a time and the reminder sets itself.',
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _text,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _add(),
          style: t.textTheme.titleMedium?.copyWith(color: inkOnLime),
          decoration: InputDecoration(
            counterText: '',
            hintText: 'Call the bank at 3pm',
            hintStyle: t.textTheme.titleMedium?.copyWith(
              color: const Color(0xFF5D6180),
              fontWeight: FontWeight.w400,
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 20,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none,
            ),
            suffixIcon: Padding(
              padding: const EdgeInsets.all(6),
              child: IconButton(
                tooltip: 'Add task',
                onPressed: _add,
                style: IconButton.styleFrom(
                  backgroundColor: doneColor,
                  foregroundColor: inkOnLime,
                  fixedSize: const Size(56, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(CupertinoIcons.plus),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const _LogLine(),
        widget.gap,
        Text(
          'Or start from',
          style: t.textTheme.bodyMedium?.copyWith(
            color: on.withValues(alpha: 0.80),
          ),
        ),
        const SizedBox(height: 8),
        if (wide)
          Row(
            children: [
              for (final (i, w) in starts.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: w),
              ],
            ],
          )
        else
          for (final (i, w) in starts.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            w,
          ],
      ],
    );
  }
}

// ------------------------------------------------------------------- next

class _Next extends ConsumerWidget {
  const _Next({required this.now, required this.entry, required this.gap});

  final DateTime now;
  final DayEntry entry;
  final Widget gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = entry.task;
    final category = (ref.watch(categoriesProvider).value ?? const [])
        .where((c) => c.id == task.categoryId)
        .firstOrNull
        ?.name;
    final late = entry.isTimed && entry.at.isBefore(now);
    final wait = entry.at.difference(now).inMinutes;
    final eyebrow = !entry.isTimed
        ? 'Next, any time today'
        : late
        ? 'Waiting since ${clockLabel(minutesOf(entry.at))}'
        : wait < 1
        ? 'Now'
        : 'Next, in ${hoursLabel(wait)}';
    final facts = [
      if (entry.isTimed) clockLabel(minutesOf(entry.at)),
      ?category,
    ].join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => context.push('/tasks/${task.id}'),
          child: _Head(
            eyebrow: eyebrow,
            title: task.title,
            text: [
              if (facts.isNotEmpty) facts,
              if (!late && task.reminders.isNotEmpty) 'Reminder is on',
            ].join('\n').nullIfEmpty,
          ),
        ),
        gap,
        _Main(
          'Mark done',
          icon: Icons.check,
          onTap: () => toggleEntry(ref, entry),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _Side(
                'Start focus',
                onTap: () => context.go('/pomodoro?task=${task.id}'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Side(
                task.isRecurring ? 'Skip today' : 'Later',
                onTap: () => task.isRecurring
                    ? _skip(context, ref, entry)
                    : showTaskQuickActions(context, ref, task),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

Future<void> _skip(BuildContext context, WidgetRef ref, DayEntry e) async {
  final repo = ref.read(taskRepositoryProvider);
  final host = Navigator.of(context, rootNavigator: true).context;
  await repo.skipOccurrence(e.task.id, e.at);
  if (!host.mounted) return;
  await showUndoPopup(
    host,
    message: 'Skipped for today',
    onUndo: () => repo.clearOccurrence(e.task.id, e.at),
  );
}

// ------------------------------------------------------------------ clear

class _Clear extends ConsumerWidget {
  const _Clear({required this.entries, required this.gap});

  final List<DayEntry> entries;
  final Widget gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _Head(
        eyebrow: 'All done',
        title: 'Nothing left for today',
        text: 'Enjoy the free time, or add one more thing.',
      ),
      gap,
      _Main(
        'Add a task',
        icon: Icons.add,
        onTap: () => newTask(context, ref.read(todayProvider)),
      ),
    ],
  );
}

// ------------------------------------------------------------------ close

class _Close extends ConsumerWidget {
  const _Close({required this.entries, required this.gap});

  final List<DayEntry> entries;
  final Widget gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    final planned = entries
        .where((e) => e.status != OccurrenceStatus.skipped)
        .length;
    final done = entries.where((e) => e.status == OccurrenceStatus.done).length;
    final open = [
      for (final e in entries)
        if (e.status == OccurrenceStatus.open) e,
    ];
    if (open.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Head(
            eyebrow: planned == 0 ? null : '$done of $planned done',
            title: planned == 0 ? 'A quiet day' : 'Everything is settled',
            text: 'Pick the first thing for tomorrow and rest.',
          ),
          const SizedBox(height: 16),
          const _LogLine(),
          gap,
          _Main('Plan tomorrow', onTap: () => newTask(context, tomorrow)),
        ],
      );
    }
    final e = open.first;
    final task = e.task;
    final repo = ref.read(taskRepositoryProvider);
    final host = Navigator.of(context, rootNavigator: true).context;

    Future<void> move() async {
      final before = TaskDraft.fromTask(task);
      await repo.updateTask(
        task.id,
        before.copyWith(dueAt: moveToDay(task, tomorrow)),
      );
      if (!host.mounted) return;
      await showUndoPopup(
        host,
        message: 'Moved to tomorrow',
        onUndo: () => repo.updateTask(task.id, before),
      );
    }

    Future<void> drop() async {
      await repo.deleteTask(task.id);
      if (!host.mounted) return;
      await showUndoPopup(
        host,
        message: 'Task deleted',
        onUndo: () => repo.restoreTask(task.id),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(
          eyebrow: '$done of $planned done',
          title: open.length == 1
              ? 'One task left to settle'
              : '${open.length} tasks left to settle',
          // The buttons below are about this one.
          text:
              '${open.length == 1 ? '' : 'First: '}${task.title}'
              '${e.isTimed ? ', due at ${clockLabel(minutesOf(e.at))}' : ''}',
        ),
        const SizedBox(height: 16),
        const _LogLine(),
        gap,
        if (task.isRecurring) ...[
          _Main(
            'Mark done',
            icon: Icons.check,
            onTap: () => toggleEntry(ref, e),
          ),
          const SizedBox(height: 10),
          _Side('Skip today', onTap: () => _skip(context, ref, e)),
        ] else ...[
          _Main('Move to tomorrow', onTap: move),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _Side('Mark done', onTap: () => toggleEntry(ref, e)),
              ),
              const SizedBox(width: 10),
              Expanded(child: _Side('Delete', onTap: drop)),
            ],
          ),
        ],
      ],
    );
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}
