import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/reschedule.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/task_builders.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);

  group('moveToDay / nextWeekday', () {
    test('a date-only task becomes the date', () {
      final t = oneOff('a', due: DateTime(2026, 11, 20));
      expect(moveToDay(t, DateTime(2026, 11, 30)), DateTime(2026, 11, 30));
    });

    test('a timed task keeps its time of day', () {
      final t = oneOff('a', due: DateTime(2026, 11, 20, 18, 45), hasTime: true);
      expect(
        moveToDay(t, DateTime(2026, 11, 30)),
        DateTime(2026, 11, 30, 18, 45),
      );
    });

    test('next Monday is always in the future', () {
      // Sun 29 Nov 2026 -> Mon 30 Nov; Mon 30 Nov -> Mon 7 Dec.
      expect(
        nextWeekday(DateTime(2026, 11, 29), DateTime.monday),
        DateTime(2026, 11, 30),
      );
      expect(
        nextWeekday(DateTime(2026, 11, 30, 15), DateTime.monday),
        DateTime(2026, 12, 7),
      );
    });
  });

  testWidgets('swiping right completes the task and keeps the card', (
    tester,
  ) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    await repo.createTask(TaskDraft(title: 'Water plants', dueAt: today));
    await app.pump(tester);

    await tester.drag(find.text('Water plants'), const Offset(500, 0));
    await tester.pumpAndSettle();

    final tasks = await repo.watchTasks().first;
    expect(tasks.single.isDone, isTrue);
    expect(find.text('Water plants'), findsOneWidget, reason: 'card stays');
    await app.shutDown(tester);
  });

  testWidgets('swiping right again undoes it', (tester) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    final id = await repo.createTask(
      TaskDraft(title: 'Water plants', dueAt: today),
    );
    await repo.setDone(id, true);
    await app.pump(tester);

    await tester.drag(find.text('Water plants'), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect((await repo.watchTasks().first).single.isDone, isFalse);
    await app.shutDown(tester);
  });

  testWidgets('swiping left asks before deleting', (tester) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    await repo.createTask(TaskDraft(title: 'Water plants', dueAt: today));
    await app.pump(tester);

    await tester.drag(find.text('Water plants'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Delete this task?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await repo.watchTasks().first, hasLength(1));
    await app.shutDown(tester);
  });

  testWidgets('long press: move to tomorrow, then undo', (tester) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    await repo.createTask(TaskDraft(title: 'Call dentist', dueAt: today));
    await app.pump(tester);

    await tester.longPress(find.text('Call dentist'));
    await tester.pumpAndSettle();
    expect(find.text('Move to tomorrow'), findsOneWidget);
    await tester.tap(find.text('Move to tomorrow'));
    // A few frames: the sheet slides away, then its route is removed.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    expect(find.text('Moved to tomorrow'), findsOneWidget);
    final moved = (await repo.watchTasks().first).single;
    expect(moved.dueAt, DateTime(today.year, today.month, today.day + 1));
    expect(find.text('Call dentist'), findsNothing, reason: 'not today now');

    await tester.tap(find.text('Undo'));
    await tester.pump(const Duration(milliseconds: 600));
    expect((await repo.watchTasks().first).single.dueAt, today);
    await app.shutDown(tester);
  });

  testWidgets('long press on a repeating task offers no date moves', (
    tester,
  ) async {
    final app = TestApp();
    await DriftTaskRepository(app.db).createTask(
      TaskDraft(
        title: 'Stretch',
        dueAt: today,
        repeat: const RepeatRule(frequency: RepeatFrequency.daily),
      ),
    );
    await app.pump(tester);
    await tester.longPress(find.text('Stretch'));
    await tester.pumpAndSettle();
    expect(find.text('Move to tomorrow'), findsNothing);
    expect(find.text('Delete'), findsOneWidget);
    await app.shutDown(tester);
  });
}
