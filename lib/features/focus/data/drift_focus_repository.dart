import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../domain/pomodoro.dart';

class DriftFocusRepository implements FocusRepository {
  DriftFocusRepository(this._db, {Uuid? uuid, DateTime Function()? clock})
    : _uuid = uuid ?? const Uuid(),
      _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final Uuid _uuid;
  final DateTime Function() _now;

  @override
  Future<void> addSession({
    String? taskId,
    required DateTime startedAt,
    required int seconds,
    int? plannedSeconds,
  }) async {
    if (seconds <= 0) return;
    final now = _now();
    await _db
        .into(_db.focusSessions)
        .insert(
          FocusSessionsCompanion.insert(
            id: _uuid.v4(),
            createdAt: now,
            updatedAt: now,
            taskId: Value(taskId),
            startedAt: startedAt,
            seconds: seconds,
            plannedSeconds: Value(plannedSeconds),
          ),
        );
  }

  @override
  Stream<Map<String, int>> watchSecondsByTask() {
    final q = _db.select(_db.focusSessions)
      ..where((s) => s.deletedAt.isNull() & s.taskId.isNotNull());
    return q.watch().map((rows) {
      final out = <String, int>{};
      for (final r in rows) {
        out[r.taskId!] = (out[r.taskId!] ?? 0) + r.seconds;
      }
      return out;
    });
  }

  @override
  Stream<List<FocusSession>> watchBetween(DateTime start, DateTime end) {
    final f = _db.focusSessions;
    final q =
        _db.select(f).join([
            leftOuterJoin(_db.tasks, _db.tasks.id.equalsExp(f.taskId)),
          ])
          ..where(
            f.deletedAt.isNull() &
                f.startedAt.isBiggerOrEqualValue(start) &
                f.startedAt.isSmallerThanValue(end),
          )
          ..orderBy([OrderingTerm.asc(f.startedAt)]);
    return q.watch().map(
      (rows) => [
        for (final row in rows)
          () {
            final r = row.readTable(f);
            final task = row.readTableOrNull(_db.tasks);
            return FocusSession(
              startedAt: r.startedAt.toLocal(),
              seconds: r.seconds,
              plannedSeconds: r.plannedSeconds,
              taskId: r.taskId,
              title: task?.title,
              categoryId: task?.categoryId,
            );
          }(),
      ],
    );
  }

  @override
  Stream<Map<String, int>> watchPlan(String day) {
    final q = _db.select(_db.focusPlans)
      ..where(
        (p) =>
            p.deletedAt.isNull() &
            p.day.equals(day) &
            p.sessions.isBiggerThanValue(0),
      )
      ..orderBy([(p) => OrderingTerm.asc(p.createdAt)]);
    return q.watch().map(
      (rows) => {for (final r in rows) r.taskId: r.sessions},
    );
  }

  @override
  Future<void> setPlan(String taskId, String day, int sessions) =>
      _db.transaction(() async {
        final now = _now();
        final changed =
            await (_db.update(_db.focusPlans)..where(
                  (p) =>
                      p.taskId.equals(taskId) &
                      p.day.equals(day) &
                      p.deletedAt.isNull(),
                ))
                .write(
                  FocusPlansCompanion(
                    sessions: Value(sessions),
                    updatedAt: Value(now),
                  ),
                );
        if (changed > 0) return;
        await _db
            .into(_db.focusPlans)
            .insert(
              FocusPlansCompanion.insert(
                id: _uuid.v4(),
                createdAt: now,
                updatedAt: now,
                taskId: taskId,
                day: day,
                sessions: sessions,
              ),
            );
      });

  @override
  Future<int> secondsBetween(DateTime start, DateTime end) async {
    final rows =
        await (_db.select(_db.focusSessions)..where(
              (s) =>
                  s.deletedAt.isNull() &
                  s.startedAt.isBiggerOrEqualValue(start) &
                  s.startedAt.isSmallerThanValue(end),
            ))
            .get();
    return rows.fold<int>(0, (a, r) => a + r.seconds);
  }
}
