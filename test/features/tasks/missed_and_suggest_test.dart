import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/categories/domain/category.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/category_suggestion.dart';
import 'package:planner/features/tasks/domain/reschedule.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/task_builders.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  // Fri 27 Nov 2026, 14:00.
  final now = DateTime(2026, 11, 27, 14);

  group('planReschedule', () {
    test('only open one-off tasks from a past day are missed', () {
      final tasks = [
        oneOff('old', due: DateTime(2026, 11, 20)),
        oneOff('done', due: DateTime(2026, 11, 20), done: true),
        oneOff('today', due: DateTime(2026, 11, 27, 9), hasTime: true),
        oneOff('future', due: DateTime(2026, 12, 1)),
        oneOff('undated'),
        daily('series', start: DateTime(2026, 11, 1, 9)),
      ];
      expect(missedTasks(tasks, now).map((t) => t.id), ['old']);
    });

    test('date-only tasks move to today', () {
      final plan = planReschedule([
        oneOff('a', due: DateTime(2026, 11, 20)),
      ], now);
      expect(plan.single.to, DateTime(2026, 11, 27));
    });

    test(
      'a timed task keeps its time; a passed time becomes the next hour',
      () {
        final plan = planReschedule([
          oneOff('late', due: DateTime(2026, 11, 20, 9, 30), hasTime: true),
          oneOff('later', due: DateTime(2026, 11, 21, 18, 15), hasTime: true),
        ], now);
        final byId = {for (final r in plan) r.task.id: r.to};
        expect(byId['later'], DateTime(2026, 11, 27, 18, 15));
        expect(
          byId['late'],
          DateTime(2026, 11, 27, 15),
          reason: '09:30 passed',
        );
      },
    );

    test('at most 5 a day, counting what is already due', () {
      final tasks = [
        for (var i = 0; i < 4; i++)
          oneOff('m$i', due: DateTime(2026, 11, 20 + i)),
        oneOff('today1', due: DateTime(2026, 11, 27)),
        oneOff('today2', due: DateTime(2026, 11, 27)),
        oneOff('today3', due: DateTime(2026, 11, 27)),
      ];
      final plan = planReschedule(tasks, now);
      // Today has 3, room for 2; the other two go to tomorrow.
      final days = plan.map((r) => r.to.day).toList()..sort();
      expect(days, [27, 27, 28, 28]);
    });

    test('high priority goes first', () {
      final c = DateTime(2026, 1, 1);
      Task t(String id, Priority p, DateTime due) => Task(
        id: id,
        title: id,
        priority: p,
        isStarred: false,
        isDone: false,
        hasDueTime: false,
        createdAt: c,
        updatedAt: c,
        dueAt: due,
      );
      final plan = planReschedule(
        [
          t('low', Priority.low, DateTime(2026, 11, 1)),
          t('high', Priority.high, DateTime(2026, 11, 10)),
        ],
        now,
        perDay: 1,
      );
      expect(plan.first.task.id, 'high');
      expect(plan.first.to, DateTime(2026, 11, 27));
      expect(plan.last.to, DateTime(2026, 11, 28));
    });
  });

  group('suggestCategory', () {
    const cats = [
      Category(id: 'p', name: 'Personal', colorValue: 1, sortOrder: 0),
      Category(id: 'w', name: 'Work', colorValue: 1, sortOrder: 1),
      Category(id: 's', name: 'Study', colorValue: 1, sortOrder: 2),
    ];

    test('hint words pick the category', () {
      expect(suggestCategory('Send the report to the client', cats)?.id, 'w');
      expect(suggestCategory('Revise for the exam', cats)?.id, 's');
      expect(suggestCategory('Buy groceries', cats)?.id, 'p');
    });

    test('a category name in the title wins', () {
      expect(suggestCategory('Study group at 5', cats)?.id, 's');
    });

    test('no guess when nothing fits or there is nothing to match', () {
      expect(suggestCategory('xyz', cats), isNull);
      expect(suggestCategory('Buy groceries', const []), isNull);
      expect(suggestCategory('', cats), isNull);
    });
  });

  testWidgets('the home page offers to move missed tasks, with undo', (
    tester,
  ) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    final old = DateTime.now().subtract(const Duration(days: 5));
    await repo.createTask(
      TaskDraft(
        title: 'Pay bill',
        dueAt: DateTime(old.year, old.month, old.day),
      ),
    );
    await app.pump(tester);

    expect(find.text('1 task slipped past its day'), findsOneWidget);
    await tester.tap(find.text('Move to today'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Moved 1 task'), findsOneWidget);
    expect(find.text('1 task slipped past its day'), findsNothing);

    await tester.tap(find.text('Undo'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('1 task slipped past its day'), findsOneWidget);
    await app.shutDown(tester);
  });
}
