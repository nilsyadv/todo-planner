import '../../goals/domain/goal.dart';
import '../../habits/domain/habit.dart';
import '../../tasks/domain/progress.dart';

enum InsightKind { goal, late, tooMuch, weekday, habit, good }

/// One thing worth knowing, and where to act on it.
class Insight {
  const Insight(this.kind, this.title, this.detail, [this.route]);

  final InsightKind kind;
  final String title;
  final String detail;

  /// Page that helps; null = nothing to open.
  final String? route;
}

const _weekdays = [
  'Mondays',
  'Tuesdays',
  'Wednesdays',
  'Thursdays',
  'Fridays',
  'Saturdays',
  'Sundays',
];

String _pct(double r) => '${(r * 100).round()}%';

/// What stands out, most useful first. Only says what the numbers show, and
/// stays quiet when there are too few of them. Pure.
List<Insight> progressInsights({
  required ProgressStats stats,
  required int overdue,
  required List<GoalStatus> goals,
  required List<Habit> habits,
  required Map<String, Set<String>> habitDoneDays,
  required DateTime today,
  int max = 3,
}) {
  final out = <Insight>[];
  final start = DateTime(today.year, today.month, today.day);
  DateTime back(int days) =>
      DateTime(start.year, start.month, start.day - days);

  final behind = [
    for (final g in goals)
      if (g.pace == GoalPace.behind) g,
  ]..sort((a, b) => a.ratio.compareTo(b.ratio));
  if (behind.isNotEmpty) {
    final g = behind.first;
    out.add(
      Insight(
        InsightKind.goal,
        '"${g.goal.title}" is behind',
        g.advice,
        '/goals/${g.goal.id}',
      ),
    );
  }

  if (overdue > 0) {
    out.add(
      Insight(
        InsightKind.late,
        overdue == 1
            ? '1 task slipped past its day'
            : '$overdue tasks slipped past their day',
        'Give them a new day on the calendar',
        '/calendar',
      ),
    );
  }

  // Full days only: today is not over.
  final past = [
    for (final d in stats.year)
      if (d.day.isBefore(start) && d.planned > 0) d,
  ];

  final recent = past.where((d) => !d.day.isBefore(back(14))).toList();
  if (recent.length >= 5) {
    final planned =
        recent.fold<int>(0, (a, d) => a + d.planned) / recent.length;
    final done = recent.fold<int>(0, (a, d) => a + d.done) / recent.length;
    final p = planned.round(), n = done.round();
    if (n >= 1 && n < p && done / planned < 0.7) {
      out.add(
        Insight(
          InsightKind.tooMuch,
          'You plan about $p tasks a day and finish $n',
          'Plan $n, and move the rest to another day',
        ),
      );
    }
  }

  final planned = List.filled(7, 0), done = List.filled(7, 0);
  for (final d in past.where((d) => !d.day.isBefore(back(56)))) {
    planned[d.day.weekday - 1] += d.planned;
    done[d.day.weekday - 1] += d.done;
  }
  final allPlanned = planned.fold<int>(0, (a, b) => a + b);
  if (allPlanned > 0) {
    final average = done.fold<int>(0, (a, b) => a + b) / allPlanned;
    int? worst;
    double rate(int i) => done[i] / planned[i];
    for (var i = 0; i < 7; i++) {
      if (planned[i] < 5) continue;
      if (worst == null || rate(i) < rate(worst)) worst = i;
    }
    if (worst != null && rate(worst) <= average - 0.2) {
      out.add(
        Insight(
          InsightKind.weekday,
          '${_weekdays[worst]} are your hardest days',
          '${_pct(rate(worst))} done, against ${_pct(average)} on average',
        ),
      );
    }
  }

  (Habit, double)? weak;
  for (final h in habits) {
    if (h.createdAt.isAfter(back(14))) continue;
    final r = computeHabitStats(
      h,
      habitDoneDays[h.id] ?? const {},
      today,
    ).rate30;
    if (r < 0.5 && (weak == null || r < weak.$2)) weak = (h, r);
  }
  if (weak != null) {
    out.add(
      Insight(
        InsightKind.habit,
        '${weak.$1.name}: ${_pct(weak.$2)} in the last 30 days',
        'A smaller version or fewer days may stick better',
        '/habits',
      ),
    );
  }

  if (out.isEmpty && stats.currentStreak >= 3) {
    out.add(
      Insight(
        InsightKind.good,
        stats.currentStreak == stats.bestStreak
            ? 'Your longest streak yet: ${stats.currentStreak} days'
            : '${stats.currentStreak} days in a row',
        'Nothing is late and no goal is behind',
      ),
    );
  }
  return out.take(max).toList();
}
