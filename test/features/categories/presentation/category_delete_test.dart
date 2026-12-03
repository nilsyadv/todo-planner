import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../../support/drawer_nav.dart';
import '../../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  Future<String> categoryId(TestApp app, String name) async {
    final rows = await app.db.select(app.db.categories).get();
    return rows.firstWhere((c) => c.name == name).id;
  }

  testWidgets('a category with tasks cannot be deleted: a popup says why', (
    tester,
  ) async {
    final app = TestApp();
    final study = await categoryId(app, 'Study');
    final repo = DriftTaskRepository(app.db);
    await repo.createTask(TaskDraft(title: 'Read', categoryId: study));
    await repo.createTask(TaskDraft(title: 'Write', categoryId: study));
    await app.pump(tester);
    await openFromDrawer(tester, 'Categories');

    expect(find.text('2 tasks'), findsOneWidget, reason: 'count on the list');
    await tester.tap(find.byTooltip('Delete Study'));
    await tester.pumpAndSettle();
    expect(find.text('Can\'t delete "Study"'), findsOneWidget);
    expect(
      find.textContaining('2 tasks still use this category'),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Study'), findsOneWidget, reason: 'still there');
    await app.shutDown(tester);
  });

  testWidgets('an empty category asks first, then goes', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'Categories');
    expect(find.text('No tasks'), findsWidgets);
    await tester.tap(find.byTooltip('Delete Work'));
    await tester.pumpAndSettle();
    expect(find.text('Delete "Work"?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Work'), findsNothing);
    await app.shutDown(tester);
  });
}
