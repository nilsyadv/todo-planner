import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

void main() {
  late AppDatabase db;
  late DriftTaskRepository repo;
  var tick = 0;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tick = 0;
    // Strictly increasing clock so ordering assertions are deterministic.
    repo = DriftTaskRepository(
      db,
      clock: () => DateTime(2026, 1, 1).add(Duration(minutes: tick++)),
    );
  });

  tearDown(() => db.close());

  test('create then read back all fields', () async {
    final id = await repo.createTask(
      TaskDraft(
        title: '  Write report  ',
        notes: 'quarterly',
        priority: Priority.high,
        isStarred: true,
        dueAt: DateTime(2026, 2, 3, 9, 30),
        hasDueTime: true,
        subtaskTitles: const ['outline', '  ', 'draft'],
      ),
    );

    final task = (await repo.watchTask(id).first)!;
    expect(task.title, 'Write report');
    expect(task.notes, 'quarterly');
    expect(task.priority, Priority.high);
    expect(task.isStarred, isTrue);
    expect(task.isDone, isFalse);
    expect(task.dueAt, DateTime(2026, 2, 3, 9, 30));
    expect(task.hasDueTime, isTrue);
    expect(task.subtasks.map((s) => s.title), ['outline', 'draft']);
  });

  test('blank notes are stored as null', () async {
    final id = await repo.createTask(const TaskDraft(title: 'a', notes: '   '));
    expect((await repo.watchTask(id).first)!.notes, isNull);
  });

  test('update changes scalar fields and bumps updatedAt', () async {
    final id = await repo.createTask(const TaskDraft(title: 'old'));
    final before = (await repo.watchTask(id).first)!;

    await repo.updateTask(
      id,
      const TaskDraft(title: 'new', priority: Priority.low),
    );

    final after = (await repo.watchTask(id).first)!;
    expect(after.title, 'new');
    expect(after.priority, Priority.low);
    expect(after.updatedAt.isAfter(before.updatedAt), isTrue);
  });

  test('setDone sets and clears completedAt', () async {
    final id = await repo.createTask(const TaskDraft(title: 'a'));

    await repo.setDone(id, true);
    var task = (await repo.watchTask(id).first)!;
    expect(task.isDone, isTrue);
    expect(task.completedAt, isNotNull);

    await repo.setDone(id, false);
    task = (await repo.watchTask(id).first)!;
    expect(task.isDone, isFalse);
    expect(task.completedAt, isNull);
  });

  test('soft delete hides task, restore brings it back, row is kept', () async {
    final id = await repo.createTask(const TaskDraft(title: 'a'));

    await repo.deleteTask(id);
    expect(await repo.watchTasks().first, isEmpty);
    expect(await repo.watchTask(id).first, isNull);
    expect(await db.select(db.tasks).get(), hasLength(1));

    await repo.restoreTask(id);
    expect((await repo.watchTasks().first).map((t) => t.id), [id]);
  });

  group('subtasks', () {
    test('add keeps order, toggle, rename, delete', () async {
      final id = await repo.createTask(const TaskDraft(title: 'a'));
      await repo.addSubtask(id, 'one');
      await repo.addSubtask(id, 'two');
      await repo.addSubtask(id, '   '); // ignored

      var task = (await repo.watchTask(id).first)!;
      expect(task.subtasks.map((s) => s.title), ['one', 'two']);

      await repo.setSubtaskDone(task.subtasks[0].id, true);
      await repo.renameSubtask(task.subtasks[1].id, 'second');
      task = (await repo.watchTask(id).first)!;
      expect(task.doneSubtaskCount, 1);
      expect(task.subtasks[1].title, 'second');

      await repo.deleteSubtask(task.subtasks[0].id);
      task = (await repo.watchTask(id).first)!;
      expect(task.subtasks.map((s) => s.title), ['second']);
    });

    test('subtask change touches parent updatedAt', () async {
      final id = await repo.createTask(const TaskDraft(title: 'a'));
      final before = (await repo.watchTask(id).first)!.updatedAt;
      await repo.addSubtask(id, 'x');
      final after = (await repo.watchTask(id).first)!.updatedAt;
      expect(after.isAfter(before), isTrue);
    });
  });

  test('watchTasks emits again after a change', () async {
    final stream = repo.watchTasks();
    final expectation = expectLater(
      stream.map((l) => l.length),
      emitsInOrder([0, 1]),
    );
    await Future<void>.delayed(Duration.zero);
    await repo.createTask(const TaskDraft(title: 'a'));
    await expectation;
  });
}
