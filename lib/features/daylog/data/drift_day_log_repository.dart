import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../domain/day_log.dart';

class DriftDayLogRepository implements DayLogRepository {
  DriftDayLogRepository(this._db, {Uuid? uuid, DateTime Function()? clock})
    : _uuid = uuid ?? const Uuid(),
      _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final Uuid _uuid;
  final DateTime Function() _now;

  SimpleSelectStatement<$DayLogsTable, DayLogRow> _q(String day) =>
      _db.select(_db.dayLogs)
        ..where((r) => r.day.equals(day) & r.deletedAt.isNull())
        ..limit(1);

  @override
  Stream<DayLog> watchDay(String day) => _q(day).watch().map((rows) {
    if (rows.isEmpty) return DayLog(day: day);
    return _toLog(rows.first);
  });

  DayLog _toLog(DayLogRow r) => DayLog(
    day: r.day,
    water: r.waterGlasses,
    waterGoal: r.waterGoal,
    wakeMinutes: r.wakeMinutes,
    bedMinutes: r.bedMinutes,
    mood: r.mood,
  );

  @override
  Stream<Map<String, DayLog>> watchRange(String from, String to) =>
      (_db.select(_db.dayLogs)..where(
            (r) =>
                r.day.isBiggerOrEqualValue(from) &
                r.day.isSmallerOrEqualValue(to) &
                r.deletedAt.isNull(),
          ))
          .watch()
          .map((rows) => {for (final r in rows) r.day: _toLog(r)});

  @override
  Future<void> setMood(String day, int? mood) =>
      _write(day, DayLogsCompanion(mood: Value(mood?.clamp(1, 5))));

  Future<int> _lastGoal(String before) async {
    final row =
        await (_db.select(_db.dayLogs)
              ..where(
                (r) => r.day.isSmallerThanValue(before) & r.deletedAt.isNull(),
              )
              ..orderBy([(r) => OrderingTerm.desc(r.day)])
              ..limit(1))
            .getSingleOrNull();
    return row?.waterGoal ?? defaultWaterGoal;
  }

  /// Writes [change] to the day's row, creating it first if needed.
  Future<void> _write(String day, DayLogsCompanion change) =>
      _db.transaction(() async {
        final now = _now();
        final row = await _q(day).getSingleOrNull();
        if (row == null) {
          await _db
              .into(_db.dayLogs)
              .insert(
                change.copyWith(
                  id: Value(_uuid.v4()),
                  day: Value(day),
                  // A new day keeps the goal of the latest logged day.
                  waterGoal: change.waterGoal.present
                      ? change.waterGoal
                      : Value(await _lastGoal(day)),
                  createdAt: Value(now),
                  updatedAt: Value(now),
                ),
              );
        } else {
          await (_db.update(_db.dayLogs)..where((r) => r.id.equals(row.id)))
              .write(change.copyWith(updatedAt: Value(now)));
        }
      });

  @override
  Future<void> setWater(String day, int glasses) => _write(
    day,
    DayLogsCompanion(waterGlasses: Value(glasses.clamp(0, maxGlasses))),
  );

  @override
  Future<void> setWaterGoal(String day, int goal) => _write(
    day,
    DayLogsCompanion(waterGoal: Value(goal.clamp(1, maxGlasses))),
  );

  @override
  Future<void> setWake(String day, int? minutes) =>
      _write(day, DayLogsCompanion(wakeMinutes: Value(minutes)));

  @override
  Future<void> setBed(String day, int? minutes) =>
      _write(day, DayLogsCompanion(bedMinutes: Value(minutes)));
}
