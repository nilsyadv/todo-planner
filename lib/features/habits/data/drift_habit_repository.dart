import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../domain/habit.dart';

class DriftHabitRepository implements HabitRepository {
  DriftHabitRepository(this._db, {Uuid? uuid, DateTime Function()? clock})
    : _uuid = uuid ?? const Uuid(),
      _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final Uuid _uuid;
  final DateTime Function() _now;

  @override
  Stream<List<Habit>> watchHabits() {
    final q = _db.select(_db.habits)
      ..where((h) => h.deletedAt.isNull())
      ..orderBy([(h) => OrderingTerm.asc(h.createdAt)]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          Habit(
            id: r.id,
            name: r.name,
            colorValue: r.colorValue,
            weekdays: r.weekdays,
            createdAt: r.createdAt,
          ),
      ],
    );
  }

  @override
  Stream<Map<String, Set<String>>> watchDoneDays() {
    final q = _db.select(_db.habitLogs)..where((l) => l.deletedAt.isNull());
    return q.watch().map((rows) {
      final out = <String, Set<String>>{};
      for (final r in rows) {
        (out[r.habitId] ??= <String>{}).add(r.day);
      }
      return out;
    });
  }

  @override
  Future<String> createHabit({
    required String name,
    required int colorValue,
    int weekdays = everyWeekday,
  }) async {
    final id = _uuid.v4();
    final now = _now();
    await _db
        .into(_db.habits)
        .insert(
          HabitsCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            name: name.trim(),
            colorValue: colorValue,
            weekdays: Value(weekdays),
          ),
        );
    return id;
  }

  @override
  Future<void> updateHabit(
    String id, {
    required String name,
    required int colorValue,
    required int weekdays,
  }) async {
    await (_db.update(_db.habits)..where((h) => h.id.equals(id))).write(
      HabitsCompanion(
        name: Value(name.trim()),
        colorValue: Value(colorValue),
        weekdays: Value(weekdays),
        updatedAt: Value(_now()),
      ),
    );
  }

  @override
  Future<void> setDone(String habitId, String day, bool done) async {
    final now = _now();
    final existing =
        await (_db.select(_db.habitLogs)
              ..where((l) => l.habitId.equals(habitId) & l.day.equals(day)))
            .get();
    if (done) {
      if (existing.isEmpty) {
        await _db
            .into(_db.habitLogs)
            .insert(
              HabitLogsCompanion.insert(
                id: _uuid.v4(),
                createdAt: now,
                updatedAt: now,
                habitId: habitId,
                day: day,
              ),
            );
      } else {
        await (_db.update(_db.habitLogs)
              ..where((l) => l.habitId.equals(habitId) & l.day.equals(day)))
            .write(
              HabitLogsCompanion(
                deletedAt: const Value(null),
                updatedAt: Value(now),
              ),
            );
      }
    } else {
      await (_db.update(_db.habitLogs)
            ..where((l) => l.habitId.equals(habitId) & l.day.equals(day)))
          .write(
            HabitLogsCompanion(
              deletedAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    }
  }

  @override
  Future<void> deleteHabit(String id) async {
    final now = _now();
    await (_db.update(_db.habits)..where((h) => h.id.equals(id))).write(
      HabitsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  @override
  Future<void> restoreHabit(String id) async {
    await (_db.update(_db.habits)..where((h) => h.id.equals(id))).write(
      HabitsCompanion(deletedAt: const Value(null), updatedAt: Value(_now())),
    );
  }
}
