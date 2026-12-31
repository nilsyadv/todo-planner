import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/backup/data/backup_service.dart';
import 'package:planner/features/backup/domain/backup_snapshot.dart';
import 'package:planner/features/goals/data/drift_goal_repository.dart';
import 'package:planner/features/goals/domain/goal.dart';
import 'package:planner/features/goals/presentation/goal_widgets.dart'
    show parseAmount;
import 'package:planner/features/habits/data/drift_habit_repository.dart';
import 'package:planner/features/habits/domain/habit.dart' show dayKey;
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/memory_safety_store.dart';
import '../../support/drawer_nav.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  Goal goal(GoalKind kind, {double target = 0, String month = '2026-06'}) =>
      Goal(
        id: 'g',
        title: 'Goal',
        month: month,
        kind: kind,
        target: target,
        unit: 'pages',
      );

  Task step(String id, {bool done = false, DateTime? due, String goal = 'g'}) =>
      Task(
        id: id,
        title: id,
        goalId: goal,
        isDone: done,
        isStarred: false,
        hasDueTime: false,
        priority: Priority.none,
        dueAt: due,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

  group('pace', () {
    test('nobody is behind on the first day', () {
      final s = computeGoal(
        goal: goal(GoalKind.number, target: 300),
        today: DateTime(2026, 6),
      );
      expect(s.pace, GoalPace.onTrack);
      expect(s.daysLeft, 30);
      expect(s.advice, 'About 10 pages a day');
    });

    test('an amount: behind, on track, reached, missed', () {
      GoalStatus at(double amount, DateTime today) => computeGoal(
        goal: goal(GoalKind.number, target: 300),
        today: today,
        logs: [
          GoalLog(id: 'l', goalId: 'g', day: '2026-06-02', amount: amount),
          const GoalLog(
            id: 'x',
            goalId: 'other',
            day: '2026-06-02',
            amount: 999,
          ),
        ],
      );
      // 10 full days gone: 100 expected.
      expect(at(99, DateTime(2026, 6, 11)).pace, GoalPace.behind);
      expect(at(100, DateTime(2026, 6, 11)).pace, GoalPace.onTrack);
      expect(at(300, DateTime(2026, 6, 11)).pace, GoalPace.reached);
      expect(at(299, DateTime(2026, 7)).pace, GoalPace.missed);
      expect(at(0, DateTime(2026, 5, 31)).pace, GoalPace.upcoming);
    });

    test('habit days: only this month counts, today is not counted twice', () {
      GoalStatus on(Set<String> days, int target) => computeGoal(
        goal: goal(GoalKind.habit, target: target.toDouble()),
        today: DateTime(2026, 6, 30),
        doneDays: days,
      );
      final ticked = on({'2026-05-31', '2026-06-29', '2026-06-30'}, 3);
      expect(ticked.done, 2);
      expect(ticked.daysLeft, 0);
      expect(ticked.advice, contains('At most 2 days'));
      expect(on({'2026-06-29'}, 2).advice, 'Every day from now on');
    });

    test('steps come from the tasks of the goal', () {
      final s = computeGoal(
        goal: goal(GoalKind.steps),
        today: DateTime(2026, 6, 16),
        tasks: [
          step('a', done: true),
          step('b'),
          step('c', goal: 'x'),
        ],
      );
      expect(s.amountText, '1 of 2 steps');
      expect(s.steps.first.id, 'b', reason: 'open steps first');
      // Half the month gone, 1 of 2 done.
      expect(s.pace, GoalPace.onTrack);
      expect(
        computeGoal(
          goal: goal(GoalKind.steps),
          today: DateTime(2026, 6, 16),
        ).pace,
        GoalPace.empty,
      );
    });
  });

  test('steps for today: behind first, none when one is planned today', () {
    final today = DateTime(2026, 6, 20);
    GoalStatus of(String id, List<Task> tasks) => computeGoal(
      goal: Goal(id: id, title: id, month: '2026-06', kind: GoalKind.steps),
      today: today,
      tasks: tasks,
    );
    final onTrack = of('1', [
      step('1a', done: true, goal: '1'),
      step('1b', done: true, goal: '1'),
      step('1c', goal: '1'),
    ]);
    final behind = of('2', [
      step('2a', goal: '2', due: DateTime(2026, 6, 25)),
      step('2b', goal: '2'),
    ]);
    final planned = of('3', [
      step('3a', goal: '3', due: today),
      step('3b', goal: '3'),
    ]);
    expect(onTrack.pace, GoalPace.onTrack);
    expect(behind.pace, GoalPace.behind);
    expect(stepsForToday([onTrack, behind, planned], today).map((t) => t.id), [
      '2b',
      '1c',
    ]);
  });

  group('week share', () {
    // Wednesday 17 June 2026; the week is 15-21, 16 days left from Monday.
    final wed = DateTime(2026, 6, 17);

    test('stays the same during the week and counts down', () {
      GoalStatus s(Set<String> days, [DateTime? at]) => computeGoal(
        goal: goal(GoalKind.habit, target: 20),
        today: at ?? wed,
        doneDays: days,
      );
      final before = {for (var d = 1; d <= 8; d++) '2026-06-0$d'};
      // 12 left on Monday, 7 of 16 days: 5.25, so 6.
      expect(s(before).weekText, 'This week: 0 of 6 days');
      final two = {...before, '2026-06-15', '2026-06-16'};
      expect(s(two).weekText, 'This week: 2 of 6 days');
      expect(s(two, DateTime(2026, 6, 21)).weekTarget, 6);
    });

    test('never asks for more days than the week has', () {
      final s = computeGoal(goal: goal(GoalKind.habit, target: 30), today: wed);
      expect(s.weekTarget, 7);
    });

    test('amounts; a month that starts or ends mid-week', () {
      final a = computeGoal(
        goal: goal(GoalKind.number, target: 300),
        today: wed,
        logs: const [
          GoalLog(id: '1', goalId: 'g', day: '2026-06-10', amount: 140),
          GoalLog(id: '2', goalId: 'g', day: '2026-06-16', amount: 20),
        ],
      );
      expect(a.weekText, 'This week: 20 of 70 pages');
      // Only Mon 29 and Tue 30 are left: everything is due.
      final end = computeGoal(
        goal: goal(GoalKind.number, target: 300),
        today: DateTime(2026, 6, 30),
      );
      expect(end.weekTarget, 300);
      // July starts on a Wednesday: 5 of 31 days.
      final start = computeGoal(
        goal: goal(GoalKind.number, target: 310, month: '2026-07'),
        today: DateTime(2026, 7, 2),
      );
      expect(start.weekTarget, 50);
    });

    test('none when reached, over or not started', () {
      for (final (m, target) in [
        ('2026-05', 5.0),
        ('2026-07', 5.0),
        ('2026-06', 0.0),
      ]) {
        final s = computeGoal(
          goal: goal(GoalKind.number, target: target, month: m),
          today: wed,
        );
        expect(s.weekText, isNull, reason: m);
      }
    });
  });

  test('steps are spread over the rest of the month', () {
    GoalStatus s(List<Task> steps, {String month = '2026-06'}) => computeGoal(
      goal: goal(GoalKind.steps, month: month),
      today: DateTime(2026, 6, 17),
      tasks: steps,
    );
    Map<String, int> days(GoalStatus g) => {
      for (final e in spreadSteps(g, DateTime(2026, 6, 17, 15)).entries)
        e.key.id: e.value.day,
    };
    expect(
      days(
        s([
          step('a'),
          step('late', due: DateTime(2026, 6, 3)),
          step('c'),
          step('planned', due: DateTime(2026, 6, 25)),
          step('done', done: true),
        ]),
      ),
      {'a': 20, 'late': 24, 'c': 27},
    );
    // A month planned ahead starts at its first day.
    expect(days(s([step('a', goal: 'g')], month: '2026-07')), {'a': 16});
    expect(
      spreadSteps(s([step('a')]), DateTime(2026, 6, 30)).values.single,
      DateTime(2026, 6, 30),
    );
    expect(spreadSteps(s([step('a')]), DateTime(2026, 7)), isEmpty);
  });

  test('amounts are read with a dot or a comma', () {
    expect(parseAmount('12,5'), 12.5);
    expect(parseAmount(' 3 '), 3);
    expect(parseAmount('0'), isNull);
    expect(parseAmount('1.2.3'), isNull);
    expect(goalNumber(12), '12');
    expect(goalNumber(12.54), '12.5');
  });

  group('storage', () {
    late AppDatabase db;
    late DriftGoalRepository goals;
    late DriftTaskRepository tasks;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      goals = DriftGoalRepository(db);
      tasks = DriftTaskRepository(db);
    });
    tearDown(() => db.close());

    test('carrying over moves open steps and keeps the old count', () async {
      final id = await goals.createGoal(
        title: 'Site',
        month: '2026-05',
        kind: GoalKind.steps,
      );
      final a = await tasks.createTask(TaskDraft(title: 'a', goalId: id));
      await tasks.createTask(TaskDraft(title: 'b', goalId: id));
      await tasks.setDone(a, true);
      Future<GoalStatus> status(String goalId) async => computeGoal(
        goal: (await goals.watchGoals().first).firstWhere(
          (g) => g.id == goalId,
        ),
        today: DateTime(2026, 6, 2),
        tasks: await tasks.watchTasks().first,
      );
      final old = await status(id);
      expect(unfinishedGoals([old], const []), [old]);

      final next = await goals.carryOver(old, '2026-06');
      expect((await status(id)).amountText, '1 of 2 steps');
      expect((await status(id)).pace, GoalPace.missed);
      final now = await status(next);
      expect(now.steps.map((t) => t.title), ['b']);
      expect(unfinishedGoals([old], [now]), isEmpty);
    });

    test('editing a task keeps its goal; the link can be removed', () async {
      final id = await goals.createGoal(
        title: 'Site',
        month: '2026-05',
        kind: GoalKind.steps,
      );
      final t = await tasks.createTask(TaskDraft(title: 'a', goalId: id));
      final task = (await tasks.watchTask(t).first)!;
      await tasks.updateTask(
        t,
        TaskDraft.fromTask(task).copyWith(title: 'new'),
      );
      expect((await tasks.watchTask(t).first)!.goalId, id);
      await goals.linkTask(t, null);
      expect((await tasks.watchTask(t).first)!.goalId, isNull);
    });

    test('goals go through a backup and back', () async {
      final habit = await DriftHabitRepository(db)
          .createHabit(name: 'Walk', colorValue: 1);
      await goals.createGoal(
        title: 'Walk',
        month: '2026-05',
        kind: GoalKind.habit,
        target: 20,
        habitId: habit,
      );
      final pages = await goals.createGoal(
        title: 'Read',
        month: '2026-05',
        kind: GoalKind.number,
        target: 300,
      );
      await goals.addLog(pages, '2026-05-02', 12.5);
      await tasks.createTask(TaskDraft(title: 'step', goalId: pages));
      final service = BackupService(db, MemorySafetyCopyStore());
      final json = await service.exportJson();
      // Restoring over existing linked data must work too.
      await service.restore(service.parse(json));
      expect(await goals.watchGoals().first, hasLength(2));
      expect((await goals.watchLogs().first).single.amount, 12.5);
      expect((await tasks.watchTasks().first).single.goalId, pages);

      final broken = jsonDecode(json) as Map<String, dynamic>;
      (broken['tables'] as Map<String, dynamic>)['goals'] = <Object>[];
      expect(
        () => service.parse(jsonEncode(broken)),
        throwsA(isA<BackupException>()),
      );
    });

    test('a v7 backup (tasks without a goal) still restores', () async {
      await tasks.createTask(const TaskDraft(title: 'old'));
      final service = BackupService(db, MemorySafetyCopyStore());
      final doc =
          jsonDecode(await service.exportJson()) as Map<String, dynamic>;
      doc['schemaVersion'] = 7;
      final tables = doc['tables'] as Map<String, dynamic>
        ..remove('goals')
        ..remove('goalLogs');
      for (final t in tables['tasks'] as List) {
        (t as Map).remove('goalId');
      }
      await service.restore(service.parse(jsonEncode(doc)));
      expect((await tasks.watchTasks().first).single.title, 'old');
    });
  });

  test('a v7 database is upgraded and keeps its tasks', () async {
    // Build the v7 file from today's schema without the v8 parts.
    final fresh = AppDatabase(NativeDatabase.memory());
    final schema = await fresh
        .customSelect(
          "SELECT sql FROM sqlite_master WHERE sql IS NOT NULL "
          "AND name NOT LIKE '%goal%' AND name NOT LIKE '%focus_plans%' "
          "AND name NOT LIKE 'sqlite_%'",
        )
        .get();
    await fresh.close();
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          for (final r in schema) {
            raw.execute(
              r
                  .read<String>('sql')
                  .replaceFirst(
                    RegExp(r', "goal_id" TEXT NULL REFERENCES goals \(id\)'),
                    '',
                  ),
            );
          }
          raw
            // Added later, in v9.
            ..execute('ALTER TABLE focus_sessions DROP COLUMN planned_seconds')
            ..execute(
              'INSERT INTO tasks (id, created_at, updated_at, title) '
              "VALUES ('t', 1, 1, 'Old task')",
            )
            ..execute('PRAGMA user_version = 7');
        },
      ),
    );
    addTearDown(db.close);
    final row = await db.select(db.tasks).getSingle();
    expect(row.title, 'Old task');
    expect(row.goalId, isNull);
    final id = await DriftGoalRepository(db)
        .createGoal(title: 'g', month: '2026-06', kind: GoalKind.steps);
    await db.update(db.tasks).write(TasksCompanion(goalId: Value(id)));
    final indexes = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name LIKE 'idx_goal%'",
        )
        .get();
    expect(indexes, hasLength(2));
  });

  group('screens', () {
    final now = DateTime.now();
    final month = monthKey(now);

    Future<void> openGoals(WidgetTester tester) async {
      await openFromDrawer(tester, 'Goals');
    }

    testWidgets('new steps goal: add a step and put it on today', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await openGoals(tester);
      await tester.tap(find.text('Finish one project'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add goal'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Write outline');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('0 of 1 step'), findsOneWidget);

      await tester.tap(find.text('Do today'));
      await tester.pumpAndSettle();
      final row = await app.db.select(app.db.tasks).getSingle();
      expect(row.dueAt, DateTime(now.year, now.month, now.day));
      expect(row.goalId, isNotNull);

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(find.text('Reached. Well done!'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('spread the steps over the month, and undo', (tester) async {
      final app = TestApp();
      final id = await DriftGoalRepository(app.db)
          .createGoal(title: 'Site', month: month, kind: GoalKind.steps);
      for (final x in ['One', 'Two', 'Three']) {
        await DriftTaskRepository(app.db)
            .createTask(TaskDraft(title: x, goalId: id));
      }
      await app.pump(tester);
      await openGoals(tester);
      await tester.tap(find.text('Site'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Spread 3 steps over the month'));
      await tester.pumpAndSettle();
      var rows = await app.db.select(app.db.tasks).get();
      expect(rows.every((r) => monthKey(r.dueAt!) == month), isTrue);
      expect(find.text('Spread 3 steps over the month'), findsNothing);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      rows = await app.db.select(app.db.tasks).get();
      expect(rows.every((r) => r.dueAt == null), isTrue);
      await app.shutDown(tester);
    });

    testWidgets('habit goal ticks the habit; bad target is refused', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await openGoals(tester);
      await tester.tap(find.text('Walking on 20 days'));
      await tester.pumpAndSettle();
      final target = find.widgetWithText(TextField, 'Days this month');
      await tester.enterText(target, '40');
      await tester.tap(find.text('Add goal'));
      await tester.pumpAndSettle();
      expect(find.textContaining('at most'), findsOneWidget);
      await tester.enterText(target, '20');
      await tester.tap(find.text('Add goal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tick today'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 20 days'), findsOneWidget);
      final log = await app.db.select(app.db.habitLogs).getSingle();
      expect(log.day, dayKey(now));
      await app.shutDown(tester);
    });

    testWidgets('amount goal logs and carries on from last month', (
      tester,
    ) async {
      final app = TestApp();
      await DriftGoalRepository(app.db).createGoal(
        title: 'Read a lot',
        month: monthKey(DateTime(now.year, now.month - 1)),
        kind: GoalKind.number,
        target: 300,
        unit: 'pages',
      );
      await app.pump(tester);
      await openGoals(tester);
      await tester.tap(find.text('Continue this month'));
      await tester.pumpAndSettle();
      expect(find.text('Continue this month'), findsNothing);
      await tester.tap(find.text('Log today'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '12,5');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('12.5 of 300 pages'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('small phone, 200% font: every goal page fits', (tester) async {
      final app = TestApp();
      final repo = DriftGoalRepository(app.db);
      final long = 'Finish the whole quarterly presentation for everybody ' * 2;
      final title = long.substring(0, 95);
      final habit = await DriftHabitRepository(app.db)
          .createHabit(name: 'Walking a long way', colorValue: 0xFF7C8CF2);
      final steps = await repo.createGoal(
        title: title,
        month: month,
        kind: GoalKind.steps,
      );
      final tasks = DriftTaskRepository(app.db);
      await tasks.createTask(TaskDraft(title: long, goalId: steps));
      await tasks.createTask(
        TaskDraft(title: long, goalId: steps, dueAt: DateTime(2026)),
      );
      final days = await repo.createGoal(
        title: title,
        month: month,
        kind: GoalKind.habit,
        target: 20,
        habitId: habit,
      );
      final amount = await repo.createGoal(
        title: title,
        month: month,
        kind: GoalKind.number,
        target: 123456,
        unit: 'kilometres',
      );
      await repo.addLog(amount, '$month-01', 1234.5);
      await repo.createGoal(
        title: 'Old $title'.substring(0, 95),
        month: monthKey(DateTime(now.year, now.month - 1)),
        kind: GoalKind.number,
        target: 5,
      );
      await app.pump(tester, size: const Size(320, 568), textScale: 2);
      Future<void> scroll() async {
        for (var i = 0; i < 14; i++) {
          await tester.drag(
            find.byType(ListView).last,
            const Offset(0, -300),
            warnIfMissed: false,
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.pumpAndSettle();
      }

      await scroll();
      await openGoals(tester);
      await scroll();
      for (final id in [steps, days, amount]) {
        final context = tester.element(find.byType(Scaffold).last);
        unawaited(GoRouter.of(context).push('/goals/$id'));
        await tester.pumpAndSettle();
        await scroll();
        await tester.tap(find.byTooltip('Edit goal'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await tester.drag(find.byType(ListView).last, const Offset(0, 9000));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('New goal'));
      await tester.pumpAndSettle();
      for (final k in ['Days of a habit', 'An amount']) {
        await tester.ensureVisible(find.text(k));
        await tester.pumpAndSettle();
        await tester.tap(find.text(k));
        await tester.pumpAndSettle();
      }
      await app.shutDown(tester);
    });
  });
}
