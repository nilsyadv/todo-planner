enum PomodoroPhase { focus, rest }

/// What a [Pomodoro.tick] reports.
sealed class PomodoroEvent {
  const PomodoroEvent();
}

/// A full focus block ended: [seconds] of focus to log.
class FocusFinished extends PomodoroEvent {
  const FocusFinished(this.seconds);

  final int seconds;
}

/// A break ended.
class RestFinished extends PomodoroEvent {
  const RestFinished();
}

/// A focus / break timer. Pure: time comes from [now], so it is exact after
/// the app was in the background and easy to test.
///
/// Flow: focus (runs) -> break (starts by itself) -> focus (waits for Start).
class Pomodoro {
  Pomodoro({
    required this.focusLength,
    required this.restLength,
    required DateTime Function() now,
    // ignore: prefer_initializing_formals
  }) : _now = now,
       _left = focusLength;

  final Duration focusLength;

  /// The caller makes it longer before the fourth block of a round ends.
  Duration restLength;
  final DateTime Function() _now;

  PomodoroPhase phase = PomodoroPhase.focus;
  Duration _left;
  DateTime? _deadline;
  DateTime? _runStart;
  Duration _focused = Duration.zero;

  /// When the current focus block was first started (pauses do not move it).
  DateTime? began;

  bool get running => _deadline != null;

  Duration get remaining {
    final d = _deadline;
    if (d == null) return _left;
    final left = d.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  /// 0..1 of the current block that is done.
  double get progress {
    final total = (phase == PomodoroPhase.focus ? focusLength : restLength)
        .inMilliseconds;
    return total == 0 ? 0 : 1 - remaining.inMilliseconds / total;
  }

  void start() {
    if (running) return;
    final now = _now();
    _runStart = now;
    if (phase == PomodoroPhase.focus) began ??= now;
    _deadline = now.add(_left);
  }

  void pause() {
    final d = _deadline;
    if (d == null) return;
    final now = _now();
    _left = remaining;
    if (phase == PomodoroPhase.focus) _focused += now.difference(_runStart!);
    _deadline = null;
    _runStart = null;
  }

  /// Focus seconds spent in the current, unfinished focus block (running or
  /// paused). Clears them, so the caller logs them once.
  int takeFocusedSeconds() {
    var total = _focused;
    if (phase == PomodoroPhase.focus && running) {
      total += _now().difference(_runStart!);
      _runStart = _now();
    }
    _focused = Duration.zero;
    return total.inSeconds;
  }

  /// Back to a fresh focus block, stopped.
  void reset() {
    _deadline = null;
    _runStart = null;
    _focused = Duration.zero;
    began = null;
    phase = PomodoroPhase.focus;
    _left = focusLength;
  }

  /// Ends the break early and gets the next focus block ready (stopped).
  void skipRest() {
    if (phase != PomodoroPhase.rest) return;
    reset();
  }

  /// Call about once a second. Returns what just finished, if anything.
  PomodoroEvent? tick() {
    final d = _deadline;
    if (d == null || _now().isBefore(d)) return null;

    if (phase == PomodoroPhase.focus) {
      final seconds = (_focused + d.difference(_runStart!)).inSeconds.clamp(
        0,
        1 << 30,
      );
      _focused = Duration.zero;
      phase = PomodoroPhase.rest;
      _left = restLength;
      _runStart = d;
      _deadline = d.add(restLength); // the break begins at once
      return FocusFinished(seconds);
    }
    reset();
    return const RestFinished();
  }
}

/// Time spent focusing: a finished block, or the part before a stop.
class FocusSession {
  const FocusSession({
    required this.startedAt,
    required this.seconds,
    this.plannedSeconds,
    this.taskId,
    this.title,
    this.categoryId,
  });

  final DateTime startedAt;
  final int seconds;

  /// Length the block was set to; null for sessions from older versions.
  final int? plannedSeconds;

  /// The task, with its title and category (also when it was deleted since).
  final String? taskId, title, categoryId;

  DateTime get endedAt => startedAt.add(Duration(seconds: seconds));
  bool get stoppedEarly => plannedSeconds != null && seconds < plannedSeconds!;
}

/// Seconds per weekday, Monday first.
List<int> focusByWeekday(Iterable<FocusSession> sessions) {
  final out = List.filled(7, 0);
  for (final s in sessions) {
    out[s.startedAt.weekday - 1] += s.seconds;
  }
  return out;
}

/// Focus blocks before the long break.
const roundsPerSet = 4;

/// Finished blocks of the set that is going on at [now], oldest first. A set
/// ends after [roundsPerSet] blocks or a pause of more than [gap].
List<FocusSession> currentRounds(
  Iterable<FocusSession> sessions,
  DateTime now, {
  Duration gap = const Duration(minutes: 90),
}) {
  final sorted = [
    for (final s in sessions)
      if (!s.stoppedEarly) s,
  ]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  var set = <FocusSession>[];
  for (final s in sorted) {
    if (set.length == roundsPerSet ||
        (set.isNotEmpty && s.startedAt.difference(set.last.endedAt) > gap)) {
      set = [];
    }
    set.add(s);
  }
  return set.isNotEmpty && now.difference(set.last.endedAt) > gap ? [] : set;
}

/// Focus seconds per category id (null = none), most first.
List<MapEntry<String?, int>> focusByCategory(Iterable<FocusSession> sessions) {
  final out = <String?, int>{};
  for (final s in sessions) {
    out[s.categoryId] = (out[s.categoryId] ?? 0) + s.seconds;
  }
  return out.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

/// The two hours in which most timers were started, when there are enough to
/// tell: at least 5 timers, and 2 in 5 of them in those hours.
({int hour, int count})? bestFocusHours(Iterable<FocusSession> sessions) {
  final hours = [for (final s in sessions) s.startedAt.hour];
  if (hours.length < 5) return null;
  var best = (hour: 0, count: 0);
  for (var h = 0; h < 23; h++) {
    final n = hours.where((x) => x == h || x == h + 1).length;
    if (n > best.count) best = (hour: h, count: n);
  }
  return best.count * 5 >= hours.length * 2 ? best : null;
}

abstract interface class FocusRepository {
  Future<void> addSession({
    String? taskId,
    required DateTime startedAt,
    required int seconds,
    int? plannedSeconds,
  });

  /// task id -> total focus seconds (not deleted).
  Stream<Map<String, int>> watchSecondsByTask();

  /// Sessions (all tasks) that started in [start, end), oldest first, kept up
  /// to date.
  Stream<List<FocusSession>> watchBetween(DateTime start, DateTime end);

  /// Focus seconds (all tasks) that started in [start, end).
  Future<int> secondsBetween(DateTime start, DateTime end);

  /// task id -> focus blocks planned on [day] (yyyy-MM-dd).
  Stream<Map<String, int>> watchPlan(String day);

  /// Plans [sessions] blocks of a task on [day]; 0 takes it off the plan.
  Future<void> setPlan(String taskId, String day, int sessions);
}
