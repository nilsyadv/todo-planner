import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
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

  testWidgets('the home list shows only today; No date adds undated ones', (
    tester,
  ) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    await repo.createTask(TaskDraft(title: 'Today task', dueAt: today));
    await repo.createTask(TaskDraft(title: 'Yesterday task', dueAt: day(-1)));
    await repo.createTask(TaskDraft(title: 'Tomorrow task', dueAt: day(1)));
    await repo.createTask(const TaskDraft(title: 'Someday task'));
    await app.pump(tester);

    expect(find.text('Today task'), findsOneWidget);
    expect(find.text('Yesterday task'), findsNothing);
    expect(find.text('Tomorrow task'), findsNothing);
    expect(find.text('Someday task'), findsNothing);

    await tester.tap(find.text('No date'));
    await tester.pumpAndSettle();
    expect(find.text('Someday task'), findsOneWidget);
    expect(find.text('Today task'), findsOneWidget);
    expect(find.text('Tomorrow task'), findsNothing);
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
    expect(find.text('Daily stretch'), findsOneWidget);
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
    expect(find.text('Water plants'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('tapping a day stays on the page and lists that day', (
    tester,
  ) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    await repo.createTask(TaskDraft(title: 'Today task', dueAt: today));
    await repo.createTask(TaskDraft(title: 'Tomorrow task', dueAt: day(1)));
    await repo.createTask(TaskDraft(title: 'Day after task', dueAt: day(2)));
    await app.pump(tester);
    expect(find.text('Today task'), findsOneWidget);

    // The strip's second pill is tomorrow.
    await tester.tap(
      find.bySemanticsLabel(DateFormat.MMMMEEEEd().format(day(1))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tomorrow task'), findsOneWidget);
    expect(find.text('Today task'), findsNothing);
    expect(find.text('Day after task'), findsNothing);
    // Still the home page: its greeting and the new-task button are there.
    expect(find.textContaining("What's up"), findsOneWidget);
    expect(find.byTooltip('New task'), findsOneWidget);
    expect(find.textContaining('TASKS ON'), findsOneWidget);

    // Back to today.
    await tester.tap(
      find.bySemanticsLabel(DateFormat.MMMMEEEEd().format(today)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Today task'), findsOneWidget);
    expect(find.text('Tomorrow task'), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('a day with nothing says so and + adds a task for it', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(
      find.bySemanticsLabel(DateFormat.MMMMEEEEd().format(day(3))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nothing planned this day'), findsOneWidget);
    expect(find.text('Start from a template'), findsNothing);

    await tester.tap(find.byTooltip('New task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Dentist');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    // Created for the chosen day, so it shows on that day's list.
    expect(find.text('Dentist'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('the week strip names days with three letters', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    for (var i = 0; i < 7; i++) {
      final name = DateFormat.E().format(day(i));
      expect(name.length, 3, reason: name);
      expect(find.text(name), findsWidgets, reason: name);
    }
    await app.shutDown(tester);
  });
}
