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
  final Duration restLength;
  final DateTime Function() _now;

  PomodoroPhase phase = PomodoroPhase.focus;
  Duration _left;
  DateTime? _deadline;
  DateTime? _runStart;
  Duration _focused = Duration.zero;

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

abstract interface class FocusRepository {
  Future<void> addSession({
    String? taskId,
    required DateTime startedAt,
    required int seconds,
  });

  /// task id -> total focus seconds (not deleted).
  Stream<Map<String, int>> watchSecondsByTask();

  /// Focus seconds (all tasks) that started in [start, end).
  Future<int> secondsBetween(DateTime start, DateTime end);
}
