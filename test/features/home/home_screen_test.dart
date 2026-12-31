import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/dashboard/domain/dashboard.dart';
import 'package:planner/features/home/domain/day_plan.dart';
import 'package:planner/features/home/presentation/home_cards.dart';
import 'package:planner/features/tasks/domain/calendar.dart';
import 'package:planner/features/backup/domain/backup_snapshot.dart';
import 'package:planner/features/daylog/data/drift_day_log_repository.dart';
import 'package:planner/features/daylog/domain/day_log.dart';
import 'package:planner/features/home/presentation/home_screen.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);

  group('day log repository', () {
    test('water, goal, wake-up and bedtime are kept per day', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftDayLogRepository(db);
      expect((await repo.watchDay('2026-12-20').first).water, 0);
      await repo.setWater('2026-12-20', 3);
      await repo.setWater('2026-12-20', 99);
      await repo.setWaterGoal('2026-12-20', 10);
      await repo.setWake('2026-12-20', 6 * 60 + 30);
      await repo.setBed('2026-12-20', 22 * 60);
      final log = await repo.watchDay('2026-12-20').first;
      expect(log.water, maxGlasses, reason: 'capped');
      expect(log.waterGoal, 10);
      expect(log.awakeHours, 15.5);
      expect((await repo.watchDay('2026-12-21').first).water, 0);
      expect(await db.select(db.dayLogs).get(), hasLength(1));
    });

    test('bedtime after midnight counts as the next day', () {
      const log = DayLog(day: 'x', wakeMinutes: 7 * 60, bedMinutes: 60);
      expect(log.awakeHours, 18);
    });

    test('sleep counts from last evening to this morning', () {
      expect(sleepMinutes(22 * 60 + 30, 6 * 60 + 30), 8 * 60);
      expect(sleepMinutes(60, 7 * 60), 6 * 60, reason: 'after midnight');
      expect(sleepMinutes(null, 7 * 60), isNull);
      expect(sleepMinutes(20 * 60, 20 * 60), isNull, reason: 'not a night');
    });

    test('mood is kept and the week range returns logged days', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftDayLogRepository(db);
      await repo.setMood('2026-12-19', 4);
      await repo.setMood('2026-12-20', 9);
      await repo.setBed('2026-12-10', 23 * 60);
      final week = await repo.watchRange('2026-12-14', '2026-12-20').first;
      expect(week.keys, unorderedEquals(['2026-12-19', '2026-12-20']));
      expect(week['2026-12-20']!.mood, 5, reason: 'clamped');
      await repo.setMood('2026-12-20', null);
      expect((await repo.watchDay('2026-12-20').first).mood, isNull);
    });

    test('helpers: litres, water pace', () {
      expect(litres(5), '1.25 L');
      expect(litres(8), '2 L');
      expect(litres(12), '3 L');
      expect(litres(2), '0.5 L');
      expect(waterExpectedBy(DateTime(2026, 1, 1, 7), 8), 0);
      expect(waterExpectedBy(DateTime(2026, 1, 1, 14), 8), 4);
      expect(waterExpectedBy(DateTime(2026, 1, 1, 21), 8), 8);
    });

    test('water alert: after 7 PM below the goal, planned for 7 PM', () {
      expect(waterAlert(DateTime(2026, 1, 1, 18, 59), 2, 12), isFalse);
      expect(waterAlert(DateTime(2026, 1, 1, 19), 2, 12), isTrue);
      expect(waterAlert(DateTime(2026, 1, 1, 21), 12, 12), isFalse);
      final plan = planWaterAlerts(
        now: DateTime(2026, 1, 1, 10),
        glasses: 4,
        goal: 12,
      );
      expect(plan, hasLength(7));
      expect(plan.first.at, DateTime(2026, 1, 1, 19));
      expect(plan.first.body, contains('2 L more'));
      final met = planWaterAlerts(
        now: DateTime(2026, 1, 1, 10),
        glasses: 12,
        goal: 12,
      );
      expect(met.first.at, DateTime(2026, 1, 2, 19), reason: 'today dropped');
      expect(
        planWaterAlerts(
          now: DateTime(2026, 1, 1, 20),
          glasses: 0,
          goal: 12,
        ).first.at,
        DateTime(2026, 1, 2, 19),
      );
    });

    test('a new day keeps the last goal; default is 3 L', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftDayLogRepository(db);
      expect((await repo.watchDay('2026-12-19').first).waterGoal, 12);
      await repo.setWaterGoal('2026-12-19', 10);
      await repo.setWater('2026-12-20', 1);
      expect((await repo.watchDay('2026-12-20').first).waterGoal, 10);
    });

    test('weekly score counts only days up to today', () {
      final mon = DateTime(2026, 12, 14);
      final week = [
        DayStat(day: mon, done: 2, open: 0),
        DayStat(day: mon.add(const Duration(days: 1)), done: 1, open: 1),
        DayStat(day: mon.add(const Duration(days: 2)), open: 5),
      ];
      expect(weeklyScore(week, mon.add(const Duration(days: 1))), 75);
      expect(weeklyScore(const [], mon), isNull);
      expect(scoreLabel(75), 'Great');
      expect(scoreLabel(null), 'Fresh start');
    });

    test('an old v4 backup (no day logs) still restores', () {
      final v4 = jsonEncode({
        'format': 'planner-backup',
        'schemaVersion': 4,
        'createdAt': '2026-06-01T10:00:00Z',
        'tables': {
          'categories': [],
          'tasks': [],
          'subtasks': [],
          'reminders': [],
          'recurrenceExceptions': [],
          'taskCompletions': [],
        },
      });
      final s = BackupSnapshot.parse(v4, supportedSchemaVersion: 7);
      expect(s.dayLogs, isEmpty);
    });
  });

  group('day plan', () {
    DayEntry e(
      String title,
      int? minute, {
      OccurrenceStatus status = OccurrenceStatus.open,
    }) {
      final at = DateTime(2026, 1, 1, (minute ?? 0) ~/ 60, (minute ?? 0) % 60);
      return DayEntry(
        task: Task(
          id: title,
          title: title,
          isDone: false,
          isStarred: false,
          priority: Priority.none,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          dueAt: at,
          hasDueTime: minute != null,
        ),
        at: at,
        status: status,
      );
    }

    DateTime at(int h, [int m = 0]) => DateTime(2026, 1, 1, h, m);
    const done = OccurrenceStatus.done;

    test('the stage follows the day', () {
      expect(dayStage(at(8), []), DayStage.plan);
      expect(dayStage(at(8), [e('a', null)]), DayStage.next);
      expect(dayStage(at(8), [e('a', 9 * 60, status: done)]), DayStage.clear);
      expect(dayStage(at(20), []), DayStage.close);
      expect(dayStage(at(20), [e('a', 9 * 60)]), DayStage.close);
      expect(
        dayStage(at(20), [e('a', 21 * 60)]),
        DayStage.next,
        reason: 'still to come tonight',
      );
    });

    test('next: within the hour, else late, else coming, else any time', () {
      final late = e('late', 9 * 60);
      final soon = e('soon', 12 * 60 + 30);
      final far = e('far', 18 * 60);
      final any = e('any', null);
      expect(nextEntry(at(12), [any, far, late, soon]), soon);
      expect(nextEntry(at(12), [any, far, late]), late);
      expect(nextEntry(at(12), [any, far]), far);
      expect(nextEntry(at(12), [any]), any);
      expect(nextEntry(at(12), [e('x', 60, status: done)]), isNull);
    });

    test('pins: late, next, done, ideas ahead only, planned habits once', () {
      final pins = dayPins(
        now: at(12),
        entries: [
          e('Late', 9 * 60),
          e('Soon', 12 * 60 + 30),
          e('Walking', 17 * 60 + 30),
          e('Any time', null),
        ],
        log: const DayLog(day: 'x', wakeMinutes: 400, bedMinutes: 30),
        habitIdeas: const {'Meditation': 540, 'Walking': 1050, 'Reading': 1230},
      );
      expect(pins.map((p) => (p.label, p.kind)), [
        ('Woke up', PinKind.done),
        ('Late', PinKind.late),
        ('Soon', PinKind.next),
        ('Walking', PinKind.todo),
        ('Reading', PinKind.idea),
      ]);
      expect(firstHour(at(12), pins), 6);
      expect(firstHour(at(2), pins), 0);
    });

    test('labels never touch and the next task gets its place first', () {
      final pins = [
        for (var i = 0; i < 20; i++)
          DayPin(600 + i, 'T$i', i == 10 ? PinKind.next : PinKind.todo),
      ];
      final centers = [for (var i = 0; i < 20; i++) 20.0 * i];
      final widths = List.filled(20, 60.0);
      final out = placeLabels(
        pins: pins,
        centers: centers,
        widths: widths,
        maxWidth: 400,
      );
      expect(out.keys, contains(10));
      expect(out.length, lessThan(20));
      final lefts = out.values.toList()..sort();
      for (var i = 1; i < lefts.length; i++) {
        expect(lefts[i] - lefts[i - 1], greaterThanOrEqualTo(70));
      }
      expect(lefts.first, greaterThanOrEqualTo(0));
      expect(lefts.last + 60, lessThanOrEqualTo(400));
    });
  });

  group('Today page', () {
    DateTime at(int h, [int m = 0]) =>
        DateTime(today.year, today.month, today.day, h, m);
    Future<List<Task>> tasks(TestApp app) =>
        DriftTaskRepository(app.db).watchTasks().first;
    Future<void> settlePopup(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }

    testWidgets('morning, nothing planned: type a task and it is added', (
      tester,
    ) async {
      final app = TestApp(homeNow: at(8, 10));
      await app.pump(tester, size: const Size(1400, 876));
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('What matters most today?'), findsOneWidget);
      expect(find.text('Your day'), findsOneWidget);
      for (final r in ['Writing', 'Meditation', 'Reading', 'Walking']) {
        expect(find.text(r), findsWidgets, reason: r);
      }
      expect(find.text('When did you wake up?'), findsOneWidget);
      expect(find.text('Water: 0 L of 3 L'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Buy milk !high');
      await tester.tap(find.byTooltip('Add task'));
      await tester.pumpAndSettle();
      final t = (await tasks(app)).single;
      expect(t.title, 'Buy milk');
      expect(t.priority, Priority.high);
      expect(find.text('Next, any time today'), findsOneWidget);
      expect(find.text('What matters most today?'), findsNothing);
      await app.shutDown(tester);
    });

    testWidgets('habit times become tasks with a reminder', (tester) async {
      final app = TestApp(homeNow: at(12));
      await app.pump(tester, size: const Size(1400, 876));
      await tester.tap(find.text('Habit times'));
      await settlePopup(tester);
      final made = await tasks(app);
      expect(
        made.map((t) => t.title),
        unorderedEquals(['Walking', 'Reading']),
        reason: 'Meditation at 9 AM has passed',
      );
      expect(made.every((t) => t.hasDueTime && t.reminders.isNotEmpty), isTrue);
      await app.shutDown(tester);
    });

    testWidgets('midday: the next task can be marked done', (tester) async {
      final app = TestApp(homeNow: at(12, 40));
      final repo = DriftTaskRepository(app.db);
      await repo.createTask(
        TaskDraft(title: 'Weekend trip', dueAt: at(15), hasDueTime: true),
      );
      await repo.createTask(TaskDraft(title: 'Call the bank', dueAt: today));
      await app.pump(tester, size: const Size(1400, 876));
      expect(find.text('Next, in 2 h 20 min'), findsOneWidget);
      expect(find.text('0 of 2 tasks done'), findsOneWidget);
      await tester.tap(find.text('Mark done'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 2 tasks done'), findsOneWidget);
      expect(find.text('Next, any time today'), findsOneWidget);
      await tester.tap(find.text('Mark done'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing left for today'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('evening: a left-over task moves to tomorrow', (tester) async {
      final app = TestApp(homeNow: at(21, 40));
      await DriftTaskRepository(app.db).createTask(
        TaskDraft(title: 'Buy groceries', dueAt: at(19), hasDueTime: true),
      );
      await app.pump(tester, size: const Size(1400, 876));
      expect(find.text('One task left to settle'), findsOneWidget);
      expect(find.text('What is the first thing tomorrow?'), findsOneWidget);
      await tester.tap(find.text('Move to tomorrow'));
      await settlePopup(tester);
      final due = (await tasks(app)).single.dueAt!.toLocal();
      expect(due, at(19).add(const Duration(days: 1)));
      expect(find.text('A quiet day'), findsOneWidget);
      expect(find.text('What is the first thing tomorrow?'), findsNothing);
      await app.shutDown(tester);
    });

    testWidgets('a quick chip logs a done task for today', (tester) async {
      for (final hour in [8, 21]) {
        final app = TestApp(homeNow: at(hour));
        await app.pump(tester);
        await tester.tap(find.byTooltip('Log Walk as done'));
        await settlePopup(tester);
        final t = (await tasks(app)).single;
        expect(t.title, 'Walk');
        expect(t.isDone, isTrue);
        await app.shutDown(tester);
      }
    });

    testWidgets('ticking a routine habit creates it and marks today', (
      tester,
    ) async {
      final app = TestApp(homeNow: at(12));
      await app.pump(tester);
      await tester.tap(find.text('Writing'));
      await tester.pumpAndSettle();
      final habits = await app.db.select(app.db.habits).get();
      expect(habits.single.name, 'Writing');
      final logs = await app.db.select(app.db.habitLogs).get();
      expect(logs.single.habitId, habits.single.id);
      expect(find.text('1 of 4 done'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('water, wake-up, wind-down and mood are saved', (tester) async {
      final app = TestApp(homeNow: at(21));
      await app.pump(tester);
      Future<DayLogRow> log() => app.db.select(app.db.dayLogs).getSingle();
      await tester.tap(find.byTooltip('Add a glass'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add a glass'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('One glass less'));
      await tester.pumpAndSettle();
      expect((await log()).waterGlasses, 1);
      expect(find.text('Water: 2.75 L left'), findsOneWidget, reason: 'alert');

      await tester.tap(find.byTooltip('Mood: Great'));
      await tester.pumpAndSettle();
      expect((await log()).mood, 5);

      await tester.tap(find.text('Start now'));
      await tester.pumpAndSettle();
      expect((await log()).bedMinutes, 21 * 60);
      expect(find.text('Wound down at 9:00 PM'), findsOneWidget);

      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear Wind-down today'));
      await tester.pumpAndSettle();
      expect((await log()).bedMinutes, isNull);
      await app.shutDown(tester);
    });

    testWidgets('going to bed after midnight counts for the evening before', (
      tester,
    ) async {
      final app = TestApp(homeNow: at(1, 20));
      await app.pump(tester);
      await tester.tap(find.text('Going to bed'));
      await tester.pumpAndSettle();
      final row = await app.db.select(app.db.dayLogs).getSingle();
      final y = DateTime(today.year, today.month, today.day - 1);
      expect(row.day, y.toIso8601String().substring(0, 10));
      expect(row.bedMinutes, 80);
      await app.shutDown(tester);
    });

    testWidgets('search opens the task list with the search field', (
      tester,
    ) async {
      final app = TestApp(homeNow: at(12));
      await app.pump(tester);
      await tester.tap(find.byTooltip('Search tasks').first);
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsNothing);
      expect(
        find.widgetWithIcon(TextField, CupertinoIcons.search),
        findsOneWidget,
      );
      await app.shutDown(tester);
    });

    for (final hour in [2, 8, 12, 21]) {
      testWidgets('survives a tiny screen at 200% font at $hour:00', (
        tester,
      ) async {
        final app = TestApp(homeNow: at(hour));
        if (hour > 8) {
          for (final h in [9, 10, 11, 18]) {
            await DriftTaskRepository(app.db).createTask(
              TaskDraft(
                title: 'A very long task title that goes on and on and on $h',
                dueAt: at(h),
                hasDueTime: true,
              ),
            );
          }
        }
        for (final (size, scale) in const [
          (Size(320, 568), 2.0),
          (Size(1000, 700), 2.0),
          (Size(1100, 700), 1.0),
        ]) {
          await app.pump(tester, size: size, textScale: scale);
          expect(tester.takeException(), isNull, reason: '$size');
          for (var i = 0; i < 4; i++) {
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -900),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: '$size');
          }
        }
        await app.shutDown(tester);
      });
    }
  });
}
