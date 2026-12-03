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
