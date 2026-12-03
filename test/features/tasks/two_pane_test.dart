import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size;
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  const tablet = Size(1280, 800);

  testWidgets('a tablet shows the list and a hint for the open task', (
    tester,
  ) async {
    final app = TestApp();
    await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Plan trip', dueAt: today));
    await app.pump(tester, size: tablet);
    expect(find.text('Plan trip'), findsOneWidget);
    expect(find.text('Select a task'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('tapping a task opens it beside the list, no new page', (
    tester,
  ) async {
    final app = TestApp();
    await DriftTaskRepository(app.db).createTask(
      TaskDraft(title: 'Plan trip', dueAt: today, notes: 'Book hotel'),
    );
    await app.pump(tester, size: tablet);

    await tester.tap(find.text('Plan trip'));
    await tester.pumpAndSettle();

    expect(find.text('Edit task'), findsOneWidget, reason: 'editor in pane');
    expect(find.text('Select a task'), findsNothing);
    // The list is still there: this is the same page.
    expect(find.textContaining("What's up"), findsOneWidget);
    expect(find.byTooltip('New task'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('deleting from the pane empties it', (tester) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    await repo.createTask(TaskDraft(title: 'Plan trip', dueAt: today));
    await app.pump(tester, size: tablet);
    await tester.tap(find.text('Plan trip'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Select a task'), findsOneWidget);
    expect(await repo.watchTasks().first, isEmpty);
    await tester.pump(const Duration(seconds: 3));
    await app.shutDown(tester);
  });

  testWidgets('a phone still opens a task as its own page', (tester) async {
    final app = TestApp();
    await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Plan trip', dueAt: today));
    await app.pump(tester); // default phone size
    expect(find.text('Select a task'), findsNothing);
    await tester.tap(find.text('Plan trip'));
    await tester.pumpAndSettle();
    expect(find.text('Edit task'), findsOneWidget);
    expect(find.textContaining("What's up"), findsNothing, reason: 'new page');
    await app.shutDown(tester);
  });
}
