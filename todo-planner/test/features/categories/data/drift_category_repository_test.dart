import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/categories/data/drift_category_repository.dart';
import 'package:planner/features/categories/domain/category.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

void main() {
  late AppDatabase db;
  late DriftCategoryRepository categories;
  late DriftTaskRepository tasks;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    categories = DriftCategoryRepository(db);
    tasks = DriftTaskRepository(db);
  });

  tearDown(() => db.close());

  test('default categories are seeded on first create', () async {
    final list = await categories.watchCategories().first;
    expect(list.map((c) => c.name), ['Personal', 'Work', 'Study']);
  });

  test('create appends, update edits', () async {
    final id = await categories.createCategory('  Gym ', 0xFF000000);
    var list = await categories.watchCategories().first;
    expect(list.last.name, 'Gym');

    await categories.updateCategory(id, 'Fitness', 0xFFFFFFFF);
    list = await categories.watchCategories().first;
    expect(list.last.name, 'Fitness');
    expect(list.last.colorValue, 0xFFFFFFFF);
  });

  test('an unused category can be deleted', () async {
    final catId = await categories.createCategory('Temp', 0xFF123456);
    expect(await categories.countTasks(catId), 0);
    await categories.deleteCategory(catId);
    final list = await categories.watchCategories().first;
    expect(list.any((c) => c.id == catId), isFalse);
  });

  test(
    'a category with tasks cannot be deleted (finished ones count)',
    () async {
      final catId = await categories.createCategory('Busy', 0xFF123456);
      final open = await tasks.createTask(
        TaskDraft(title: 'a', categoryId: catId),
      );
      final done = await tasks.createTask(
        TaskDraft(title: 'b', categoryId: catId),
      );
      await tasks.setDone(done, true);
      expect(await categories.countTasks(catId), 2);

      await expectLater(
        categories.deleteCategory(catId),
        throwsA(
          isA<CategoryInUseException>().having((e) => e.taskCount, 'count', 2),
        ),
      );
      // Nothing changed.
      final list = await categories.watchCategories().first;
      expect(list.any((c) => c.id == catId), isTrue);
      expect((await tasks.watchTask(open).first)!.categoryId, catId);
    },
  );

  test('deleted tasks no longer block it; moving them frees it too', () async {
    final catId = await categories.createCategory('Busy', 0xFF123456);
    final a = await tasks.createTask(TaskDraft(title: 'a', categoryId: catId));
    final b = await tasks.createTask(TaskDraft(title: 'b', categoryId: catId));

    await tasks.deleteTask(a); // soft delete
    expect(await categories.countTasks(catId), 1);
    await tasks.updateTask(b, const TaskDraft(title: 'b'));
    expect(await categories.countTasks(catId), 0);

    await categories.deleteCategory(catId);
    final list = await categories.watchCategories().first;
    expect(list.any((c) => c.id == catId), isFalse);
  });

  test('foreign keys are enforced', () async {
    expect(
      () => tasks.createTask(const TaskDraft(title: 'a', categoryId: 'nope')),
      throwsA(anything),
    );
  });
}
