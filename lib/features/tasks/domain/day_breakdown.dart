import 'calendar.dart';

/// Done / planned count of one life area (category) on a day.
class AreaStat {
  const AreaStat({
    required this.categoryId,
    required this.done,
    required this.planned,
  });

  /// Null = tasks without a category.
  final String? categoryId;
  final int done;
  final int planned;

  double get ratio => planned == 0 ? 0 : done / planned;
}

/// Splits one day's entries by category, biggest area first. Skipped entries
/// never count as planned (same rule as [DayStat]).
List<AreaStat> breakdownByCategory(Iterable<DayEntry> entries) {
  final done = <String?, int>{};
  final planned = <String?, int>{};
  for (final e in entries) {
    if (e.status == OccurrenceStatus.skipped) continue;
    final id = e.task.categoryId;
    planned[id] = (planned[id] ?? 0) + 1;
    if (e.status == OccurrenceStatus.done) done[id] = (done[id] ?? 0) + 1;
  }
  final out = [
    for (final id in planned.keys)
      AreaStat(categoryId: id, done: done[id] ?? 0, planned: planned[id] ?? 0),
  ]..sort((a, b) => b.planned.compareTo(a.planned));
  return out;
}
