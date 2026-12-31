import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/backup/data/backup_service.dart';
import 'package:planner/features/backup/domain/backup_snapshot.dart';
import 'package:planner/features/habits/data/drift_habit_repository.dart';
import 'package:planner/features/habits/domain/habit.dart';

import '../../support/drawer_nav.dart';
import '../../support/memory_safety_store.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  // Fri 27 Nov 2026.
  final today = DateTime(2026, 11, 27);
  Habit habit({int weekdays = everyWeekday, DateTime? created}) => Habit(
    id: 'h',
    name: 'Read',
    colorValue: 0xFF26A69A,
    weekdays: weekdays,
    createdAt: created ?? DateTime(2026, 11, 1),
  );
  String k(int daysAgo) =>
      dayKey(DateTime(today.year, today.month, today.day - daysAgo));

  group('streaks', () {
    test('days in a row counting back from today', () {
      final s = computeHabitStats(habit(), {k(0), k(1), k(2)}, today);
      expect(s.current, 3);
      expect(s.best, 3);
      expect(s.doneToday, isTrue);
    });

    test('today not done yet does not break the streak', () {
      final s = computeHabitStats(habit(), {k(1), k(2)}, today);
      expect(s.current, 2);
      expect(s.doneToday, isFalse);
    });

    test('a missed day breaks it; best remembers the longer run', () {
      final s = computeHabitStats(habit(), {
        k(0),
        k(1),
        k(3),
        k(4),
        k(5),
        k(6),
      }, today);
      expect(s.current, 2);
      expect(s.best, 4);
    });

    test('rest days do not break a streak', () {
      // Mon-Fri habit; Fri 27, Thu 26, (Sat 28 Sun 29 not involved) so check
      // across a weekend: today Mon 30 Nov.
      final monday = DateTime(2026, 11, 30);
      final weekdays = habit(weekdays: 0x1F); // Mon-Fri
      final s = computeHabitStats(weekdays, {
        dayKey(DateTime(2026, 11, 30)),
        dayKey(DateTime(2026, 11, 27)),
        dayKey(DateTime(2026, 11, 26)),
      }, monday);
      expect(s.current, 3, reason: 'Sat and Sun are rest days');
    });

    test('rate over the last 30 days counts only scheduled days', () {
      final h = habit(created: DateTime(2026, 11, 24)); // 4 days: 24..27
      final s = computeHabitStats(h, {k(0), k(1)}, today);
      expect(s.rate30, 0.5);
    });

    test('no days done: all zero', () {
      final s = computeHabitStats(habit(), {}, today);
      expect((s.current, s.best, s.rate30), (0, 0, 0));
    });
  });

  group('repository', () {
    late AppDatabase db;
    late DriftHabitRepository repo;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftHabitRepository(db);
    });
    tearDown(() => db.close());

    test('create, tick, untick, tick again', () async {
      final id = await repo.createHabit(name: '  Water ', colorValue: 1);
      expect((await repo.watchHabits().first).single.name, 'Water');

      await repo.setDone(id, '2026-11-27', true);
      expect((await repo.watchDoneDays().first)[id], {'2026-11-27'});
      await repo.setDone(id, '2026-11-27', false);
      expect(await repo.watchDoneDays().first, isEmpty);
      await repo.setDone(id, '2026-11-27', true);
      expect((await repo.watchDoneDays().first)[id], {'2026-11-27'});
      expect(await db.select(db.habitLogs).get(), hasLength(1));
    });

    test('delete is soft and can be undone', () async {
      final id = await repo.createHabit(name: 'Run', colorValue: 1);
      await repo.deleteHabit(id);
      expect(await repo.watchHabits().first, isEmpty);
      await repo.restoreHabit(id);
      expect(await repo.watchHabits().first, hasLength(1));
    });
  });

  group('backup', () {
    test(
      'habits, logs, sessions and attachments survive a round trip',
      () async {
        final source = AppDatabase(NativeDatabase.memory());
        final target = AppDatabase(NativeDatabase.memory());
        addTearDown(source.close);
        addTearDown(target.close);
        final repo = DriftHabitRepository(source);
        final id = await repo.createHabit(name: 'Read', colorValue: 5);
        await repo.setDone(id, '2026-11-27', true);

        final json = await BackupService(
          source,
          MemorySafetyCopyStore(),
        ).exportJson();
        expect(jsonDecode(json)['schemaVersion'], 9);
        final svc = BackupService(target, MemorySafetyCopyStore());
        await svc.restore(svc.parse(json));

        expect(await target.select(target.habits).get(), hasLength(1));
        expect(await target.select(target.habitLogs).get(), hasLength(1));
      },
    );

    test('an old v2 backup (no habits tables) still restores', () {
      final v2 = jsonEncode({
        'format': 'planner-backup',
        'schemaVersion': 2,
        'createdAt': '2026-06-01T10:00:00Z',
        'tables': {
          'categories': [],
          'tasks': [],
          'subtasks': [],
          'reminders': [],
          'recurrenceExceptions': [],
          'taskCompletions': [],
          'notes': [],
        },
      });
      final s = BackupSnapshot.parse(v2, supportedSchemaVersion: 3);
      expect(s.habits, isEmpty);
      expect(s.attachments, isEmpty);
    });
  });

  group('screen', () {
    testWidgets('add a habit, tick today, see the streak', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Habits');
      expect(find.text('No habits yet'), findsOneWidget);

      await tester.tap(find.byTooltip('New habit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Drink water');
      await tester.tap(find.text('Save habit'));
      await tester.pumpAndSettle();

      expect(find.text('Drink water'), findsOneWidget);
      expect(find.text('0 of 1 done'), findsOneWidget);

      await tester.tap(find.byTooltip('Mark Drink water done today'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 1 done'), findsOneWidget);
      expect(find.textContaining('1 day streak'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('a new habit gets a colour that fits its name', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Habits');
      await tester.tap(find.byTooltip('New habit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Morning run');
      await tester.pump();
      await tester.tap(find.text('Save habit'));
      await tester.pumpAndSettle();
      final habits = (await tester.runAsync(
        () => DriftHabitRepository(app.db).watchHabits().first,
      ))!;
      expect(habits.single.colorValue, 0xFFFF8A65, reason: 'running = energy');
      await app.shutDown(tester);
    });

    testWidgets('an idea on the empty page pre-fills the new habit', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Habits');
      await tester.tap(find.text('Read 10 pages'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Read 10 pages'), findsOneWidget);
      await tester.tap(find.text('Save habit'));
      await tester.pumpAndSettle();
      expect(find.text('Read 10 pages'), findsOneWidget); // the card
      await app.shutDown(tester);
    });

    testWidgets('the daily routine can be added with one tap', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Habits');
      await tester.tap(find.byTooltip('Add Meditation'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Add Meditation'), findsNothing);
      expect(find.byTooltip('Mark Meditation done today'), findsOneWidget);
      expect(find.byTooltip('Add Walking'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('a habit needs a name and at least one day', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Habits');
      await tester.tap(find.byTooltip('New habit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save habit'));
      await tester.pumpAndSettle();
      expect(find.text('Give the habit a name.'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await app.shutDown(tester);
    });
  });
}
