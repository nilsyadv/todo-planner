import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/backup/data/backup_service.dart';
import 'package:planner/features/focus/data/drift_focus_repository.dart';
import 'package:planner/features/focus/domain/pomodoro.dart';
import 'package:planner/features/settings/domain/app_settings.dart';

import '../../support/drawer_nav.dart';

import 'package:planner/features/tasks/data/drift_task_repository.dart';

import 'package:planner/features/tasks/domain/task.dart';

import '../../support/memory_safety_store.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  group('Pomodoro', () {
    var t = DateTime(2026, 11, 27, 9);
    late Pomodoro p;
    setUp(() {
      t = DateTime(2026, 11, 27, 9);
      p = Pomodoro(
        focusLength: const Duration(minutes: 25),
        restLength: const Duration(minutes: 5),
        now: () => t,
      );
    });
    void wait(int minutes, [int seconds = 0]) =>
        t = t.add(Duration(minutes: minutes, seconds: seconds));

    test('starts stopped on a full focus block', () {
      expect(p.running, isFalse);
      expect(p.phase, PomodoroPhase.focus);
      expect(p.remaining, const Duration(minutes: 25));
      expect(p.progress, 0);
    });

    test('counts down and pauses where it was', () {
      p.start();
      wait(10);
      expect(p.remaining, const Duration(minutes: 15));
      p.pause();
      wait(30); // time passes while paused
      expect(p.remaining, const Duration(minutes: 15));
      expect(p.running, isFalse);
      p.start();
      wait(5);
      expect(p.remaining, const Duration(minutes: 10));
    });

    test('a finished focus block reports its seconds, then a break starts', () {
      p.start();
      wait(24, 59);
      expect(p.tick(), isNull);
      wait(0, 1);
      final e = p.tick();
      expect(e, isA<FocusFinished>());
      expect((e as FocusFinished).seconds, 25 * 60);
      expect(p.phase, PomodoroPhase.rest);
      expect(p.running, isTrue, reason: 'the break starts by itself');
      expect(p.remaining, const Duration(minutes: 5));
    });

    test('after the break the next block waits for Start', () {
      p.start();
      wait(25);
      p.tick();
      wait(5);
      expect(p.tick(), isA<RestFinished>());
      expect(p.phase, PomodoroPhase.focus);
      expect(p.running, isFalse);
      expect(p.remaining, const Duration(minutes: 25));
    });

    test('a late tick (app was in the background) is still exact', () {
      p.start();
      wait(40); // way past the end
      final e = p.tick() as FocusFinished;
      expect(e.seconds, 25 * 60);
    });

    test('stopping early keeps the focused part, once', () {
      p.start();
      wait(7);
      expect(p.takeFocusedSeconds(), 7 * 60);
      expect(p.takeFocusedSeconds(), 0);
    });

    test('paused time is not counted as focus', () {
      p.start();
      wait(3);
      p.pause();
      wait(20);
      p.start();
      wait(2);
      expect(p.takeFocusedSeconds(), 5 * 60);
    });

    test('reset goes back to a fresh block; skipping a break too', () {
      p.start();
      wait(25);
      p.tick(); // now in the break
      p.skipRest();
      expect(p.phase, PomodoroPhase.focus);
      expect(p.running, isFalse);
      p.start();
      wait(1);
      p.reset();
      expect(p.remaining, const Duration(minutes: 25));
      expect(p.takeFocusedSeconds(), 0);
    });
  });

  group('repository', () {
    late AppDatabase db;
    late DriftFocusRepository repo;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftFocusRepository(db);
    });
    tearDown(() => db.close());

    test('time per task and per week', () async {
      final now = DateTime(2026, 11, 25, 10);
      await repo.addSession(startedAt: now, seconds: 600);
      expect(
        await repo.watchSecondsByTask().first,
        isEmpty,
        reason: 'no task, not listed per task',
      );
      expect(
        await repo.secondsBetween(
          DateTime(2026, 11, 23),
          DateTime(2026, 11, 30),
        ),
        600,
      );
      expect(
        await repo.secondsBetween(
          DateTime(2026, 11, 30),
          DateTime(2026, 12, 7),
        ),
        0,
      );
      await repo.addSession(startedAt: now, seconds: 0); // ignored
      expect(await db.select(db.focusSessions).get(), hasLength(1));
    });
  });

  testWidgets('the Pomodoro page starts, pauses and resets', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'Pomodoro');
    expect(find.text('25:00'), findsOneWidget);
    expect(find.text('Round 1 of 4'), findsOneWidget);

    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('Start'), findsOneWidget);
    await tester.tap(find.text('Stop and save'));
    await tester.pump();
    expect(find.text('25:00'), findsOneWidget);
    await app.shutDown(tester);
  });

  test('focus time per weekday, Monday first', () {
    final days = focusByWeekday([
      FocusSession(startedAt: DateTime(2026, 12, 28, 9), seconds: 1500),
      FocusSession(startedAt: DateTime(2026, 12, 28, 15), seconds: 300),
      FocusSession(startedAt: DateTime(2027, 1, 3, 20), seconds: 60),
    ]);
    expect(days, [1800, 0, 0, 0, 0, 0, 60]);
  });

  group('history', () {
    FocusSession at(int h, int m, {int min = 25, int? of = 25, String? cat}) =>
        FocusSession(
          startedAt: DateTime(2026, 12, 28, h, m),
          seconds: min * 60,
          plannedSeconds: of == null ? null : of * 60,
          categoryId: cat,
        );

    test('stopped early only when the set length is known', () {
      expect(at(9, 0).stoppedEarly, isFalse);
      expect(at(9, 0, min: 10).stoppedEarly, isTrue);
      expect(at(9, 0, min: 10, of: null).stoppedEarly, isFalse);
    });

    test('rounds of the set: four at most, a long pause starts again', () {
      final now = DateTime(2026, 12, 28, 11);
      expect(currentRounds([at(10, 0), at(10, 30)], now), hasLength(2));
      expect(
        currentRounds([at(7, 0), at(10, 30)], now),
        hasLength(1),
        reason: 'the first one was hours ago',
      );
      expect(currentRounds([at(10, 0, min: 5)], now), isEmpty);
      expect(currentRounds([at(8, 0)], now), isEmpty);
      final five = [
        for (var i = 0; i < 5; i++) at(8 + i ~/ 2, i.isEven ? 0 : 30),
      ];
      expect(currentRounds(five.take(4), now), hasLength(4));
      expect(currentRounds(five, now), hasLength(1));
    });

    test('time per category, most first', () {
      final split = focusByCategory([
        at(9, 0, cat: 'home'),
        at(10, 0, cat: 'work'),
        at(11, 0, cat: 'work'),
      ]);
      expect(split.map((e) => e.key), ['work', 'home']);
      expect(split.first.value, 3000);
    });

    test('best hours need enough timers', () {
      final four = [for (var i = 0; i < 4; i++) at(9, i * 10)];
      expect(bestFocusHours(four), isNull);
      expect(bestFocusHours([...four, at(15, 0)]), (hour: 8, count: 4));
      expect(
        bestFocusHours([for (var h = 6; h < 22; h += 3) at(h, 0)]),
        isNull,
        reason: 'spread over the whole day',
      );
    });

    test('sessions carry their task; plans are kept per day', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftFocusRepository(db);
      final id = await DriftTaskRepository(db)
          .createTask(const TaskDraft(title: 'Write report'));
      await repo.addSession(
        taskId: id,
        startedAt: DateTime(2026, 12, 28, 9),
        seconds: 600,
        plannedSeconds: 1500,
      );
      final s =
          (await repo
                  .watchBetween(DateTime(2026, 12, 28), DateTime(2026, 12, 29))
                  .first)
              .single;
      expect(s.title, 'Write report');
      expect(s.stoppedEarly, isTrue);

      await repo.setPlan(id, '2026-12-28', 2);
      await repo.setPlan(id, '2026-12-28', 3);
      expect(await repo.watchPlan('2026-12-28').first, {id: 3});
      expect(await repo.watchPlan('2026-12-29').first, isEmpty);
      await repo.setPlan(id, '2026-12-28', 0);
      expect(await repo.watchPlan('2026-12-28').first, isEmpty);
    });

    test(
      'a v8 backup (no plans, sessions without a length) restores',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await DriftFocusRepository(db).addSession(
          startedAt: DateTime(2026, 12, 28, 9),
          seconds: 600,
          plannedSeconds: 1500,
        );
        final service = BackupService(db, MemorySafetyCopyStore());
        final doc =
            jsonDecode(await service.exportJson()) as Map<String, dynamic>;
        doc['schemaVersion'] = 8;
        final tables = doc['tables'] as Map<String, dynamic>
          ..remove('focusPlans');
        for (final s in tables['focusSessions'] as List) {
          (s as Map).remove('plannedSeconds');
        }
        await service.restore(service.parse(jsonEncode(doc)));
        final row = (await db.select(db.focusSessions).get()).single;
        expect(row.seconds, 600);
        expect(row.plannedSeconds, isNull);
      },
    );

    test('a plan survives a backup and restore', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final id = await DriftTaskRepository(db)
          .createTask(const TaskDraft(title: 'Write report'));
      final repo = DriftFocusRepository(db);
      await repo.setPlan(id, '2026-12-28', 2);
      final service = BackupService(db, MemorySafetyCopyStore());
      await service.restore(service.parse(await service.exportJson()));
      expect(await repo.watchPlan('2026-12-28').first, {id: 2});
    });

    test('a v8 database is upgraded and keeps its sessions', () async {
      final fresh = AppDatabase(NativeDatabase.memory());
      final schema = await fresh
          .customSelect(
            "SELECT sql FROM sqlite_master WHERE sql IS NOT NULL "
            "AND name NOT LIKE '%focus_plans%' AND name NOT LIKE 'sqlite_%'",
          )
          .get();
      await fresh.close();
      final db = AppDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            for (final r in schema) {
              raw.execute(r.read<String>('sql'));
            }
            raw
              ..execute(
                'ALTER TABLE focus_sessions DROP COLUMN planned_seconds',
              )
              ..execute(
                'INSERT INTO focus_sessions '
                '(id, created_at, updated_at, started_at, seconds) '
                "VALUES ('s', 0, 0, 0, 600)",
              )
              ..execute('PRAGMA user_version = 8');
          },
        ),
      );
      addTearDown(db.close);
      final row = (await db.select(db.focusSessions).get()).single;
      expect(row.seconds, 600);
      expect(row.plannedSeconds, isNull);
      expect(await db.select(db.focusPlans).get(), isEmpty);
    });
  });

  testWidgets('a block that ends is saved with its start and length', (
    tester,
  ) async {
    var now = DateTime.now();
    now = DateTime(now.year, now.month, now.day, 9);
    final app = TestApp(
      settings: const AppSettings(focusSound: 'study'),
      focusNow: () => now,
    );
    final audio = app.pomodoroAudio;
    await app.pump(tester);
    await openFromDrawer(tester, 'Pomodoro');
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(audio.log.last, startsWith('play'));
    now = now.add(const Duration(minutes: 25));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Break'), findsOneWidget);
    expect(audio.log.last, 'stop', reason: 'the break is quiet');
    final row = (await tester.runAsync(
      () => app.db.select(app.db.focusSessions).get(),
    ))!.single;
    expect(row.seconds, 1500);
    expect(row.plannedSeconds, 1500);
    expect(row.startedAt.toLocal().hour, 9);
    await app.shutDown(tester);
  });

  testWidgets('plan sessions, open the history and come back', (tester) async {
    final app = TestApp();
    final day = DateTime.now();
    final id = await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Write report', dueAt: day));
    await DriftFocusRepository(app.db).addSession(
      taskId: id,
      startedAt: DateTime(day.year, day.month, day.day, 9),
      seconds: 1500,
      plannedSeconds: 1500,
    );
    await app.pump(tester);
    await openFromDrawer(tester, 'Pomodoro');
    final plus = find.byTooltip('Plan one more session');
    await tester.ensureVisible(plus);
    await tester.pumpAndSettle();
    await tester.tap(plus);
    await tester.pumpAndSettle();
    expect(
      find.text('1 of 2 sessions'),
      findsNWidgets(2),
      reason: 'the row and the total',
    );

    final link = find.text('See all history');
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.text('Focus history'), findsOneWidget);
    expect(find.text('Write report'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    expect(find.text('No timers this week'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to the timer'));
    await tester.pumpAndSettle();
    expect(find.text('25:00'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('pick a task and a length; tapping the task again clears it', (
    tester,
  ) async {
    final app = TestApp();
    await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Write report', dueAt: DateTime.now()));
    await app.pump(tester);
    await openFromDrawer(tester, 'Pomodoro');
    expect(find.text('No task chosen'), findsWidgets);

    await tester.tap(find.text('Write report'));
    await tester.pumpAndSettle();
    expect(
      find.text('Write report'),
      findsNWidgets(3),
      reason: 'timer, round and list',
    );
    await tester.tap(find.text('Write report').last);
    await tester.pumpAndSettle();
    expect(find.text('No task chosen'), findsWidgets);

    await tester.tap(find.text('50 min'));
    await tester.pumpAndSettle();
    expect(find.text('50:00'), findsOneWidget);
    expect(app.settingsStore.settings.focusMinutes, 50);
    expect(app.settingsStore.settings.breakMinutes, 10);
    await app.shutDown(tester);
  });

  testWidgets('the picked task stays while other pages are open', (
    tester,
  ) async {
    final app = TestApp();
    await DriftTaskRepository(app.db)
        .createTask(TaskDraft(title: 'Write report', dueAt: DateTime.now()));
    await app.pump(tester);
    await openFromDrawer(tester, 'Pomodoro');
    await tester.tap(find.text('Write report'));
    await tester.pumpAndSettle();
    await openFromDrawer(tester, 'Calendar');
    await openFromDrawer(tester, 'Pomodoro');
    expect(find.text('No task chosen'), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('a task without a date is added to the plan and chosen', (
    tester,
  ) async {
    final app = TestApp();
    await DriftTaskRepository(app.db)
        .createTask(const TaskDraft(title: 'Write report'));
    await app.pump(tester);
    await openFromDrawer(tester, 'Pomodoro');
    expect(find.text('Write report'), findsNothing);
    await tester.tap(find.text('Add a task to the plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Write report'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 1 session'), findsOneWidget);
    expect(find.text('No task chosen'), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('history on a tablet: a tap on a day lists its timers', (
    tester,
  ) async {
    final app = TestApp();
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - now.weekday + 1 - 7);
    final repo = DriftFocusRepository(app.db);
    // One short, one long and one very long day.
    for (final (day, count, seconds) in [
      (0, 1, 60),
      (1, 3, 1500),
      (2, 20, 3000),
    ]) {
      for (var i = 0; i < count; i++) {
        await repo.addSession(
          startedAt: monday.add(Duration(days: day, minutes: 60 * i)),
          seconds: seconds,
          plannedSeconds: 1500,
        );
      }
    }
    await app.pump(tester, size: const Size(1400, 2400));
    await openFromDrawer(tester, 'Pomodoro');
    await tester.tap(find.text('See all history'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    expect(find.text('24 timers, 23 finished'), findsOneWidget);
    expect(find.text('Wednesday'), findsOneWidget, reason: 'last with timers');
    await tester.tap(find.textContaining('Tue'));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday'), findsOneWidget);
    expect(find.text('3 timers, 1 h 15'), findsOneWidget);
    await app.shutDown(tester);
  });
}
