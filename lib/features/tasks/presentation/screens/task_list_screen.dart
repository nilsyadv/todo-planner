import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/wallpaper.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/undo_popup.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../../categories/domain/category.dart';
import '../../../categories/presentation/providers/category_providers.dart';
import '../../domain/calendar.dart';
import '../../domain/task.dart';
import '../../../shell/presentation/home_shell.dart';
import '../../../../core/layout/responsive.dart';
import '../../../../core/providers/clock_provider.dart';
import '../providers/calendar_providers.dart';
import '../providers/task_providers.dart';
import '../widgets/reminder_permission_banner.dart';
import '../widgets/missed_tasks_banner.dart';
import 'task_detail_screen.dart';
import '../widgets/task_quick_actions.dart';
import '../widgets/task_tile.dart';

class TaskListScreen extends ConsumerStatefulWidget {
  const TaskListScreen({super.key});

  @override
  ConsumerState<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends ConsumerState<TaskListScreen> {
  bool _searching = false;

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(visibleTasksProvider);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final filter = ref.watch(taskFilterControllerProvider);
    final controller = ref.read(taskFilterControllerProvider.notifier);
    final byId = {for (final c in categories) c.id: c};

    final name = ref.watch(authControllerProvider).value?.firstName;
    final all = ref.watch(homeTasksProvider).value ?? const <Task>[];

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        tooltip: 'New task',
        onPressed: () {
          final day = ref.read(homeDayProvider);
          context.push(
            day == null
                ? '/tasks/new'
                : '/tasks/new?date=${day.toIso8601String()}',
          );
        },
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        bottom: false,
        child: _TwoPane(
          detail: const _DetailPane(),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                      child: Row(
                        children: [
                          const MenuButton(),
                          Expanded(
                            child: Text(
                              name == null ? "What's up?" : "What's up, $name!",
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Search',
                            icon: Icon(
                              _searching ? Icons.search_off : Icons.search,
                            ),
                            onPressed: () {
                              setState(() => _searching = !_searching);
                              if (!_searching) controller.setQuery('');
                            },
                          ),
                          IconButton(
                            tooltip: 'AI planner',
                            icon: const Icon(Icons.auto_awesome),
                            onPressed: () => context.push('/planner'),
                          ),
                        ],
                      ),
                    ),
                    if (_searching)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: TextField(
                          autofocus: true,
                          onChanged: controller.setQuery,
                          decoration: const InputDecoration(
                            hintText: 'Search tasks',
                            prefixIcon: Icon(Icons.search),
                            isDense: true,
                          ),
                        ),
                      ),
                    const ReminderPermissionBanner(),
                    const MissedTasksBanner(),
                    const _TodayCard(),
                    const _SectionLabel('Categories'),
                    _CategoryCards(
                      categories: categories,
                      all: all,
                      selectedId: filter.categoryId,
                      onSelected: controller.setCategory,
                    ),
                    _SectionLabel(
                      ref.watch(homeDayProvider) == null
                          ? 'Tasks'
                          : 'Tasks on ${DateFormat.MMMEd().format(ref.watch(homeDayResolvedProvider))}',
                      trailing: Wrap(
                        spacing: 8,
                        children: [
                          FilterChip(
                            label: const Text('No date'),
                            selected: filter.includeUndated,
                            visualDensity: VisualDensity.compact,
                            onSelected: controller.setIncludeUndated,
                          ),
                          FilterChip(
                            label: const Text('Completed'),
                            selected: filter.showCompleted,
                            visualDensity: VisualDensity.compact,
                            onSelected: controller.setShowCompleted,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ...tasks.when(
                loading: () => const [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
                error: (e, _) => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: Text('Something went wrong: $e')),
                  ),
                ],
                data: (list) => list.isEmpty
                    ? [
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: _EmptyState(
                            otherDay: ref.watch(homeDayProvider) != null,
                            filtered:
                                filter.query.isNotEmpty ||
                                filter.categoryId != null ||
                                !filter.showCompleted,
                          ),
                        ),
                      ]
                    : [_TaskList(tasks: list, categories: byId)],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The task list; on a wide screen (tablet, landscape) with the open task's
/// details next to it.
class _TwoPane extends StatelessWidget {
  const _TwoPane({required this.child, required this.detail});

  final Widget child;
  final Widget detail;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (!Responsive.isTwoPane(box.maxWidth)) return child;
        return Row(
          children: [
            Expanded(child: child),
            VerticalDivider(
              width: 1,
              color: Theme.of(context).colorScheme.outline
                  .withValues(alpha: 0.4),
            ),
            Expanded(child: detail),
          ],
        );
      },
    );
  }
}

/// Right-hand pane: the selected task's editor, or a hint.
class _DetailPane extends ConsumerWidget {
  const _DetailPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(selectedTaskProvider);
    if (id == null) return const TaskDetailPlaceholder();
    return TaskDetailScreen(
      key: ValueKey(id),
      taskId: id,
      embedded: true,
      onClosed: () => ref.read(selectedTaskProvider.notifier).select(null),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
      // Wrap: at a large font the chip drops below the label. Full width, or
      // the column would center it.
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              text.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// Horizontal cards: task count, name and a progress line per category.
class _CategoryCards extends StatelessWidget {
  const _CategoryCards({
    required this.categories,
    required this.all,
    required this.selectedId,
    required this.onSelected,
  });

  final List<Category> categories;
  final List<Task> all;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget card(String? id, String name, Color color, List<Task> tasks) {
      final done = tasks.where((t) => t.isDone).length;
      final selected = selectedId == id;
      return Semantics(
        button: true,
        selected: selected,
        label: '$name, ${tasks.length} tasks, $done done',
        child: Pressable(
          haptic: true,
          child: GestureDetector(
            onTap: () => onSelected(id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              width: 150,
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardSurface(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected ? color : Colors.transparent,
                  width: 1.6,
                ),
                boxShadow: [
                  BoxShadow(
                    color: cardShadow(context),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      tasks.length == 1 ? '1 task' : '${tasks.length} tasks',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: tasks.isEmpty ? 0 : done / tasks.length,
                        minHeight: 4,
                        color: color,
                        backgroundColor: scheme.onSurface.withValues(
                          alpha: 0.15,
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

    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(104).clamp(104, 230),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 4, 8, 8),
        children: [
          card(null, 'All', scheme.primary, all),
          for (final c in categories)
            card(c.id, c.name, Color(c.colorValue), [
              for (final t in all)
                if (t.categoryId == c.id) t,
            ]),
        ],
      ),
    );
  }
}

class _TaskList extends ConsumerWidget {
  const _TaskList({required this.tasks, required this.categories});

  final List<Task> tasks;
  final Map<String, Category> categories;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(taskRepositoryProvider);
    final wide = Responsive.isTwoPane(MediaQuery.sizeOf(context).width);

    /// Ticks a task. A repeating task completes just today's occurrence and
    /// moves on to the next one.
    Future<void> toggleDone(Task task, bool done) async {
      final occ = task.dueAt;
      if (task.isRecurring && done && occ != null) {
        await repo.completeOccurrence(task.id, occ);
        if (!context.mounted) return;
        showUndoPopup(
          context,
          message: 'Done for ${DateFormat.MMMd().format(occ)}',
          onUndo: () => repo.clearOccurrence(task.id, occ),
        );
      } else {
        await repo.setDone(task.id, done);
      }
    }

    Widget cell(BuildContext context, int i) {
      final task = tasks[i];
      return FadeSlideIn(
        index: i,
        key: ValueKey(task.id),
        child: Dismissible(
          key: ValueKey('dismiss-${task.id}'),
          // Swipe right = done, swipe left = delete (asks first), like iOS.
          direction: DismissDirection.horizontal,
          confirmDismiss: (direction) async {
            if (direction == DismissDirection.startToEnd) {
              HapticFeedback.mediumImpact();
              await toggleDone(task, !task.isDone);
              return false; // the card stays; its state changes
            }
            return confirmDelete(
              context,
              title: 'Delete this task?',
              message: task.title,
            );
          },
          background: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.only(left: 24),
            child: Icon(
              task.isDone ? Icons.undo : Icons.check_circle_outline,
              color: Theme.of(context).colorScheme.onPrimaryContainer,
            ),
          ),
          secondaryBackground: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            child: const Icon(Icons.delete_outline),
          ),
          onDismissed: (_) async {
            await repo.deleteTask(task.id);
            if (!context.mounted) return;
            showUndoPopup(
              context,
              message: 'Task deleted',
              onUndo: () => repo.restoreTask(task.id),
            );
          },
          child: TaskTile(
            inset: 0,
            verticalMargin: 0,
            task: task,
            category: categories[task.categoryId],
            selected: wide && ref.watch(selectedTaskProvider) == task.id,
            onTap: () {
              if (wide) {
                ref.read(selectedTaskProvider.notifier).select(task.id);
              } else {
                context.push('/tasks/${task.id}');
              }
            },
            onLongPress: () => showTaskQuickActions(context, ref, task),
            onToggleDone: (done) => toggleDone(task, done),
            onToggleStar: () => repo.setStarred(task.id, !task.isStarred),
          ),
        ),
      );
    }

    // As many columns as the width allows: 1 on a phone, more on a tablet.
    // One gap everywhere: the same space at the left and right edges, between
    // cards side by side and between rows.
    const gap = 12.0;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(gap + 4, 4, gap + 4, 96),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          // Beside the detail pane the list is half as wide: smaller tiles,
          // so a tablet still gets a grid.
          final columns = Responsive.columns(
            constraints.crossAxisExtent,
            minTile: wide ? 300 : 420,
          );
          final rows = (tasks.length / columns).ceil();
          return SliverList.builder(
            itemCount: rows,
            itemBuilder: (context, row) => Padding(
              padding: EdgeInsets.only(bottom: row == rows - 1 ? 0 : gap),
              child: columns == 1
                  ? cell(context, row)
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var c = 0; c < columns; c++) ...[
                          if (c > 0) const SizedBox(width: gap),
                          Expanded(
                            child: row * columns + c < tasks.length
                                ? cell(context, row * columns + c)
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.filtered, this.otherDay = false});

  final bool filtered;

  /// A day other than today is chosen in the week strip.
  final bool otherDay;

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
              filtered ? Icons.search_off : Icons.task_alt,
              size: 56,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              filtered
                  ? 'No matching tasks'
                  : (otherDay ? 'Nothing planned this day' : 'No tasks yet'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              filtered
                  ? 'Try another search or category.'
                  : (otherDay
                        ? 'Tap + to add a task for this day.'
                        : 'Tap + to add your first task.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (!filtered && !otherDay) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => context.push('/library?tab=templates'),
                icon: const Icon(Icons.dashboard_customize_outlined),
                label: const Text('Start from a template'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Today at a glance: a progress ring and a strip of the next seven days.
class _TodayCard extends ConsumerWidget {
  const _TodayCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = ref.watch(todayProvider);
    final day = ref.watch(homeDayResolvedProvider);
    final isToday = day == today;
    final entries = ref
        .watch(
          entriesForRangeProvider(
            day,
            DateTime(day.year, day.month, day.day + 1),
          ),
        )
        .value;
    final stat = DayStat.of(day, entries ?? const []);
    final planned = stat.done + stat.open;
    final done = stat.done;
    final ratio = planned == 0 ? 0.0 : done / planned;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Material(
        color: cardSurface(context),
        shape: cardShape(context, radius: 22),
        elevation: 6,
        shadowColor: cardShadow(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 56,
                    height: 56,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: ratio,
                            strokeWidth: 6,
                            strokeCap: StrokeCap.round,
                            backgroundColor: scheme.onSurface.withValues(
                              alpha: 0.12,
                            ),
                          ),
                        ),
                        Text(
                          '${(ratio * 100).round()}%',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat.MMMMEEEEd().format(day),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          planned == 0
                              ? (isToday
                                    ? 'Nothing scheduled today'
                                    : 'Nothing scheduled this day')
                              : done == planned
                              ? 'All $planned done. Nice work!'
                              : '$done of $planned done · ${planned - done} to go',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: _DayPill(
                        day: DateTime(today.year, today.month, today.day + i),
                        isToday: i == 0,
                        selected:
                            DateTime(today.year, today.month, today.day + i) ==
                            day,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayPill extends ConsumerWidget {
  const _DayPill({
    required this.day,
    required this.isToday,
    required this.selected,
  });

  final DateTime day;
  final bool isToday;

  /// The day the list below shows.
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: DateFormat.MMMMEEEEd().format(day),
      child: Pressable(
        haptic: true,
        scale: 0.92,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          // Stays on this page: the list below switches to that day.
          onTap: () => ref.read(homeDayProvider.notifier).select(day),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? scheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              // Today keeps a ring when another day is chosen.
              border: isToday && !selected
                  ? Border.all(color: scheme.primary, width: 1.5)
                  : null,
            ),
            child: ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      DateFormat.E().format(day), // Mon, Tue, ...
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: selected
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${day.day}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: selected ? scheme.onPrimary : null,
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
  }
}
