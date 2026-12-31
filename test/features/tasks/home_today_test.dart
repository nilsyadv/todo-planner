import 'package:flutter_test/flutter_test.dart';

import '../../support/drawer_nav.dart';
import '../../support/in_list.dart';

import 'package:material_ui/material_ui.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  DateTime day(int offset) =>
      DateTime(today.year, today.month, today.day + offset);

  testWidgets('Today lists only today; search finds the others too', (
    tester,
  ) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    await repo.createTask(TaskDraft(title: 'Today task', dueAt: today));
    await repo.createTask(TaskDraft(title: 'Yesterday task', dueAt: day(-1)));
    await repo.createTask(TaskDraft(title: 'Tomorrow task', dueAt: day(1)));
    await repo.createTask(const TaskDraft(title: 'Someday task'));
    await app.pump(tester);

    expect(inList('Today task'), findsOneWidget);
    expect(inList('Yesterday task'), findsNothing);
    expect(inList('Tomorrow task'), findsNothing);
    expect(inList('Someday task'), findsNothing);

    await searchTasks(tester);
    expect(find.text('4 open tasks'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'someday');
    await tester.pumpAndSettle();
    expect(find.text('1 task'), findsOneWidget);
    expect(find.text('Someday task'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('a repeating task shows on the days it occurs', (tester) async {
    final app = TestApp();
    await DriftTaskRepository(app.db).createTask(
      TaskDraft(
        title: 'Daily stretch',
        dueAt: day(-3),
        repeat: const RepeatRule(frequency: RepeatFrequency.daily),
      ),
    );
    await app.pump(tester);
    expect(inList('Daily stretch'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('a new task is for today by default', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(find.byTooltip('New task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Water plants');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(inList('Water plants'), findsOneWidget);
    final row = await app.db.select(app.db.tasks).getSingle();
    expect(row.hasDueTime, isFalse, reason: 'no time was chosen');
    expect(await app.db.select(app.db.reminders).get(), isEmpty);
    await app.shutDown(tester);
  });
}
