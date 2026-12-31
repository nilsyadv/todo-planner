import 'package:flutter_test/flutter_test.dart';

import '../../support/in_list.dart';

import 'package:material_ui/material_ui.dart' show Size;
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/test_app.dart';

/// Today has no right-hand pane: a task opens as its own page at any size.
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
    expect(inList('Plan trip'), findsOneWidget);
    expect(find.text('Select a task'), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('on a tablet a task opens as its own page', (tester) async {
    final app = TestApp();
    await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Plan trip', dueAt: today));
    await app.pump(tester, size: tablet);
    await tester.tap(inList('Plan trip'));
    await tester.pumpAndSettle();
    expect(find.text('Edit task'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('a phone opens a task as its own page too', (tester) async {
    final app = TestApp();
    await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Plan trip', dueAt: today));
    await app.pump(tester);
    await tester.tap(inList('Plan trip'));
    await tester.pumpAndSettle();
    expect(find.text('Edit task'), findsOneWidget);
    await app.shutDown(tester);
  });
}
