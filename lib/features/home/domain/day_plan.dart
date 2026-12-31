import '../../daylog/domain/day_log.dart';
import '../../tasks/domain/calendar.dart';

/// What the big card on the Today page is about right now.
enum DayStage {
  /// Nothing is planned yet: help the person add the first thing.
  plan,

  /// Something is still open: show the next task.
  next,

  /// Everything planned is done, and it is not evening yet.
  clear,

  /// Evening: settle what is left and look at tomorrow.
  close,
}

/// From here on (minutes after midnight, 8 PM) the day is being closed.
const closeFromMinutes = 20 * 60;

/// Planned wind-down when none is logged yet (22:30).
const defaultBedMinutes = 22 * 60 + 30;

int minutesOf(DateTime d) => d.hour * 60 + d.minute;

List<DayEntry> _open(List<DayEntry> entries) => [
  for (final e in entries)
    if (e.status == OccurrenceStatus.open) e,
];

DayStage dayStage(DateTime now, List<DayEntry> entries) {
  final open = _open(entries);
  final evening = minutesOf(now) >= closeFromMinutes;
  // A task that is still to come today is not "left over" yet.
  final toCome = open.any((e) => e.isTimed && e.at.isAfter(now));
  if (evening && !toCome) return DayStage.close;
  if (open.isNotEmpty) return DayStage.next;
  return entries.any((e) => e.status == OccurrenceStatus.done)
      ? DayStage.clear
      : DayStage.plan;
}

/// The task to do next: one starting within the hour, else the longest
/// overdue one, else the next one with a time, else one without a time.
DayEntry? nextEntry(DateTime now, List<DayEntry> entries) {
  final open = _open(entries)..sort((a, b) => a.at.compareTo(b.at));
  final timed = open.where((e) => e.isTimed);
  final ahead = timed.where((e) => !e.at.isBefore(now)).firstOrNull;
  if (ahead != null && ahead.at.difference(now).inMinutes <= 60) return ahead;
  final late = timed.where((e) => e.at.isBefore(now)).firstOrNull;
  return late ?? ahead ?? open.firstOrNull;
}

enum PinKind { done, next, todo, late, idea }

/// One moment on the day line: [minute] after midnight.
class DayPin {
  const DayPin(this.minute, this.label, this.kind);

  final int minute;
  final String label;
  final PinKind kind;
}

/// Everything with a time today, in order: wake-up, tasks, suggested habit
/// times still ahead ([habitIdeas]: name -> minute) and the wind-down.
List<DayPin> dayPins({
  required DateTime now,
  required List<DayEntry> entries,
  required DayLog log,
  Map<String, int> habitIdeas = const {},
}) {
  final next = nextEntry(now, entries);
  final nowMin = minutesOf(now);
  final timed = [
    for (final e in entries)
      if (e.isTimed && e.status != OccurrenceStatus.skipped) e,
  ];
  final titles = {for (final e in timed) e.task.title.toLowerCase()};
  final wake = log.wakeMinutes, bed = log.bedMinutes;
  return [
    if (wake != null) DayPin(wake, 'Woke up', PinKind.done),
    for (final e in timed)
      DayPin(
        minutesOf(e.at),
        e.task.title,
        e.status == OccurrenceStatus.done
            ? PinKind.done
            : e.at.isBefore(now)
            ? PinKind.late
            : identical(e, next)
            ? PinKind.next
            : PinKind.todo,
      ),
    for (final MapEntry(key: name, value: at) in habitIdeas.entries)
      if (at > nowMin && !titles.contains(name.toLowerCase()))
        DayPin(at, name, PinKind.idea),
    // A bedtime after midnight belongs to the next day's hours: not drawn.
    if (bed == null)
      const DayPin(defaultBedMinutes, 'Wind-down', PinKind.idea)
    else if (bed >= 12 * 60)
      DayPin(bed, 'Wind-down', PinKind.done),
  ]..sort((a, b) => a.minute.compareTo(b.minute));
}

/// First hour of the day line: 6 AM, or midnight when something (or now)
/// is earlier.
int firstHour(DateTime now, List<DayPin> pins) =>
    now.hour < 6 || pins.any((p) => p.minute < 6 * 60) ? 0 : 6;

/// Left edges for the labels that fit without touching each other, by pin
/// index; the others keep only their dot. The next task and late ones get
/// their place first, so a crowded day still names what matters.
Map<int, double> placeLabels({
  required List<DayPin> pins,
  required List<double> centers,
  required List<double> widths,
  required double maxWidth,
  double gap = 10,
}) {
  int rank(PinKind k) => switch (k) {
    PinKind.next => 0,
    PinKind.late => 1,
    PinKind.todo => 2,
    PinKind.done => 3,
    PinKind.idea => 4,
  };
  final order = [for (var i = 0; i < pins.length; i++) i]
    ..sort((a, b) {
      final r = rank(pins[a].kind) - rank(pins[b].kind);
      return r != 0 ? r : a - b;
    });
  final out = <int, double>{};
  for (final i in order) {
    if (widths[i] > maxWidth) continue;
    final left = (centers[i] - widths[i] / 2).clamp(0.0, maxWidth - widths[i]);
    final free = out.entries.every(
      (o) =>
          left + widths[i] + gap <= o.value ||
          o.value + widths[o.key] + gap <= left,
    );
    if (free) out[i] = left;
  }
  return out;
}
