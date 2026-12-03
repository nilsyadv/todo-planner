import 'dart:convert';

/// A repeating window when blocking runs by itself, for example weekdays
/// 9:00 to 17:00. Pure Dart, no clock: callers pass the moment in.
class BlockSchedule {
  const BlockSchedule({
    required this.id,
    required this.days,
    required this.startMinutes,
    required this.endMinutes,
    this.enabled = true,
  }) : assert(startMinutes >= 0 && startMinutes < 1440),
       assert(endMinutes >= 0 && endMinutes < 1440);

  final String id;

  /// Weekdays the window STARTS on: bit 0 = Monday ... bit 6 = Sunday.
  final int days;

  /// Minutes after midnight. When [endMinutes] is not after [startMinutes]
  /// the window runs past midnight into the next day.
  final int startMinutes;
  final int endMinutes;
  final bool enabled;

  static const weekdays = 0x1F; // Mon-Fri
  static const weekend = 0x60; // Sat-Sun
  static const everyDay = 0x7F;

  bool get overnight => endMinutes <= startMinutes;

  bool startsOn(int weekday) => days & (1 << (weekday - 1)) != 0;

  /// Whether blocking should be on at [moment] because of this schedule.
  bool isActiveAt(DateTime moment) {
    if (!enabled || days == 0 || startMinutes == endMinutes) return false;
    final m = moment.hour * 60 + moment.minute;
    if (!overnight) {
      return startsOn(moment.weekday) && m >= startMinutes && m < endMinutes;
    }
    // Overnight: the evening part belongs to today, the early part to the
    // window that started yesterday.
    final yesterday = moment.weekday == DateTime.monday
        ? DateTime.sunday
        : moment.weekday - 1;
    return (startsOn(moment.weekday) && m >= startMinutes) ||
        (startsOn(yesterday) && m < endMinutes);
  }

  /// When the window active at [moment] ends, or null if none is active.
  DateTime? endOfWindowAt(DateTime moment) {
    if (!isActiveAt(moment)) return null;
    final m = moment.hour * 60 + moment.minute;
    final day = DateTime(moment.year, moment.month, moment.day);
    // The early part of an overnight window ends today; everything else ends
    // at endMinutes today (same-day) or tomorrow (overnight evening part).
    final endsToday = !overnight || m < endMinutes;
    final endDay = endsToday ? day : DateTime(day.year, day.month, day.day + 1);
    return DateTime(
      endDay.year,
      endDay.month,
      endDay.day,
      endMinutes ~/ 60,
      endMinutes % 60,
    );
  }

  BlockSchedule copyWith({
    int? days,
    int? startMinutes,
    int? endMinutes,
    bool? enabled,
  }) => BlockSchedule(
    id: id,
    days: days ?? this.days,
    startMinutes: startMinutes ?? this.startMinutes,
    endMinutes: endMinutes ?? this.endMinutes,
    enabled: enabled ?? this.enabled,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'days': days,
    'start': startMinutes,
    'end': endMinutes,
    'enabled': enabled,
  };

  static BlockSchedule? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    final days = j['days'];
    final start = j['start'];
    final end = j['end'];
    if (id is! String || days is! int || start is! int || end is! int) {
      return null;
    }
    if (start < 0 || start >= 1440 || end < 0 || end >= 1440) return null;
    return BlockSchedule(
      id: id,
      days: days & 0x7F,
      startMinutes: start,
      endMinutes: end,
      enabled: j['enabled'] != false,
    );
  }
}

/// Reads a stored list; anything unreadable is skipped, never thrown.
List<BlockSchedule> decodeSchedules(String? source) {
  if (source == null || source.isEmpty) return const [];
  try {
    final raw = jsonDecode(source);
    if (raw is! List) return const [];
    return [for (final j in raw) ?BlockSchedule.fromJson(j)];
  } catch (_) {
    return const [];
  }
}

String encodeSchedules(List<BlockSchedule> list) =>
    jsonEncode([for (final s in list) s.toJson()]);

/// The first schedule window active at [moment] that lasts longest, or null.
DateTime? blockingUntil(List<BlockSchedule> list, DateTime moment) {
  DateTime? latest;
  for (final s in list) {
    final end = s.endOfWindowAt(moment);
    if (end != null && (latest == null || end.isAfter(latest))) latest = end;
  }
  return latest;
}

const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Every day", "Weekdays", "Weekends" or "Mon, Wed, Fri".
String describeDays(int days) {
  final d = days & 0x7F;
  if (d == BlockSchedule.everyDay) return 'Every day';
  if (d == BlockSchedule.weekdays) return 'Weekdays';
  if (d == BlockSchedule.weekend) return 'Weekends';
  if (d == 0) return 'No days';
  return [
    for (var i = 0; i < 7; i++)
      if (d & (1 << i) != 0) _dayNames[i],
  ].join(', ');
}
