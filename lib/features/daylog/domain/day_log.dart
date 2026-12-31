/// What was logged for one local day on the Home page.
class DayLog {
  const DayLog({
    required this.day,
    this.water = 0,
    this.waterGoal = defaultWaterGoal,
    this.wakeMinutes,
    this.bedMinutes,
    this.mood,
  });

  /// yyyy-MM-dd
  final String day;

  /// Glasses of water drunk.
  final int water;
  final int waterGoal;

  /// Minutes after midnight; null = not logged.
  final int? wakeMinutes;
  final int? bedMinutes;

  /// 1 (awful) .. 5 (great); null = not logged.
  final int? mood;

  double get waterRatio => waterGoal <= 0 ? 0 : (water / waterGoal).clamp(0, 1);

  /// Hours awake from wake-up to bedtime (bedtime after midnight counts as
  /// the next day). Null when either is missing.
  double? get awakeHours {
    final w = wakeMinutes, b = bedMinutes;
    if (w == null || b == null) return null;
    final m = b > w ? b - w : b + 24 * 60 - w;
    return m / 60;
  }
}

/// Most glasses one day can hold (a guard against runaway taps).
const maxGlasses = 30;

/// Minutes slept from a bedtime logged the evening before to this morning's
/// wake-up. A bedtime before noon counts as after midnight (same night).
/// Null when either is missing or the result is not a believable night.
int? sleepMinutes(int? bedEvening, int? wake) {
  if (bedEvening == null || wake == null) return null;
  final m = bedEvening < 12 * 60
      ? wake - bedEvening
      : wake + 24 * 60 - bedEvening;
  return m > 0 && m <= 16 * 60 ? m : null;
}

abstract class DayLogRepository {
  Stream<DayLog> watchDay(String day);

  /// Logs from [from] to [to] (yyyy-MM-dd, both included), by day.
  Stream<Map<String, DayLog>> watchRange(String from, String to);
  Future<void> setMood(String day, int? mood);
  Future<void> setWater(String day, int glasses);
  Future<void> setWaterGoal(String day, int goal);

  /// Null clears it.
  Future<void> setWake(String day, int? minutes);
  Future<void> setBed(String day, int? minutes);
}

/// Daily water goal for new days: 12 glasses = 3 L.
const defaultWaterGoal = 12;

/// Glasses are 250 ml.
const mlPerGlass = 250;

/// When the "drink more water" alert fires (minutes after midnight, 7 PM).
const waterAlertMinutes = 19 * 60;

/// True once it is [waterAlertMinutes] or later and the goal is not met.
bool waterAlert(DateTime now, int glasses, int goal) =>
    now.hour * 60 + now.minute >= waterAlertMinutes && glasses < goal;

String litresOf(int glasses) {
  final ml = glasses * mlPerGlass;
  if (ml % 1000 == 0) return '${ml ~/ 1000} L';
  var s = (ml / 1000).toStringAsFixed(2);
  if (s.endsWith('0')) s = s.substring(0, s.length - 1);
  return '$s L';
}

/// A planned water alert notification.
class WaterAlert {
  const WaterAlert({required this.at, required this.title, required this.body});

  final DateTime at;
  final String title, body;
}

/// Water alerts for the next [days] days at 7 PM: today only while the goal
/// is not met (with what is left); later days a check-in nudge (the plan is
/// rebuilt whenever water is logged, so a met day is dropped). Pure.
List<WaterAlert> planWaterAlerts({
  required DateTime now,
  required int glasses,
  required int goal,
  int days = 7,
}) {
  final out = <WaterAlert>[];
  for (var i = 0; i < days; i++) {
    final at = DateTime(
      now.year,
      now.month,
      now.day + i,
      waterAlertMinutes ~/ 60,
      waterAlertMinutes % 60,
    );
    if (!at.isAfter(now)) continue;
    if (i == 0) {
      if (glasses >= goal) continue;
      out.add(
        WaterAlert(
          at: at,
          title: 'Water goal not reached',
          body:
              '${litresOf(glasses)} of ${litresOf(goal)} so far. '
              'Drink ${litresOf(goal - glasses)} more today.',
        ),
      );
    } else {
      out.add(
        WaterAlert(
          at: at,
          title: 'Water check',
          body: 'Did you drink your water today? Log it in TODO Planner.',
        ),
      );
    }
  }
  return out;
}
