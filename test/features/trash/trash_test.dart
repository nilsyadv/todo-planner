import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/drawer_nav.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);

  testWidgets('a deleted task can be restored from Recently deleted', (
    tester,
  ) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    final id = await repo.createTask(
      TaskDraft(title: 'Follow up on open items', dueAt: today),
    );
    await repo.deleteTask(id);
    await app.pump(tester);
    expect(find.text('Follow up on open items'), findsNothing);

    await openFromDrawer(tester, 'Recently deleted');
    expect(find.text('Follow up on open items'), findsOneWidget);
    await tester.tap(find.text('Restore'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Restored "Follow up on open items"'), findsOneWidget);

    expect(
      (await repo.watchTasks().first).single.title,
      'Follow up on open items',
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Nothing deleted'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('empty when nothing was deleted', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'Recently deleted');
    expect(find.text('Nothing deleted'), findsOneWidget);
    await app.shutDown(tester);
  });

  test('newest deletion first', () async {
    final app = TestApp();
    var t = DateTime(2026, 11, 29, 10);
    final repo = DriftTaskRepository(
      app.db,
      clock: () => t = t.add(const Duration(minutes: 1)),
    );
    final a = await repo.createTask(const TaskDraft(title: 'first'));
    final b = await repo.createTask(const TaskDraft(title: 'second'));
    await repo.deleteTask(a);
    await repo.deleteTask(b);
    final list = await repo.watchDeletedTasks().first;
    expect(list.map((t) => t.title), ['second', 'first']);
    await app.db.close();
  });
}
