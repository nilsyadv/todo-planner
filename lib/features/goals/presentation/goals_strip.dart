import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/soft_ui.dart';
import '../domain/goal.dart';
import 'goal_providers.dart';
import 'goal_widgets.dart';

/// This month's goals in one slim row on the Today page: the ones that need
/// a push first.
class GoalsStrip extends ConsumerWidget {
  const GoalsStrip({super.key});

  static const _max = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final today = ref.watch(todayProvider);
    final name = DateFormat.MMMM().format(today);
    final all = ref.watch(monthGoalsProvider(monthKey(today)));
    if (all == null) return const SizedBox.shrink();
    int rank(GoalPace p) => switch (p) {
      GoalPace.behind => 0,
      GoalPace.empty => 1,
      GoalPace.onTrack => 2,
      _ => 3,
    };
    final goals = [...all]
      ..sort((a, b) => rank(a.pace).compareTo(rank(b.pace)));
    final reached = all.where((g) => g.pace == GoalPace.reached).length;
    final wide = MediaQuery.sizeOf(context).width >= 932;

    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          all.isEmpty ? 'No goal for $name yet' : '$name goals',
          style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          all.isEmpty
              ? 'Pick one thing to reach this month'
              : '$reached of ${all.length} reached',
          style: t.textTheme.bodyMedium?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    final open = TextButton(
      onPressed: () => context.go('/goals'),
      child: Text(all.isEmpty ? 'Set a goal' : 'Month plan'),
    );

    Widget mini(GoalStatus g) => InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.push('/goals/${g.goal.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    g.goal.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.labelLarge,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 0,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        g.pace == GoalPace.empty
                            ? 'No steps yet'
                            : '${goalNumber(g.done)}/${goalNumber(g.total)}',
                        style: t.textTheme.bodyMedium?.copyWith(
                          color: t.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            GoalBar(g, height: 8),
          ],
        ),
      ),
    );

    return InnerCard(
      radius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: wide
          ? Row(
              children: [
                if (all.isEmpty)
                  Expanded(child: head)
                else ...[
                  Flexible(child: head),
                  for (final g in goals.take(_max)) ...[
                    const SizedBox(width: 18),
                    Expanded(child: mini(g)),
                  ],
                ],
                const SizedBox(width: 12),
                open,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: head),
                    Flexible(child: open),
                  ],
                ),
                for (final g in goals.take(_max)) ...[
                  const SizedBox(height: 6),
                  mini(g),
                ],
              ],
            ),
    );
  }
}
