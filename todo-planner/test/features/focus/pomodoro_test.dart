import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/focus/data/drift_focus_repository.dart';
import 'package:planner/features/focus/domain/pomodoro.dart';

import '../../support/drawer_nav.dart';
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
    expect(find.text('Focus'), findsOneWidget);

    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('Start'), findsOneWidget);
    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(find.text('25:00'), findsOneWidget);
    await app.shutDown(tester);
  });
}
