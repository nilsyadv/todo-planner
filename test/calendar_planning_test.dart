import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/goals/data/drift_goal_repository.dart';
import 'package:planner/features/goals/domain/goal.dart';
import 'package:planner/features/shell/presentation/top_nav.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/reschedule.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:planner/features/tasks/presentation/widgets/calendar_entry_tile.dart';
import 'package:planner/features/tasks/presentation/widgets/month_tiles.dart';
import 'package:planner/features/tasks/presentation/widgets/plan_list.dart';
import 'package:planner/features/tasks/presentation/widgets/week_time_grid.dart';

import 'support/drawer_nav.dart';
import 'support/test_app.dart';

/// Planning on the calendar: "To plan", dragging and tapping an hour.
void main() {
  setUpAll(TestApp.setUpAll);

  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);

  Task task(
    String id, {
    DateTime? due,
    String? goal,
    bool done = false,
    Priority priority = Priority.none,
  }) => Task(
    id: id,
    title: id,
    goalId: goal,
    isDone: done,
    isStarred: false,
    hasDueTime: false,
    priority: priority,
    dueAt: due,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  test('to plan: missed first, then goal steps, then the rest', () {
    final now = DateTime(2026, 6, 10, 12);
    final list = tasksToPlan([
      task('plain'),
      task('important', priority: Priority.high),
      task('step', goal: 'g'),
      task('late', due: DateTime(2026, 6, 9)),
      task('older', due: DateTime(2026, 6, 2)),
      task('today', due: DateTime(2026, 6, 10)),
      task('finished', done: true),
    ], now);
    expect(
      [for (final t in list) t.id],
      ['older', 'late', 'step', 'important', 'plain'],
    );
  });

  test('a point on the grid is rounded down to its half hour', () {
    final d = DateTime(2026, 6, 10);
    expect(halfHourAt(d, 9.4), DateTime(2026, 6, 10, 9));
    expect(halfHourAt(d, 9.6), DateTime(2026, 6, 10, 9, 30));
    expect(halfHourAt(d, -1), d);
    expect(halfHourAt(d, 30), DateTime(2026, 6, 10, 23, 30));
  });

  Future<void> hold(WidgetTester tester, Finder from, Offset to) async {
    final g = await tester.startGesture(tester.getCenter(from));
    await tester.pump(const Duration(milliseconds: 400));
    await g.moveTo(to - const Offset(0, 20));
    await tester.pump();
    await g.moveTo(to);
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
  }

  Future<void> closePopup(WidgetTester tester, String button) async {
    await tester.tap(find.text(button).last);
    await tester.pumpAndSettle();
  }

  const wide = Size(1400, 900);

  testWidgets('navigation is in the header row when it fits', (tester) async {
    for (final (width, sameRow) in [
      (1400.0, true),
      (1300.0, true),
      (1200.0, false),
    ]) {
      final app = TestApp();
      await app.pump(tester, size: Size(width, 900));
      await openFromDrawer(tester, 'Calendar');
      for (final mode in ['Day', 'Week', 'Month']) {
        await tester.tap(find.text(mode));
        await tester.pumpAndSettle();
        expect(find.byType(TopNav), findsOneWidget);
        final nav = tester.getCenter(find.byType(TopNav));
        final add = tester.getCenter(find.text('Add task'));
        expect((nav.dy - add.dy).abs() < 2, sameRow, reason: '$width $mode');
        expect(nav.dx, closeTo(width / 2, 1));
      }
      await app.shutDown(tester);
    }
  });

  testWidgets('goals and progress: one header row when it fits', (
    tester,
  ) async {
    for (final (width, sameRow) in [
      (1400.0, true),
      (1100.0, true),
      (900.0, false),
    ]) {
      final app = TestApp();
      await app.pump(tester, size: Size(width, 900));
      for (final (page, right) in [
        ('Goals', 'New goal'),
        ('Progress', 'Month'),
        ('Habits', 'New habit'),
        ('Notes', 'New note'),
        ('Money', DateFormat.yMMMM().format(DateTime.now())),
        ('Categories', 'Templates'),
      ]) {
        await openFromDrawer(tester, page);
        expect(find.byType(TopNav), findsOneWidget);
        final nav = tester.getCenter(find.byType(TopNav));
        final y = tester.getCenter(find.text(right)).dy;
        expect((nav.dy - y).abs() < 2, sameRow, reason: '$width $page');
        expect(nav.dx, closeTo(width / 2, 1));
      }
      await app.shutDown(tester);
    }
  });

  testWidgets('month: drag a goal step onto a day, undo, then use +', (
    tester,
  ) async {
    final app = TestApp();
    final goal = await DriftGoalRepository(app.db).createGoal(
      title: 'Portfolio',
      month: monthKey(today),
      kind: GoalKind.steps,
    );
    await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Write texts', goalId: goal));
    await app.pump(tester, size: wide);
    await openFromDrawer(tester, 'Calendar');
    Future<TaskDueRow> row() async {
      final r = await app.db.select(app.db.tasks).getSingle();
      return (due: r.dueAt, timed: r.hasDueTime);
    }

    expect(find.text('To plan (1)'), findsOneWidget);
    expect(find.text('Portfolio'), findsOneWidget);

    // The 15th is always inside the month grid.
    final day = find.descendant(
      of: find.byType(MonthTiles),
      matching: find.text('15'),
    );
    await hold(tester, find.text('Write texts'), tester.getCenter(day));
    expect((await row()).due, DateTime(today.year, today.month, 15));
    expect((await row()).timed, isFalse);
    await closePopup(tester, 'Undo');
    expect((await row()).due, isNull);

    await tester.tap(find.byTooltip('Plan for today'));
    await tester.pumpAndSettle();
    expect((await row()).due, today);
    expect(find.byType(PlanList), findsOneWidget);
    expect(find.text('To plan (1)'), findsNothing);
    expect(find.byType(CalendarEntryTile), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('day: drag to an hour sets the time and a reminder', (
    tester,
  ) async {
    final app = TestApp();
    await DriftTaskRepository(app.db)
        .createTask(const TaskDraft(title: 'Call the bank'));
    await app.pump(tester, size: wide);
    await openFromDrawer(tester, 'Calendar');
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    final grid = tester.getRect(find.byType(WeekTimeGrid));
    await hold(tester, find.text('Call the bank'), grid.center);
    final r = await app.db.select(app.db.tasks).getSingle();
    expect(r.hasDueTime, isTrue);
    final due = r.dueAt!;
    expect(DateTime(due.year, due.month, due.day), today);
    expect(due.minute % 30, 0);
    expect(await app.db.select(app.db.reminders).get(), hasLength(1));
    await closePopup(tester, 'Undo');
    expect((await app.db.select(app.db.tasks).getSingle()).dueAt, isNull);
    await app.shutDown(tester);
  });

  testWidgets('week: tap a free hour adds a task at that time', (tester) async {
    final app = TestApp();
    await app.pump(tester, size: wide);
    await openFromDrawer(tester, 'Calendar');
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getRect(find.byType(WeekTimeGrid)).center);
    await tester.pumpAndSettle();
    expect(find.text('New task'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Gym');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final r = await app.db.select(app.db.tasks).getSingle();
    expect(r.hasDueTime, isTrue);
    // The middle column of a Monday week.
    expect(DateFormat.E().format(r.dueAt!), 'Thu');
    await app.shutDown(tester);
  });

  testWidgets('repeating and done tasks cannot be dragged', (tester) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    await repo.createTask(
      TaskDraft(
        title: 'Stretch',
        dueAt: today,
        repeat: const RepeatRule(frequency: RepeatFrequency.daily),
      ),
    );
    final id = await repo.createTask(TaskDraft(title: 'Old', dueAt: today));
    await repo.setDone(id, true);
    await app.pump(tester, size: wide);
    await openFromDrawer(tester, 'Calendar');
    expect(find.byType(CalendarEntryTile), findsNWidgets(2));
    expect(find.byType(LongPressDraggable<Task>), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('small phone, 200% font: to plan opens as a sheet', (
    tester,
  ) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    for (var i = 0; i < 7; i++) {
      await repo.createTask(
        TaskDraft(
          title: 'A long task title that needs more than one line $i',
          dueAt: i.isEven
              ? DateTime(today.year, today.month, today.day - 3, 9)
              : null,
          hasDueTime: i.isEven,
        ),
      );
    }
    await repo.createTask(
      TaskDraft(title: 'Timed', dueAt: n, hasDueTime: true),
    );
    await repo.createTask(TaskDraft(title: 'All day', dueAt: today));
    await app.pump(tester, size: const Size(320, 568), textScale: 2);
    await openFromDrawer(tester, 'Calendar');
    for (var i = 0; i < 10; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    for (final mode in ['Week', 'Day']) {
      await tester.tap(find.text(mode).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('7 to plan'));
      await tester.pumpAndSettle();
      expect(find.text('To plan (7)'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
    }
    await app.shutDown(tester);
  });
}

typedef TaskDueRow = ({DateTime? due, bool timed});
