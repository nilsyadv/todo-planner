import '../../../../core/theme/harmonize.dart';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter/services.dart';

import '../../../../core/theme/wallpaper.dart';
import '../../../../core/widgets/pressable.dart';

import '../../../categories/domain/category.dart';
import '../../domain/task.dart';

String formatDue(Task task) {
  final due = task.dueAt;
  if (due == null) return '';
  final date = DateFormat.MMMd().format(due);
  return task.hasDueTime ? '$date, ${DateFormat.jm().format(due)}' : date;
}

Color priorityColor(Priority p, ColorScheme scheme) => switch (p) {
  Priority.none => scheme.outline,
  Priority.low => harmonize(Colors.green, scheme),
  Priority.medium => harmonize(Colors.orange, scheme),
  Priority.high => scheme.error,
};

class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.category,
    required this.onTap,
    required this.onToggleDone,
    required this.onToggleStar,
    this.onLongPress,
    this.selected = false,
    this.inset = 16,
    this.verticalMargin = 5,
  });

  final Task task;
  final Category? category;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggleDone;
  final VoidCallback onToggleStar;

  /// Long press: the quick actions menu.
  final VoidCallback? onLongPress;

  /// The task open in the tablet's detail pane.
  final bool selected;

  /// Side margin; smaller when tiles sit side by side in a grid.
  final double inset;

  /// Space above and below the card. The task list sets 0 and spaces the
  /// cards itself, so every gap is the same.
  final double verticalMargin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final overdue = task.isOverdue(DateTime.now());
    final cat = category;

    final details = <Widget>[
      if (task.dueAt != null)
        _Meta(
          icon: Icons.schedule,
          text: formatDue(task),
          color: overdue ? scheme.error : scheme.onSurfaceVariant,
        ),
      if (task.isRecurring)
        _Meta(
          icon: Icons.repeat,
          text: task.repeat?.describe() ?? 'Repeats',
          color: scheme.onSurfaceVariant,
        ),
      if (task.reminders.isNotEmpty)
        _Meta(
          icon: Icons.notifications_none,
          text: '${task.reminders.length}',
          color: scheme.onSurfaceVariant,
        ),
      if (cat != null)
        _Meta(
          icon: Icons.circle,
          iconSize: 10,
          text: cat.name,
          color: harmonize(Color(cat.colorValue), scheme),
        ),
      if (task.subtasks.isNotEmpty)
        _Meta(
          icon: Icons.checklist,
          text: '${task.doneSubtaskCount}/${task.subtasks.length}',
          color: scheme.onSurfaceVariant,
        ),
    ];

    // Every card has the same height (it grows only with the system font
    // size), so a list or grid of tasks lines up.
    final scaler = MediaQuery.textScalerOf(context);
    final tileHeight = scaler.scale(88);
    final detailHeight = scaler.scale(18);

    final barColor = cat != null
        ? harmonize(Color(cat.colorValue), scheme)
        : priorityColor(task.priority, scheme);

    return Pressable(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: inset,
          vertical: verticalMargin,
        ),
        child: Material(
          color: cardSurface(context),
          shape: selected
              ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: scheme.primary, width: 2),
                )
              : cardShape(context),
          elevation: 6,
          shadowColor: cardShadow(context),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress == null
                ? null
                : () {
                    HapticFeedback.mediumImpact();
                    onLongPress!();
                  },
            child: SizedBox(
              height: tileHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(width: 6),
                  Checkbox(
                    shape: const CircleBorder(),
                    value: task.isDone,
                    side: BorderSide(color: barColor, width: 2),
                    onChanged: (v) {
                      HapticFeedback.lightImpact();
                      onToggleDone(v ?? false);
                    },
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              decoration: task.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: task.isDone
                                  ? scheme.onSurfaceVariant
                                  : null,
                            ),
                          ),
                          if (details.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              // One line; what does not fit is cut (the task
                              // page shows everything).
                              child: SizedBox(
                                height: detailHeight,
                                child: ClipRect(
                                  child: Wrap(
                                    spacing: 12,
                                    runSpacing: 4,
                                    children: details,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: task.isStarred ? 'Remove star' : 'Star task',
                    icon: Icon(
                      task.isStarred ? Icons.star : Icons.star_border,
                      color: task.isStarred
                          ? harmonize(
                              Colors.amber,
                              Theme.of(context).colorScheme,
                            )
                          : null,
                    ),
                    onPressed: onToggleStar,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({
    required this.icon,
    required this.text,
    required this.color,
    this.iconSize = 14,
  });

  final IconData icon;
  final String text;
  final Color color;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: iconSize, color: color),
        const SizedBox(width: 4),
        // Flexible + ellipsis: long text (a custom repeat, a long category
        // name) must shrink on a narrow screen or with a large system font.
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
