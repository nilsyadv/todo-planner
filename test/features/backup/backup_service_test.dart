import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/backup/data/backup_service.dart';
import 'package:planner/features/backup/data/safety_copy_store.dart';
import 'package:planner/features/backup/domain/backup_snapshot.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import '../../support/memory_safety_store.dart';

void main() {
  setUpAll(() {
    tz_data.initializeTimeZones();
    // Two in-memory databases on purpose (source and target).
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase source;
  late AppDatabase target;
  late MemorySafetyCopyStore safety;
  late BackupService sourceSvc;
  late BackupService targetSvc;
  late DriftTaskRepository sourceRepo;
  late DriftTaskRepository targetRepo;

  setUp(() {
    source = AppDatabase(NativeDatabase.memory());
    target = AppDatabase(NativeDatabase.memory());
    safety = MemorySafetyCopyStore();
    sourceSvc = BackupService(source, MemorySafetyCopyStore());
    targetSvc = BackupService(target, safety);
    sourceRepo = DriftTaskRepository(source);
    targetRepo = DriftTaskRepository(target);
  });

  tearDown(() async {
    await source.close();
    await target.close();
  });

  /// Rich data: recurring task with completion + skip, reminders, subtasks,
  /// a category, and a soft-deleted task.
  Future<void> seed() async {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day, 9);
    final cat = (await source.select(source.categories).get()).first.id;

    final rec = await sourceRepo.createTask(
      TaskDraft(
        title: 'Water plants',
        categoryId: cat,
        priority: Priority.high,
        isStarred: true,
        dueAt: today,
        hasDueTime: true,
        repeat: const RepeatRule(frequency: RepeatFrequency.daily),
        reminderOffsets: const [0, 30],
        subtaskTitles: const ['kitchen', 'balcony'],
      ),
    );
    await sourceRepo.completeOccurrence(rec, today);
    await sourceRepo.skipOccurrence(rec, today.add(const Duration(days: 1)));

    final oneOff = await sourceRepo.createTask(
      const TaskDraft(title: 'Buy milk', notes: 'oat'),
    );
    await sourceRepo.setDone(oneOff, true);

    final gone = await sourceRepo.createTask(const TaskDraft(title: 'Trash'));
    await sourceRepo.deleteTask(gone);
  }

  Future<Map<String, Object?>> tables(BackupService svc) async =>
      (await svc.snapshot()).toJson()['tables']! as Map<String, Object?>;

  group('export and restore', () {
    test('everything survives a round trip, trash included', () async {
      await seed();
      final json = await sourceSvc.exportJson();

      await targetSvc.restore(targetSvc.parse(json));

      final a = await tables(sourceSvc);
      final b = await tables(targetSvc);
      expect(b.keys, a.keys);
      for (final key in a.keys) {
        expect(b[key], a[key], reason: key);
      }
      // Spot-check the interesting parts.
      expect((a['tasks']! as List), hasLength(3));
      expect((a['taskCompletions']! as List), hasLength(1));
      expect((a['recurrenceExceptions']! as List), hasLength(1));
      expect((a['reminders']! as List), hasLength(2));
      expect((a['subtasks']! as List), hasLength(2));
    });

    test(
      'the restored app behaves the same (current occurrence, trash)',
      () async {
        await seed();
        await targetSvc.restore(targetSvc.parse(await sourceSvc.exportJson()));

        final src = await sourceRepo.watchTasks().first;
        final dst = await targetRepo.watchTasks().first;
        expect(
          dst.map((t) => t.title).toSet(),
          src.map((t) => t.title).toSet(),
        );
        expect(dst.any((t) => t.title == 'Trash'), isFalse); // still deleted
        final r = dst.firstWhere((t) => t.title == 'Water plants');
        expect(r.reminders, hasLength(2));
        expect(r.subtasks, hasLength(2));
        expect(r.dueAt, src.firstWhere((t) => t.title == 'Water plants').dueAt);
      },
    );

    test('summary ignores soft-deleted rows', () async {
      await seed();
      final snap = sourceSvc.parse(await sourceSvc.exportJson());
      expect(snap.summary.tasks, 2);
      expect(snap.summary.categories, 3);
    });

    test(
      'restore replaces what was there and saves a safety copy first',
      () async {
        await seed();
        await targetRepo.createTask(const TaskDraft(title: 'My old task'));

        final result = await targetSvc.restore(
          targetSvc.parse(await sourceSvc.exportJson()),
        );

        final titles = (await targetRepo.watchTasks().first).map(
          (t) => t.title,
        );
        expect(titles, isNot(contains('My old task')));
        expect(titles, contains('Water plants'));

        // The safety copy holds the data from before.
        final before = targetSvc.parse(safety.files[result.safetyCopy.name]!);
        expect(before.tasks.map((t) => t.title), ['My old task']);
      },
    );

    test('restoring a safety copy brings the old data back', () async {
      await seed();
      await targetRepo.createTask(const TaskDraft(title: 'My old task'));
      final result = await targetSvc.restore(
        targetSvc.parse(await sourceSvc.exportJson()),
      );

      await targetSvc.restore(
        targetSvc.parse(safety.files[result.safetyCopy.name]!),
      );
      final titles = (await targetRepo.watchTasks().first).map((t) => t.title);
      expect(titles, ['My old task']);
    });

    test('a failure halfway rolls everything back', () async {
      await seed();
      await targetRepo.createTask(const TaskDraft(title: 'Keep me'));

      // Passes parsing but breaks the title CHECK constraint on insert.
      final doc =
          jsonDecode(await sourceSvc.exportJson()) as Map<String, dynamic>;
      ((doc['tables'] as Map)['tasks'] as List).first['title'] = '';
      final snap = targetSvc.parse(jsonEncode(doc));

      await expectLater(targetSvc.restore(snap), throwsA(anything));

      final titles = (await targetRepo.watchTasks().first).map((t) => t.title);
      expect(titles, ['Keep me']);
      expect(
        await target.select(target.categories).get(),
        hasLength(3),
        reason: 'seeded categories were not wiped',
      );
    });

    test('if the safety copy cannot be written, nothing is replaced', () async {
      await seed();
      await targetRepo.createTask(const TaskDraft(title: 'Keep me'));
      safety.failOnSave = true;

      await expectLater(
        targetSvc.restore(targetSvc.parse(await sourceSvc.exportJson())),
        throwsStateError,
      );
      final titles = (await targetRepo.watchTasks().first).map((t) => t.title);
      expect(titles, ['Keep me']);
    });

    test('file name', () {
      final svc = BackupService(
        source,
        safety,
        clock: () => DateTime(2026, 11, 24, 16, 5),
      );
      expect(svc.suggestedFileName(), 'planner-backup-20261124-1605.json');
    });
  });

  group('validation (nothing is touched on failure)', () {
    Future<Map<String, dynamic>> valid() async {
      await seed();
      return jsonDecode(await sourceSvc.exportJson()) as Map<String, dynamic>;
    }

    void expectRejected(String source, String fragment) {
      expect(
        () => targetSvc.parse(source),
        throwsA(
          isA<BackupException>().having(
            (e) => e.message,
            'message',
            contains(fragment),
          ),
        ),
      );
    }

    test('not json, wrong shape, wrong format', () {
      expectRejected('hello', 'not a valid backup');
      expectRejected('[]', 'not a Planner backup');
      expectRejected('{"format":"other"}', 'not a Planner backup');
    });

    test('version missing, zero or newer than the app', () async {
      final doc = await valid();
      expectRejected(
        jsonEncode({...doc, 'schemaVersion': 'x'}),
        'valid version',
      );
      expectRejected(jsonEncode({...doc, 'schemaVersion': 0}), 'valid version');
      expectRejected(
        jsonEncode({...doc, 'schemaVersion': 99}),
        'newer version',
      );
    });

    test('bad date, no tables, missing table', () async {
      final doc = await valid();
      expectRejected(jsonEncode({...doc, 'createdAt': 'nope'}), 'valid date');
      expectRejected(jsonEncode({...doc, 'tables': 5}), 'no data');
      final tables = {...doc['tables'] as Map<String, dynamic>}
        ..remove('tasks');
      expectRejected(jsonEncode({...doc, 'tables': tables}), '"tasks"');
    });

    test('a damaged row names the table and row', () async {
      final doc = await valid();
      ((doc['tables'] as Map)['tasks'] as List)[1]['isDone'] = 'yes';
      expectRejected(jsonEncode(doc), 'tasks, row 2');
    });

    test('duplicate ids', () async {
      final doc = await valid();
      final tasks = (doc['tables'] as Map)['tasks'] as List;
      tasks[1]['id'] = tasks[0]['id'];
      expectRejected(jsonEncode(doc), 'duplicate id in tasks');
    });

    test('dangling references', () async {
      var doc = await valid();
      ((doc['tables'] as Map)['subtasks'] as List).first['taskId'] = 'ghost';
      expectRejected(jsonEncode(doc), 'subtask has no task');

      doc = jsonDecode(await sourceSvc.exportJson()) as Map<String, dynamic>;
      final rec = ((doc['tables'] as Map)['tasks'] as List).firstWhere(
        (t) => t['categoryId'] != null,
      );
      rec['categoryId'] = 'ghost';
      expectRejected(jsonEncode(doc), 'missing category');
    });

    test('rejecting a file leaves the data alone', () async {
      await targetRepo.createTask(const TaskDraft(title: 'Keep me'));
      expect(() => targetSvc.parse('garbage'), throwsA(isA<BackupException>()));
      expect((await targetRepo.watchTasks().first).map((t) => t.title), [
        'Keep me',
      ]);
    });

    test('an empty database exports and re-imports', () async {
      final snap = targetSvc.parse(await sourceSvc.exportJson());
      expect(snap.tasks, isEmpty);
      await targetSvc.restore(snap);
      expect(await target.select(target.tasks).get(), isEmpty);
    });
  });

  group('FileSafetyCopyStore', () {
    late Directory dir;
    var tick = 0;
    late FileSafetyCopyStore store;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('safety_test_');
      tick = 0;
      store = FileSafetyCopyStore(
        () async => Directory('${dir.path}/nested'),
        keep: 3,
        clock: () => DateTime(2026, 1, 1).add(Duration(minutes: tick++)),
      );
    });
    tearDown(() => dir.delete(recursive: true));

    test('saves, lists newest first and reads back', () async {
      final a = await store.save('A');
      final b = await store.save('B');
      final list = await store.list();
      expect(list.map((c) => c.name), [b.name, a.name]);
      expect(await store.read(a.name), 'A');
    });

    test('keeps only the newest few', () async {
      for (final s in ['1', '2', '3', '4', '5']) {
        await store.save(s);
      }
      final list = await store.list();
      expect(list, hasLength(3));
      expect(await store.read(list.first.name), '5');
      expect(await store.read(list.last.name), '3');
    });

    test('ignores foreign files and refuses odd names', () async {
      await store.save('x');
      await File('${dir.path}/nested/notes.txt').writeAsString('hi');
      expect(await store.list(), hasLength(1));
      expect(() => store.read('../../etc/passwd'), throwsArgumentError);
      expect(() => store.read('notes.txt'), throwsArgumentError);
    });

    test('empty folder lists nothing', () async {
      expect(await store.list(), isEmpty);
    });
  });
}
