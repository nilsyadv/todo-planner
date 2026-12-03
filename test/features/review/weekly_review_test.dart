import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/categories/domain/category.dart';
import 'package:planner/features/habits/domain/habit.dart';
import 'package:planner/features/review/domain/weekly_review.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/drawer_nav.dart';
import '../../support/task_builders.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  // Week of Mon 23 Nov 2026; "now" is Thu 26 Nov noon.
  final monday = DateTime(2026, 11, 23);
  final now = DateTime(2026, 11, 26, 12);

  WeeklyReview review(
    List<Task> tasks, {
    List<Habit> habits = const [],
    Map<String, Set<String>> done = const {},
  }) => computeWeeklyReview(
    tasks: tasks,
    categories: const [
      Category(id: 'c1', name: 'Work', colorValue: 1, sortOrder: 0),
    ],
    habits: habits,
    habitDoneDays: done,
    weekStart: monday,
    now: now,
  );

  test('counts done, missed (past and open) and the best day', () {
    final r = review([
      oneOff('a', due: DateTime(2026, 11, 23, 9), done: true),
      oneOff('b', due: DateTime(2026, 11, 24, 9), done: true),
      oneOff('c', due: DateTime(2026, 11, 24, 10), done: true),
      oneOff('d', due: DateTime(2026, 11, 25, 9)), // open + past = missed
      oneOff('e', due: DateTime(2026, 11, 28, 9)), // open, future
      oneOff('f', due: DateTime(2026, 12, 3, 9)), // other week
    ]);
    expect(r.planned, 5);
    expect(r.completed, 3);
    expect(r.missed, 1);
    expect(r.rate, closeTo(0.6, 1e-9));
    expect(r.bestDay, 1, reason: 'Tuesday has two');
    expect(r.doneByDay, [1, 2, 0, 0, 0, 0, 0]);
  });

  test('top category is the one with the most completed tasks', () {
    final c = DateTime(2026, 1, 1);
    Task inWork(String id) => Task(
      id: id,
      title: id,
      priority: Priority.none,
      isStarred: false,
      isDone: true,
      hasDueTime: false,
      createdAt: c,
      updatedAt: c,
      dueAt: DateTime(2026, 11, 24, 9),
      completedAt: DateTime(2026, 11, 24, 9),
      categoryId: 'c1',
    );
    expect(review([inWork('x'), inWork('y')]).topCategory, 'Work');
    expect(
      review([oneOff('z', due: DateTime(2026, 11, 24), done: true)])
          .topCategory,
      isNull,
    );
  });

  test('an empty week is empty; the text still reads well', () {
    final r = review([]);
    expect(r.isEmpty, isTrue);
    expect(r.rate, isNull);
    expect(r.bestDay, isNull);
  });

  test('habits: ticked days over scheduled days up to today', () {
    final h = Habit(
      id: 'h1',
      name: 'Read',
      colorValue: 1,
      weekdays: everyWeekday,
      createdAt: DateTime(2026, 11, 1),
    );
    final r = review(
      [],
      habits: [h],
      done: {
        'h1': {'2026-11-23', '2026-11-24'},
      },
    );
    // Mon..Thu are up to "today": 4 scheduled, 2 ticked.
    expect((r.habitsDone, r.habitsScheduled), (2, 4));
  });

  test('the copy text names the numbers', () {
    final r = review([
      oneOff('a', due: DateTime(2026, 11, 24, 9), done: true),
      oneOff('b', due: DateTime(2026, 11, 25, 9)),
    ]);
    final text = r.toText();
    expect(text, contains('Tasks: 1 of 2 done (50%)'));
    expect(text, contains('Missed: 1'));
    expect(text, contains('Best day: Tuesday'));
  });

  test('focus time is formatted', () {
    expect(formatFocus(25 * 60), '25 min');
    expect(formatFocus(65 * 60), '1 h 05 min');
  });

  testWidgets('Progress opens the weekly review', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'Mine');
    await tester.tap(find.text('Weekly review'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing planned this week.'), findsOneWidget);
    expect(find.byTooltip('Previous week'), findsOneWidget);
    await app.shutDown(tester);
  });
}
