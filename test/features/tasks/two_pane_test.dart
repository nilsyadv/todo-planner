import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size;
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/test_app.dart';

/// The home page has no right-hand pane any more: on a tablet it is the same
/// single column (a grid) as on a phone, and a task opens as its own page.
void main() {
  setUpAll(TestApp.setUpAll);

  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  const tablet = Size(1280, 800);

  testWidgets('a tablet shows no "Select a task" pane', (tester) async {
    final app = TestApp();
    await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Plan trip', dueAt: today));
    await app.pump(tester, size: tablet);
    expect(find.text('Plan trip'), findsOneWidget);
    expect(find.text('Select a task'), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('on a tablet a task opens as its own page', (tester) async {
    final app = TestApp();
    await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Plan trip', dueAt: today));
    await app.pump(tester, size: tablet);
    await tester.tap(find.text('Plan trip'));
    await tester.pumpAndSettle();
    expect(find.text('Edit task'), findsOneWidget);
    expect(find.textContaining("What's up"), findsNothing, reason: 'new page');
    await app.shutDown(tester);
  });

  testWidgets('a phone opens a task as its own page too', (tester) async {
    final app = TestApp();
    await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Plan trip', dueAt: today));
    await app.pump(tester);
    await tester.tap(find.text('Plan trip'));
    await tester.pumpAndSettle();
    expect(find.text('Edit task'), findsOneWidget);
    await app.shutDown(tester);
  });
}
