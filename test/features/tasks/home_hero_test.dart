import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/calendar.dart';
import 'package:planner/features/tasks/domain/day_breakdown.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  DayEntry entry(String id, String? category, OccurrenceStatus status) =>
      DayEntry(
        task: Task(
          id: id,
          title: id,
          categoryId: category,
          priority: Priority.none,
          isStarred: false,
          isDone: false,
          hasDueTime: false,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
        at: DateTime(2026, 12, 7),
        status: status,
      );

  group('breakdownByCategory', () {
    test('counts done and planned per category, biggest first', () {
      final a = breakdownByCategory([
        entry('1', 'work', OccurrenceStatus.done),
        entry('2', 'work', OccurrenceStatus.open),
        entry('3', 'work', OccurrenceStatus.open),
        entry('4', 'home', OccurrenceStatus.done),
        entry('5', null, OccurrenceStatus.open),
      ]);
      expect(a.map((e) => e.categoryId), ['work', 'home', null]);
      expect((a.first.done, a.first.planned), (1, 3));
      expect(a.first.ratio, closeTo(1 / 3, 1e-9));
    });

    test('skipped entries never count as planned', () {
      final a = breakdownByCategory([
        entry('1', 'work', OccurrenceStatus.skipped),
        entry('2', 'work', OccurrenceStatus.done),
      ]);
      expect((a.single.done, a.single.planned), (1, 1));
      expect(breakdownByCategory([]), isEmpty);
    });
  });

  group('home hero', () {
    testWidgets('shows the weekday, the percentage and each area', (
      tester,
    ) async {
      final app = TestApp();
      final n = DateTime.now();
      final today = DateTime(n.year, n.month, n.day);
      final repo = DriftTaskRepository(app.db);
      final cat = (await app.db.select(app.db.categories).get()).first;
      final a = await repo.createTask(
        TaskDraft(title: 'One', dueAt: today, categoryId: cat.id),
      );
      await repo.createTask(
        TaskDraft(title: 'Two', dueAt: today, categoryId: cat.id),
      );
      await repo.setDone(a, true);
      await app.pump(tester);

      expect(find.text(DateFormat.EEEE().format(today)), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.textContaining('${cat.name}  1/2'), findsOneWidget);
      expect(find.text('1 of 2 done · 1 to go'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('a day in the week strip switches the page to that day', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      await tester.tap(
        find.bySemanticsLabel(DateFormat.MMMMEEEEd().format(tomorrow)),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(DateFormat.EEEE().format(tomorrow)),
        findsOneWidget,
        reason: 'the hero shows the chosen day',
      );
      expect(find.text('Nothing scheduled this day'), findsOneWidget);
      await app.shutDown(tester);
    });
  });

  group('top pills', () {
    testWidgets('Today, Calendar and Progress switch the main tab', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await tester.tap(find.text('Calendar').first);
      await tester.pumpAndSettle();
      expect(find.text('Day'), findsWidgets);
      await tester.tap(find.text('Today').first);
      await tester.pumpAndSettle();
      expect(find.text('Nothing scheduled today'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('Habits opens its page', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await tester.ensureVisible(find.text('Habits'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Habits'));
      await tester.pumpAndSettle();
      expect(find.text('No habits yet'), findsOneWidget);
      await app.shutDown(tester);
    });
  });
}
