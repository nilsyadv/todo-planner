import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../domain/calendar.dart';
import '../../domain/progress.dart';
import 'task_providers.dart';

part 'calendar_providers.g.dart';

enum CalendarViewMode { day, week, month }

class CalendarState {
  const CalendarState({required this.mode, required this.selectedDay});

  final CalendarViewMode mode;
  final DateTime selectedDay;

  CalendarState copyWith({CalendarViewMode? mode, DateTime? selectedDay}) =>
      CalendarState(
        mode: mode ?? this.mode,
        selectedDay: selectedDay ?? this.selectedDay,
      );
}

@riverpod
class CalendarController extends _$CalendarController {
  @override
  CalendarState build() => CalendarState(
    mode: CalendarViewMode.month,
    selectedDay: ref.read(todayProvider),
  );

  void setMode(CalendarViewMode mode) => state = state.copyWith(mode: mode);

  void selectDay(DateTime day) =>
      state = state.copyWith(selectedDay: dateOnly(day));

  void goToday() => selectDay(ref.read(todayProvider));

  /// Moves by one page of the current view: a day, a week or a month.
  void step(int direction) {
    final d = state.selectedDay;
    final next = switch (state.mode) {
      CalendarViewMode.day => DateTime(d.year, d.month, d.day + direction),
      CalendarViewMode.week => DateTime(d.year, d.month, d.day + 7 * direction),
      CalendarViewMode.month => _addMonths(d, direction),
    };
    selectDay(next);
  }

  /// Keeps the day of month, clamped (Jan 31 + 1 month = Feb 28).
  static DateTime _addMonths(DateTime d, int months) {
    final first = DateTime(d.year, d.month + months);
    final last = DateTime(first.year, first.month + 1, 0).day;
    return DateTime(first.year, first.month, d.day > last ? last : d.day);
  }
}

/// Entries whose local day is in [start, end). Both must be date-only so the
/// family key is stable.
@riverpod
Future<List<DayEntry>> entriesForRange(
  Ref ref,
  DateTime start,
  DateTime end,
) async {
  final tasks = await ref.watch(allTasksProvider.future);
  return entriesInRange(tasks, start, end);
}

@riverpod
Future<ProgressStats> progress(Ref ref) async {
  final tasks = await ref.watch(allTasksProvider.future);
  return computeProgress(tasks, ref.watch(todayProvider));
}
