import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../domain/goal.dart';

class DriftGoalRepository implements GoalRepository {
  DriftGoalRepository(this._db, {Uuid? uuid, DateTime Function()? clock})
    : _uuid = uuid ?? const Uuid(),
      _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final Uuid _uuid;
  final DateTime Function() _now;

  @override
  Stream<List<Goal>> watchGoals() {
    final q = _db.select(_db.goals)
      ..where((g) => g.deletedAt.isNull())
      ..orderBy([(g) => OrderingTerm.asc(g.createdAt)]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          Goal(
            id: r.id,
            title: r.title,
            month: r.month,
            kind: GoalKind.parse(r.kind),
            target: r.target,
            unit: r.unit,
            habitId: r.habitId,
          ),
      ],
    );
  }

  @override
  Stream<List<GoalLog>> watchLogs() {
    final q = _db.select(_db.goalLogs)
      ..where((l) => l.deletedAt.isNull())
      ..orderBy([
        (l) => OrderingTerm.desc(l.day),
        (l) => OrderingTerm.desc(l.createdAt),
      ]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          GoalLog(id: r.id, goalId: r.goalId, day: r.day, amount: r.amount),
      ],
    );
  }

  @override
  Future<String> createGoal({
    required String title,
    required String month,
    required GoalKind kind,
    double target = 0,
    String unit = '',
    String? habitId,
  }) async {
    final id = _uuid.v4();
    final now = _now();
    await _db
        .into(_db.goals)
        .insert(
          GoalsCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            title: title.trim(),
            month: month,
            kind: kind.name,
            target: Value(target),
            unit: Value(unit.trim()),
            habitId: Value(habitId),
          ),
        );
    return id;
  }

  Future<void> _write(String id, GoalsCompanion c) => (_db.update(
    _db.goals,
  )..where((g) => g.id.equals(id))).write(c.copyWith(updatedAt: Value(_now())));

  @override
  Future<void> updateGoal(
    String id, {
    required String title,
    required double target,
    required String unit,
  }) => _write(
    id,
    GoalsCompanion(
      title: Value(title.trim()),
      target: Value(target),
      unit: Value(unit.trim()),
    ),
  );

  @override
  Future<void> deleteGoal(String id) =>
      _write(id, GoalsCompanion(deletedAt: Value(_now())));

  @override
  Future<void> restoreGoal(String id) =>
      _write(id, const GoalsCompanion(deletedAt: Value(null)));

  @override
  Future<String> addLog(String goalId, String day, double amount) async {
    final id = _uuid.v4();
    final now = _now();
    await _db
        .into(_db.goalLogs)
        .insert(
          GoalLogsCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            goalId: goalId,
            day: day,
            amount: amount,
          ),
        );
    return id;
  }

  @override
  Future<void> deleteLog(String id) {
    final now = _now();
    return (_db.update(_db.goalLogs)..where((l) => l.id.equals(id))).write(
      GoalLogsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  @override
  Future<void> linkTask(String taskId, String? goalId) =>
      (_db.update(_db.tasks)..where((t) => t.id.equals(taskId))).write(
        TasksCompanion(goalId: Value(goalId), updatedAt: Value(_now())),
      );

  @override
  Future<String> carryOver(GoalStatus old, String month) =>
      _db.transaction(() async {
        final g = old.goal;
        final steps = g.kind == GoalKind.steps;
        final id = await createGoal(
          title: g.title,
          month: month,
          kind: g.kind,
          target: steps ? 0 : g.target,
          unit: g.unit,
          habitId: g.habitId,
        );
        if (steps) {
          await _write(g.id, GoalsCompanion(target: Value(old.total)));
          for (final t in old.steps) {
            if (!t.isDone) await linkTask(t.id, id);
          }
        }
        return id;
      });
}
