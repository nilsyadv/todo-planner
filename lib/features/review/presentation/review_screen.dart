import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../dashboard/presentation/wellness_cards.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../../core/theme/wallpaper.dart';
import '../../tasks/domain/calendar.dart';
import '../domain/weekly_review.dart';
import 'review_providers.dart';

/// "How was my week": done, missed, best day, habits, focus time.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  int _weeksBack = 0;

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final thisWeek = startOfWeek(today);
    final start = DateTime(
      thisWeek.year,
      thisWeek.month,
      thisWeek.day - 7 * _weeksBack,
    );
    final review = ref.watch(weeklyReviewProvider(start));
    final f = DateFormat.MMMd();
    final end = DateTime(start.year, start.month, start.day + 6);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly review'),
        actions: [
          IconButton(
            tooltip: 'Copy summary',
            icon: const Icon(Icons.copy_all_outlined),
            onPressed: review.hasValue
                ? () async {
                    await Clipboard.setData(
                      ClipboardData(text: review.requireValue.toText()),
                    );
                    if (!context.mounted) return;
                    showNoticePopup(context, 'Summary copied');
                  }
                : null,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous week',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(() => _weeksBack++),
                ),
                Expanded(
                  child: Text(
                    _weeksBack == 0
                        ? 'This week · ${f.format(start)} - ${f.format(end)}'
                        : '${f.format(start)} - ${f.format(end)}',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Next week',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _weeksBack == 0
                      ? null
                      : () => setState(() => _weeksBack--),
                ),
              ],
            ),
          ),
          Expanded(
            child: review.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Something went wrong: $e')),
              data: (r) => _Body(review: r),
            ),
          ),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.review});

  final WeeklyReview review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (review.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Nothing planned this week.',
            style: theme.textTheme.titleMedium,
          ),
        ),
      );
    }

    Widget card(String title, String value, {String? sub}) => Container(
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(
        color: cardSurface(context),
        shape: cardShape(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (sub != null)
            Text(
              sub,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );

    final day = review.bestDay;
    final maxDone = review.doneByDay.fold<int>(1, (a, b) => b > a ? b : a);
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _Cell(
              child: card(
                'Done',
                '${review.completed} of ${review.planned}',
                sub: review.rate == null
                    ? null
                    : '${(review.rate! * 100).round()}% of the plan',
              ),
            ),
            _Cell(
              child: card(
                'Missed',
                '${review.missed}',
                sub: review.missed == 0 ? 'Nothing slipped' : 'Open and past',
              ),
            ),
            _Cell(
              child: card(
                'Best day',
                day == null
                    ? '–'
                    : DateFormat.EEEE().format(
                        review.weekStart.add(Duration(days: day)),
                      ),
                sub: day == null ? null : '${review.doneByDay[day]} done',
              ),
            ),
            _Cell(child: card('Most done in', review.topCategory ?? '–')),
            if (review.habitsScheduled > 0)
              _Cell(
                child: card(
                  'Habits',
                  '${review.habitsDone} of ${review.habitsScheduled}',
                  sub: 'ticked',
                ),
              ),
            if (review.focusSeconds > 0)
              _Cell(
                child: card('Focus time', formatFocus(review.focusSeconds)),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text('Done per day', style: theme.textTheme.titleSmall),
        const SizedBox(height: 10),
        SizedBox(
          height: 120,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Semantics(
                    label: '${letters[i]}: ${review.doneByDay[i]} done',
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          '${review.doneByDay[i]}',
                          style: theme.textTheme.labelSmall,
                        ),
                        const SizedBox(height: 2),
                        Container(
                          height: 6 + 70 * review.doneByDay[i] / maxDone,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: i == day
                                ? scheme.primary
                                : scheme.primary.withValues(alpha: 0.35),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(letters[i], style: theme.textTheme.labelSmall),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const WaterWeekCard(),
        const SizedBox(height: 12),
        const RhythmWeekCard(),
      ],
    );
  }
}

/// Two cells per row on a phone, more when there is room.
class _Cell extends StatelessWidget {
  const _Cell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, _) {
      final width = MediaQuery.sizeOf(context).width;
      final perRow = width >= 900 ? 4 : 2;
      final usable = (width >= 900 ? 720 : width) - 32 - 10 * (perRow - 1);
      return SizedBox(width: usable / perRow, child: child);
    },
  );
}
