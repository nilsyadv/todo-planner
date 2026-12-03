import 'package:drift/drift.dart';
import 'package:rrule/rrule.dart' show RecurrenceRule;
import 'package:timezone/timezone.dart' as tz;
import 'package:uuid/uuid.dart';

import '../../../core/time/zone_location.dart';

import '../../../core/db/app_database.dart';
import '../domain/recurrence.dart';
import '../domain/reminder.dart';
import '../domain/task.dart';
import '../domain/task_repository.dart';

class DriftTaskRepository implements TaskRepository {
  DriftTaskRepository(
    this._db, {
    Uuid? uuid,
    DateTime Function()? clock,
    String Function()? localZoneId,
  }) : _uuid = uuid ?? const Uuid(),
       _now = clock ?? DateTime.now,
       _zone = localZoneId ?? _utc;

  static String _utc() => 'UTC';

  final AppDatabase _db;
  final Uuid _uuid;
  final DateTime Function() _now;

  /// IANA zone of the device, used to evaluate new recurring series.
  final String Function() _zone;

  // ---------------------------------------------------------------- reads

  @override
  Stream<List<Task>> watchTasks() => _watch();

  @override
  Stream<Task?> watchTask(String id) =>
      _watch(id: id).map((list) => list.isEmpty ? null : list.first);

  /// Re-queries everything whenever any table involved changes.
  Stream<List<Task>> _watch({String? id}) {
    return _db
        .customSelect(
          'SELECT 1',
          readsFrom: {
            _db.tasks,
            _db.subtasks,
            _db.reminders,
            _db.taskCompletions,
            _db.recurrenceExceptions,
          },
        )
        .watch()
        .asyncMap((_) => _load(id: id));
  }

  Future<List<Task>> _load({String? id}) async {
    final taskRows =
        await (_db.select(_db.tasks)..where(
              (t) => id == null
                  ? t.deletedAt.isNull()
                  : t.deletedAt.isNull() & t.id.equals(id),
            ))
            .get();
    if (taskRows.isEmpty) return const [];
    final ids = [for (final r in taskRows) r.id];

    final subs = await (_db.select(
      _db.subtasks,
    )..where((s) => s.taskId.isIn(ids) & s.deletedAt.isNull())).get();
    final rems = await (_db.select(
      _db.reminders,
    )..where((r) => r.taskId.isIn(ids) & r.deletedAt.isNull())).get();
    final comps = await (_db.select(
      _db.taskCompletions,
    )..where((c) => c.taskId.isIn(ids) & c.deletedAt.isNull())).get();
    final skips =
        await (_db.select(_db.recurrenceExceptions)..where(
              (e) =>
                  e.taskId.isIn(ids) &
                  e.deletedAt.isNull() &
                  e.kind.equals(_kindSkipped),
            ))
            .get();

    final subsBy = _group(subs, (s) => s.taskId);
    final remsBy = _group(rems, (r) => r.taskId);
    final doneBy = <String, Set<int>>{};
    for (final c in comps) {
      (doneBy[c.taskId] ??= {}).add(c.occurrenceDate.millisecondsSinceEpoch);
    }
    final skippedBy = <String, Set<int>>{};
    for (final e in skips) {
      (skippedBy[e.taskId] ??= {}).add(e.occurrenceDate.millisecondsSinceEpoch);
    }

    return [
      for (final r in taskRows)
        _toTask(
          r,
          subsBy[r.id] ?? const [],
          remsBy[r.id] ?? const [],
          doneBy[r.id] ?? const {},
          skippedBy[r.id] ?? const {},
        ),
    ];
  }

  Map<String, List<T>> _group<T>(Iterable<T> rows, String Function(T) key) {
    final out = <String, List<T>>{};
    for (final r in rows) {
      (out[key(r)] ??= []).add(r);
    }
    return out;
  }

  Task _toTask(
    TaskRow r,
    List<SubtaskRow> subs,
    List<ReminderRow> rems,
    Set<int> completed,
    Set<int> skipped,
  ) {
    final sortedSubs = [...subs]
      ..sort((a, b) {
        final c = a.sortOrder.compareTo(b.sortOrder);
        return c != 0 ? c : a.createdAt.compareTo(b.createdAt);
      });
    final sortedRems = [...rems]
      ..sort((a, b) => a.offsetMinutes.compareTo(b.offsetMinutes));

    var due = r.dueAt;
    var isDone = r.isDone;
    var completedAt = r.completedAt;
    DateTime? seriesStart;
    var rrule = r.rrule;
    var zone = r.timezone;

    if (rrule != null && r.dueAt != null) {
      try {
        final cur = currentOccurrence(
          rrule: rrule,
          start: r.dueAt!,
          zoneId: zone ?? 'UTC',
          handled: {...completed, ...skipped},
          now: _now(),
        );
        seriesStart = r.dueAt;
        due = cur ?? r.dueAt;
        isDone = cur == null;
        completedAt = null;
      } on FormatException {
        // Corrupt rule (e.g. from a bad import): show as a one-off task
        // instead of breaking the whole list.
        rrule = null;
        zone = null;
      }
    }

    return Task(
      id: r.id,
      title: r.title,
      notes: r.notes,
      categoryId: r.categoryId,
      priority: Priority.fromIndex(r.priority),
      isStarred: r.isStarred,
      isDone: isDone,
      completedAt: completedAt,
      dueAt: due,
      hasDueTime: r.hasDueTime,
      createdAt: r.createdAt,
      updatedAt: r.updatedAt,
      seriesStart: seriesStart,
      rrule: rrule,
      timezone: zone,
      completedOccurrences: completed,
      skippedOccurrences: skipped,
      reminders: [
        for (final m in sortedRems)
          Reminder(id: m.id, offsetMinutes: m.offsetMinutes),
      ],
      subtasks: [
        for (final s in sortedSubs)
          Subtask(
            id: s.id,
            taskId: s.taskId,
            title: s.title,
            isDone: s.isDone,
            sortOrder: s.sortOrder,
          ),
      ],
    );
  }

  // --------------------------------------------------------------- writes

  @override
  Future<String> createTask(TaskDraft d) async {
    final id = _uuid.v4();
    final now = _now();
    final rrule = d.dueAt == null ? null : d.repeat?.toRruleString();
    await _db.transaction(() async {
      await _db
          .into(_db.tasks)
          .insert(
            TasksCompanion.insert(
              id: id,
              createdAt: now,
              updatedAt: now,
              title: d.title.trim(),
              notes: Value(_blankToNull(d.notes)),
              categoryId: Value(d.categoryId),
              priority: Value(d.priority.index),
              isStarred: Value(d.isStarred),
              dueAt: Value(d.dueAt),
              hasDueTime: Value(d.hasDueTime),
              rrule: Value(rrule),
              timezone: Value(rrule == null ? null : _zone()),
            ),
          );
      var order = 0;
      for (final title in d.subtaskTitles) {
        final clean = title.trim();
        if (clean.isEmpty) continue;
        await _insertSubtask(id, clean, order++, now);
      }
      await _syncReminders(id, d.dueAt == null ? const [] : d.reminderOffsets);
    });
    return id;
  }

  @override
  Future<void> updateTask(String id, TaskDraft d) {
    return _db.transaction(() async {
      final row = await (_db.select(
        _db.tasks,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (row == null) return;
      final rrule = d.dueAt == null ? null : d.repeat?.toRruleString();
      final startChanged =
          row.dueAt?.millisecondsSinceEpoch != d.dueAt?.millisecondsSinceEpoch;
      // A moved series start is read as wall-clock time in the zone the
      // user is in now; an untouched one keeps its original zone.
      final zone = rrule == null
          ? null
          : (startChanged || row.timezone == null ? _zone() : row.timezone);

      await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
        TasksCompanion(
          title: Value(d.title.trim()),
          notes: Value(_blankToNull(d.notes)),
          categoryId: Value(d.categoryId),
          priority: Value(d.priority.index),
          isStarred: Value(d.isStarred),
          dueAt: Value(d.dueAt),
          hasDueTime: Value(d.hasDueTime),
          rrule: Value(rrule),
          timezone: Value(zone),
          updatedAt: Value(_now()),
        ),
      );
      await _syncReminders(id, d.dueAt == null ? const [] : d.reminderOffsets);
    });
  }

  @override
  Future<String> updateFromOccurrence(
    String id,
    DateTime occurrence,
    TaskDraft draft,
  ) async {
    final task = (await _load(id: id)).firstOrNull;
    if (task == null) throw StateError('Task $id not found');
    final start = task.seriesStart;
    final rrule = task.rrule;
    if (start == null ||
        rrule == null ||
        occurrence.millisecondsSinceEpoch <= start.millisecondsSinceEpoch) {
      await updateTask(id, draft);
      return id;
    }

    final zoneId = task.timezone ?? 'UTC';
    final loc = zoneLocation(zoneId);
    final rule = RecurrenceRule.fromString(rrule);
    final before = countOccurrencesBefore(
      rrule: rrule,
      start: start,
      zoneId: zoneId,
      before: occurrence,
    );
    final occ = tz.TZDateTime.from(occurrence, loc);

    // The new series starts at this occurrence, with the draft's time of day.
    // If the user moved the date itself, honour that instead.
    DateTime? newStart;
    final dd = draft.dueAt;
    if (dd != null) {
      final d = tz.TZDateTime.from(dd, loc);
      final s = tz.TZDateTime.from(start, loc);
      final sameDate = d.year == s.year && d.month == s.month && d.day == s.day;
      newStart = sameDate
          ? tz.TZDateTime(loc, occ.year, occ.month, occ.day, d.hour, d.minute)
          : dd;
    }

    // Old series ends the day before. COUNT rules keep their share.
    final truncated = rule.count != null
        ? _rebuild(rule, count: before)
        : _rebuild(
            rule,
            until: DateTime.utc(occ.year, occ.month, occ.day - 1, 23, 59, 59),
          );

    var newRepeat = draft.repeat;
    if (newRepeat != null &&
        rule.count != null &&
        newRepeat.count == rule.count) {
      newRepeat = newRepeat.copyWith(count: rule.count! - before);
    }

    late String newId;
    await _db.transaction(() async {
      await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
        TasksCompanion(
          rrule: Value(truncated.toString()),
          updatedAt: Value(_now()),
        ),
      );
      newId = await createTask(
        draft.copyWith(
          dueAt: newStart,
          clearDue: newStart == null,
          repeat: newRepeat,
          clearRepeat: newRepeat == null,
          subtaskTitles: [for (final s in task.subtasks) s.title],
        ),
      );
    });
    return newId;
  }

  RecurrenceRule _rebuild(RecurrenceRule r, {DateTime? until, int? count}) {
    return RecurrenceRule(
      frequency: r.frequency,
      interval: r.interval,
      bySeconds: r.bySeconds,
      byMinutes: r.byMinutes,
      byHours: r.byHours,
      byWeekDays: r.byWeekDays,
      byMonthDays: r.byMonthDays,
      byYearDays: r.byYearDays,
      byWeeks: r.byWeeks,
      byMonths: r.byMonths,
      bySetPositions: r.bySetPositions,
      weekStart: r.weekStart,
      until: until,
      count: count,
    );
  }

  @override
  Future<void> setDone(String id, bool done) async {
    final task = (await _load(id: id)).firstOrNull;
    if (task == null) return;

    if (task.isRecurring) {
      if (done) {
        if (!task.isDone && task.dueAt != null) {
          await completeOccurrence(id, task.dueAt!);
        }
      } else {
        final latest =
            await (_db.select(_db.taskCompletions)
                  ..where((c) => c.taskId.equals(id) & c.deletedAt.isNull())
                  // Same-second completions tie on completedAt (stored in
                  // seconds): fall back to the later occurrence.
                  ..orderBy([
                    (c) => OrderingTerm.desc(c.completedAt),
                    (c) => OrderingTerm.desc(c.occurrenceDate),
                  ])
                  ..limit(1))
                .getSingleOrNull();
        if (latest != null) await clearOccurrence(id, latest.occurrenceDate);
      }
      return;
    }

    final now = _now();
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        isDone: Value(done),
        completedAt: Value(done ? now : null),
        updatedAt: Value(now),
      ),
    );
  }

  @override
  Future<void> setStarred(String id, bool starred) {
    return (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(isStarred: Value(starred), updatedAt: Value(_now())),
    );
  }

  @override
  Future<void> deleteTask(String id) {
    final now = _now();
    return (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  @override
  Stream<List<DeletedTask>> watchDeletedTasks() {
    final query = _db.select(_db.tasks)
      ..where((t) => t.deletedAt.isNotNull())
      ..orderBy([(t) => OrderingTerm.desc(t.deletedAt)])
      ..limit(200);
    return query.watch().map(
      (rows) => [
        for (final r in rows)
          DeletedTask(
            id: r.id,
            title: r.title,
            deletedAt: r.deletedAt!,
            dueAt: r.dueAt,
          ),
      ],
    );
  }

  @override
  Future<void> restoreTask(String id) {
    return (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(deletedAt: const Value(null), updatedAt: Value(_now())),
    );
  }

  // ---------------------------------------------------------- occurrences

  static const _kindSkipped = 'skipped';

  @override
  Future<void> completeOccurrence(String taskId, DateTime occurrence) {
    final now = _now();
    return _db.transaction(() async {
      final exists =
          await (_db.select(_db.taskCompletions)..where(
                (c) =>
                    c.taskId.equals(taskId) &
                    c.occurrenceDate.equals(occurrence) &
                    c.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (exists != null) return;
      await _db
          .into(_db.taskCompletions)
          .insert(
            TaskCompletionsCompanion.insert(
              id: _uuid.v4(),
              createdAt: now,
              updatedAt: now,
              taskId: taskId,
              occurrenceDate: occurrence,
              completedAt: now,
            ),
          );
      await _touchTask(taskId, now);
    });
  }

  @override
  Future<void> skipOccurrence(String taskId, DateTime occurrence) {
    final now = _now();
    return _db.transaction(() async {
      final exists =
          await (_db.select(_db.recurrenceExceptions)..where(
                (e) =>
                    e.taskId.equals(taskId) &
                    e.occurrenceDate.equals(occurrence) &
                    e.kind.equals(_kindSkipped) &
                    e.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (exists != null) return;
      await _db
          .into(_db.recurrenceExceptions)
          .insert(
            RecurrenceExceptionsCompanion.insert(
              id: _uuid.v4(),
              createdAt: now,
              updatedAt: now,
              taskId: taskId,
              occurrenceDate: occurrence,
              kind: _kindSkipped,
            ),
          );
      await _touchTask(taskId, now);
    });
  }

  @override
  Future<void> clearOccurrence(String taskId, DateTime occurrence) {
    final now = _now();
    return _db.transaction(() async {
      await (_db.update(_db.taskCompletions)..where(
            (c) =>
                c.taskId.equals(taskId) &
                c.occurrenceDate.equals(occurrence) &
                c.deletedAt.isNull(),
          ))
          .write(
            TaskCompletionsCompanion(
              deletedAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await (_db.update(_db.recurrenceExceptions)..where(
            (e) =>
                e.taskId.equals(taskId) &
                e.occurrenceDate.equals(occurrence) &
                e.deletedAt.isNull(),
          ))
          .write(
            RecurrenceExceptionsCompanion(
              deletedAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await _touchTask(taskId, now);
    });
  }

  // ------------------------------------------------------------ reminders

  /// Makes the active reminder rows of [taskId] match [offsets].
  Future<void> _syncReminders(String taskId, List<int> offsets) async {
    final now = _now();
    final wanted = offsets.toSet();
    final existing = await (_db.select(
      _db.reminders,
    )..where((r) => r.taskId.equals(taskId) & r.deletedAt.isNull())).get();

    final kept = <int>{};
    for (final r in existing) {
      if (wanted.contains(r.offsetMinutes) && kept.add(r.offsetMinutes)) {
        continue;
      }
      await (_db.update(_db.reminders)..where((x) => x.id.equals(r.id))).write(
        RemindersCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
    }
    for (final off in wanted.difference(kept)) {
      await _db
          .into(_db.reminders)
          .insert(
            RemindersCompanion.insert(
              id: _uuid.v4(),
              createdAt: now,
              updatedAt: now,
              taskId: taskId,
              offsetMinutes: Value(off),
            ),
          );
    }
  }

  // ------------------------------------------------------------- subtasks

  @override
  Future<void> addSubtask(String taskId, String title) async {
    final clean = title.trim();
    if (clean.isEmpty) return;
    final now = _now();
    await _db.transaction(() async {
      final maxExpr = _db.subtasks.sortOrder.max();
      final row =
          await (_db.selectOnly(_db.subtasks)
                ..addColumns([maxExpr])
                ..where(
                  _db.subtasks.taskId.equals(taskId) &
                      _db.subtasks.deletedAt.isNull(),
                ))
              .getSingle();
      final next = (row.read(maxExpr) ?? -1) + 1;
      await _insertSubtask(taskId, clean, next, now);
      await _touchTask(taskId, now);
    });
  }

  @override
  Future<void> renameSubtask(String id, String title) async {
    final clean = title.trim();
    if (clean.isEmpty) return;
    await _updateSubtask(id, SubtasksCompanion(title: Value(clean)));
  }

  @override
  Future<void> setSubtaskDone(String id, bool done) =>
      _updateSubtask(id, SubtasksCompanion(isDone: Value(done)));

  @override
  Future<void> deleteSubtask(String id) =>
      _updateSubtask(id, SubtasksCompanion(deletedAt: Value(_now())));

  // -------------------------------------------------------------- helpers

  Future<void> _insertSubtask(
    String taskId,
    String title,
    int order,
    DateTime now,
  ) {
    return _db
        .into(_db.subtasks)
        .insert(
          SubtasksCompanion.insert(
            id: _uuid.v4(),
            createdAt: now,
            updatedAt: now,
            taskId: taskId,
            title: title,
            sortOrder: Value(order),
          ),
        );
  }

  Future<void> _updateSubtask(String id, SubtasksCompanion change) async {
    final now = _now();
    await _db.transaction(() async {
      await (_db.update(_db.subtasks)..where((s) => s.id.equals(id))).write(
        change.copyWith(updatedAt: Value(now)),
      );
      final row = await (_db.select(
        _db.subtasks,
      )..where((s) => s.id.equals(id))).getSingleOrNull();
      if (row != null) await _touchTask(row.taskId, now);
    });
  }

  Future<void> _touchTask(String taskId, DateTime now) {
    return (_db.update(_db.tasks)..where((t) => t.id.equals(taskId))).write(
      TasksCompanion(updatedAt: Value(now)),
    );
  }

  String? _blankToNull(String? s) {
    final t = s?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }
}
