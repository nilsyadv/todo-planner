import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:timezone/data/latest.dart' as tz_data;

void main() {
  setUpAll(tz_data.initializeTimeZones);

  late AppDatabase db;
  late DriftTaskRepository repo;
  var now = DateTime.utc(2026, 6, 10, 8);

  const daily = RepeatRule(frequency: RepeatFrequency.daily);
  DateTime d(int day, [int hour = 9]) => DateTime.utc(2026, 6, day, hour);

  setUp(() {
    now = DateTime.utc(2026, 6, 10, 8);
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftTaskRepository(db, clock: () => now);
  });

  tearDown(() => db.close());

  Future<Task> read(String id) async => (await repo.watchTask(id).first)!;

  Future<String> createDaily({int? count, List<int> offsets = const []}) =>
      repo.createTask(
        TaskDraft(
          title: 'Water plants',
          dueAt: d(10),
          hasDueTime: true,
          repeat: count == null ? daily : daily.copyWith(count: count),
          reminderOffsets: offsets,
        ),
      );

  group('recurring tasks', () {
    test('current occurrence is the effective due date', () async {
      final id = await createDaily();
      final t = await read(id);
      expect(t.isRecurring, isTrue);
      expect(t.repeat, daily);
      expect(t.timezone, 'UTC');
      expect(t.dueAt!.toUtc(), d(10));
      expect(t.seriesStart!.toUtc(), d(10));
      expect(t.isDone, isFalse);
    });

    test('complete advances to the next occurrence, clear goes back', () async {
      final id = await createDaily();

      await repo.completeOccurrence(id, d(10));
      var t = await read(id);
      expect(t.dueAt!.toUtc(), d(11));
      expect(t.isDone, isFalse);
      expect(t.handledOccurrences, hasLength(1));

      await repo.clearOccurrence(id, d(10));
      t = await read(id);
      expect(t.dueAt!.toUtc(), d(10));
      expect(t.handledOccurrences, isEmpty);
    });

    test('completing the same occurrence twice keeps one row', () async {
      final id = await createDaily();
      await repo.completeOccurrence(id, d(10));
      await repo.completeOccurrence(id, d(10));
      expect(await db.select(db.taskCompletions).get(), hasLength(1));
    });

    test('skip moves on without a completion; undo restores', () async {
      final id = await createDaily();
      await repo.skipOccurrence(id, d(10));
      expect((await read(id)).dueAt!.toUtc(), d(11));
      expect(await db.select(db.taskCompletions).get(), isEmpty);

      await repo.clearOccurrence(id, d(10));
      expect((await read(id)).dueAt!.toUtc(), d(10));
    });

    test('setDone(true) completes the current occurrence', () async {
      final id = await createDaily();
      await repo.setDone(id, true);
      expect((await read(id)).dueAt!.toUtc(), d(11));
      expect((await read(id)).isDone, isFalse);
    });

    test('setDone(false) undoes the most recent completion', () async {
      final id = await createDaily();
      await repo.setDone(id, true); // 10th
      await repo.setDone(id, true); // 11th
      expect((await read(id)).dueAt!.toUtc(), d(12));

      await repo.setDone(id, false);
      expect((await read(id)).dueAt!.toUtc(), d(11));
    });

    test('finite series: done after the last occurrence, revivable', () async {
      final id = await createDaily(count: 2);
      await repo.completeOccurrence(id, d(10));
      await repo.completeOccurrence(id, d(11));

      var t = await read(id);
      expect(t.isDone, isTrue);

      await repo.setDone(id, false);
      t = await read(id);
      expect(t.isDone, isFalse);
      expect(t.dueAt!.toUtc(), d(11));
    });

    test(
      'missed occurrences do not pile up: today counts, past does not',
      () async {
        final id = await createDaily();
        now = DateTime.utc(2026, 6, 14, 20); // 4 days later, evening
        expect((await read(id)).dueAt!.toUtc(), d(14));
      },
    );

    test('repeat without a due date is ignored', () async {
      final id = await repo.createTask(
        const TaskDraft(title: 'x', repeat: daily),
      );
      final t = await read(id);
      expect(t.isRecurring, isFalse);
    });

    test('timezone of an untouched series is kept when edited later', () async {
      final id = await repo.createTask(
        TaskDraft(title: 'x', dueAt: d(10), hasDueTime: true, repeat: daily),
      );
      final other = DriftTaskRepository(
        db,
        clock: () => now,
        localZoneId: () => 'Asia/Tokyo',
      );
      final t = await read(id);
      await other.updateTask(id, TaskDraft.fromTask(t).copyWith(title: 'y'));
      expect((await read(id)).timezone, 'UTC');
    });

    test('turning repeat off makes it a one-off task', () async {
      final id = await createDaily();
      final t = await read(id);
      await repo.updateTask(
        id,
        TaskDraft.fromTask(t).copyWith(clearRepeat: true),
      );
      final after = await read(id);
      expect(after.isRecurring, isFalse);
      expect(after.dueAt!.toUtc(), d(10));
    });
  });

  group('reminders', () {
    test('stored on create, sorted', () async {
      final id = await createDaily(offsets: [60, 0]);
      expect((await read(id)).reminders.map((r) => r.offsetMinutes), [0, 60]);
    });

    test('update diffs: keeps, removes (soft), adds', () async {
      final id = await createDaily(offsets: [0, 60]);
      final before = (await read(id)).reminders;
      final keepId = before.firstWhere((r) => r.offsetMinutes == 0).id;

      final t = await read(id);
      await repo.updateTask(
        id,
        TaskDraft.fromTask(t).copyWith(reminderOffsets: [0, 30]),
      );

      final after = (await read(id)).reminders;
      expect(after.map((r) => r.offsetMinutes), [0, 30]);
      expect(after.firstWhere((r) => r.offsetMinutes == 0).id, keepId);
      // The removed one is kept in the table, marked deleted.
      final rows = await db.select(db.reminders).get();
      expect(rows, hasLength(3));
      expect(rows.where((r) => r.deletedAt != null), hasLength(1));
    });

    test('clearing the due date removes reminders', () async {
      final id = await createDaily(offsets: [0]);
      final t = await read(id);
      await repo.updateTask(id, TaskDraft.fromTask(t).copyWith(clearDue: true));
      final after = await read(id);
      expect(after.reminders, isEmpty);
      expect(after.isRecurring, isFalse);
    });

    test(
      'reminders for a one-off task without a due date are not stored',
      () async {
        final id = await repo.createTask(
          const TaskDraft(title: 'x', reminderOffsets: [0]),
        );
        expect((await read(id)).reminders, isEmpty);
      },
    );
  });

  group('updateFromOccurrence (this and following)', () {
    test('at the first occurrence it edits the whole task', () async {
      final id = await createDaily();
      final t = await read(id);
      final newId = await repo.updateFromOccurrence(
        id,
        d(10),
        TaskDraft.fromTask(t).copyWith(title: 'Renamed'),
      );
      expect(newId, id);
      expect((await read(id)).title, 'Renamed');
      expect(await repo.watchTasks().first, hasLength(1));
    });

    test(
      'splits the series: old ends the day before, new starts here',
      () async {
        final id = await createDaily();
        await repo.addSubtask(id, 'fertiliser');
        final t = await read(id);

        final newId = await repo.updateFromOccurrence(
          id,
          d(13),
          TaskDraft.fromTask(t).copyWith(title: 'Water + mist'),
        );
        expect(newId, isNot(id));

        final oldTask = await read(id);
        final newTask = await read(newId);

        expect(oldTask.title, 'Water plants');
        expect(oldTask.repeat!.untilDate, DateTime(2026, 6, 12));
        expect(oldTask.repeat!.count, isNull);

        expect(newTask.title, 'Water + mist');
        expect(newTask.seriesStart!.toUtc(), d(13));
        expect(newTask.repeat, daily);
        expect(newTask.subtasks.map((s) => s.title), ['fertiliser']);
        expect(newTask.subtasks.single.isDone, isFalse);
      },
    );

    test(
      'new series takes the draft time of day, not the old start date',
      () async {
        final id = await createDaily();
        final t = await read(id);
        final newId = await repo.updateFromOccurrence(
          id,
          d(13),
          TaskDraft.fromTask(t).copyWith(dueAt: d(10, 18)), // same date, 18:00
        );
        expect((await read(newId)).seriesStart!.toUtc(), d(13, 18));
      },
    );

    test('a date the user moved is honoured', () async {
      final id = await createDaily();
      final t = await read(id);
      final newId = await repo.updateFromOccurrence(
        id,
        d(13),
        TaskDraft.fromTask(t).copyWith(dueAt: d(20)),
      );
      expect((await read(newId)).seriesStart!.toUtc(), d(20));
    });

    test(
      'COUNT series: the occurrences are shared between old and new',
      () async {
        final id = await createDaily(count: 5);
        final t = await read(id);
        final newId = await repo.updateFromOccurrence(
          id,
          d(13), // 10, 11, 12 stay; 13, 14 move
          TaskDraft.fromTask(t).copyWith(title: 'Later'),
        );
        expect((await read(id)).repeat!.count, 3);
        expect((await read(newId)).repeat!.count, 2);
      },
    );

    test('edits on the new series do not touch the old one', () async {
      final id = await createDaily();
      final t = await read(id);
      final newId = await repo.updateFromOccurrence(
        id,
        d(13),
        TaskDraft.fromTask(t).copyWith(title: 'B'),
      );
      await repo.deleteTask(newId);
      expect((await read(id)).title, 'Water plants');
    });
  });

  test(
    'daylight saving: occurrences keep the creation zone clock time',
    () async {
      final ny = DriftTaskRepository(
        db,
        clock: () => DateTime.utc(2026, 3, 6, 13),
        localZoneId: () => 'America/New_York',
      );
      final id = await ny.createTask(
        TaskDraft(
          title: 'x',
          dueAt: DateTime.utc(2026, 3, 6, 14), // 9:00 EST
          hasDueTime: true,
          repeat: daily,
        ),
      );
      // Complete Fri 6th and Sat 7th; next is Sun 8th, the first EDT day.
      await ny.completeOccurrence(id, DateTime.utc(2026, 3, 6, 14));
      await ny.completeOccurrence(id, DateTime.utc(2026, 3, 7, 14));
      final t = (await ny.watchTask(id).first)!;
      expect(t.dueAt!.toUtc(), DateTime.utc(2026, 3, 8, 13)); // 9:00 EDT
    },
  );
}
