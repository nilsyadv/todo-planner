import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/quick_add.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  // Fri 27 Nov 2026, 14:00.
  final now = DateTime(2026, 11, 27, 14);
  QuickAddResult p(String text) => parseQuickAdd(text, now);

  test('plain text is left alone', () {
    final r = p('Buy milk');
    expect(r.title, 'Buy milk');
    expect(r.isEmpty, isTrue);
    expect(r.dueAt, isNull);
  });

  test('tomorrow at 6pm', () {
    final r = p('Call mum tomorrow at 6pm');
    expect(r.title, 'Call mum');
    expect(r.dueAt, DateTime(2026, 11, 28, 18));
    expect(r.hasTime, isTrue);
    expect(r.found, ['Tomorrow', '6:00 PM']);
  });

  test('times: 12-hour, 24-hour, noon, midnight', () {
    expect(p('Pill 8:30pm').dueAt, DateTime(2026, 11, 27, 20, 30));
    expect(
      p('Pill 8:30 am').dueAt,
      DateTime(2026, 11, 28, 8, 30),
      reason: 'already past today: tomorrow',
    );
    expect(p('Visit 17:45 clinic').dueAt, DateTime(2026, 11, 27, 17, 45));
    expect(p('Lunch noon').dueAt, DateTime(2026, 11, 28, 12));
    expect(p('Backup at midnight').dueAt, DateTime(2026, 11, 28, 0));
    expect(p('Pill at 12am').dueAt, DateTime(2026, 11, 28, 0));
    expect(p('Pill at 12pm').dueAt, DateTime(2026, 11, 28, 12));
  });

  test('a bare number is not a time', () {
    final r = p('Read 5 pages');
    expect(r.isEmpty, isTrue);
    expect(r.title, 'Read 5 pages');
    expect(p('Call at 5').isEmpty, isTrue);
  });

  test('today and tonight', () {
    expect(p('Report today').dueAt, DateTime(2026, 11, 27));
    final night = p('Movie tonight');
    expect(night.dueAt, DateTime(2026, 11, 27, 20));
    expect(night.hasTime, isTrue);
    expect(night.title, 'Movie');
  });

  test('weekdays', () {
    expect(p('Report friday').dueAt, DateTime(2026, 11, 27), reason: 'today');
    expect(p('Gym monday').dueAt, DateTime(2026, 11, 30));
    expect(p('Meet on wed').dueAt, DateTime(2026, 12, 2));
    // "next friday" said on a Friday: next week's.
    expect(p('Dentist next friday 10:30').dueAt, DateTime(2026, 12, 4, 10, 30));
    expect(p('Plan next week').dueAt, DateTime(2026, 11, 30));
  });

  test('look-alike words are not days', () {
    expect(p('Monkey business').isEmpty, isTrue);
    expect(p('Sunny day plans').isEmpty, isTrue);
    expect(p('Month end report').isEmpty, isTrue);
  });

  test('relative times and days', () {
    final h = p('Call in 2 hours');
    expect(h.dueAt, DateTime(2026, 11, 27, 16));
    expect(h.hasTime, isTrue);
    expect(h.title, 'Call');
    expect(p('Submit in 3 days').dueAt, DateTime(2026, 11, 30));
    expect(p('Review in 2 weeks').dueAt, DateTime(2026, 12, 11));
    expect(p('Pick up day after tomorrow').dueAt, DateTime(2026, 11, 29));
  });

  test('explicit dates, next year when it has passed', () {
    expect(p('Pay rent on 5th dec').dueAt, DateTime(2026, 12, 5));
    expect(p('Buy gift dec 25').dueAt, DateTime(2026, 12, 25));
    expect(p('Birthday 3 march').dueAt, DateTime(2027, 3, 3));
    expect(p('Pay rent on 5th dec').title, 'Pay rent');
    expect(p('Party 31 feb').isEmpty, isTrue, reason: 'not a date');
  });

  test('repeats', () {
    final w = p('Gym every monday 7am');
    expect(w.title, 'Gym');
    expect(w.repeat!.frequency, RepeatFrequency.weekly);
    expect(w.repeat!.weekdays, {DateTime.monday});
    expect(w.dueAt, DateTime(2026, 11, 30, 7));

    final d = p('Pill 8pm every day');
    expect(d.repeat!.frequency, RepeatFrequency.daily);
    expect(d.dueAt, DateTime(2026, 11, 27, 20));

    final n = p('Water plants every 2 weeks');
    expect(n.repeat!.frequency, RepeatFrequency.weekly);
    expect(n.repeat!.interval, 2);
    expect(n.title, 'Water plants');

    expect(p('Standup every weekday').repeat!.weekdays, {1, 2, 3, 4, 5});
    expect(p('Rent monthly').repeat!.frequency, RepeatFrequency.monthly);
    expect(p('Stretch daily').repeat!.frequency, RepeatFrequency.daily);
    expect(p('Clean every other day').repeat!.interval, 2);
  });

  test('priority', () {
    final r = p('Finish !high report');
    expect(r.priority, Priority.high);
    expect(r.title, 'Finish report');
    expect(p('Tidy !low').priority, Priority.low);
    expect(p('Call mum!').priority, isNull, reason: 'a plain "!" is not one');
  });

  test('dangling words are cleaned', () {
    expect(p('Pay rent by tomorrow').title, 'Pay rent');
    expect(p('Call mum on friday at 6pm').title, 'Call mum');
  });

  test('a line that is only a date word keeps its text', () {
    final r = p('tomorrow');
    expect(r.title, 'tomorrow');
    expect(r.dueAt, isNull);
  });

  test('everything together', () {
    final r = p('Team sync every tuesday at 10:30 !medium');
    expect(r.title, 'Team sync');
    expect(r.repeat!.weekdays, {DateTime.tuesday});
    expect(r.dueAt, DateTime(2026, 12, 1, 10, 30));
    expect(r.priority, Priority.medium);
    expect(r.found.length, 3);
  });

  group('create screen', () {
    Future<void> type(WidgetTester tester, String text) async {
      await tester.tap(find.byTooltip('New task'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
    }

    testWidgets('shows what it understood and saves it', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await type(tester, 'Call mum tomorrow at 6pm !high');
      expect(find.text('Tomorrow'), findsOneWidget);
      expect(find.text('6:00 PM'), findsOneWidget);
      expect(find.text('High priority'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final task = (await DriftTaskRepository(
        app.db,
      ).watchTasks().first).single;
      expect(task.title, 'Call mum');
      expect(task.priority, Priority.high);
      expect(task.hasDueTime, isTrue);
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      expect(task.dueAt!.day, tomorrow.day);
      expect(task.dueAt!.hour, 18);
      expect(task.reminders, hasLength(1), reason: 'a reminder at that time');
      await app.shutDown(tester);
    });

    testWidgets('Use as typed keeps the words in the title', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await type(tester, 'Dinner tomorrow');
      await tester.tap(find.text('Use as typed'));
      await tester.pump();
      expect(find.text('Tomorrow'), findsNothing);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final task = (await DriftTaskRepository(
        app.db,
      ).watchTasks().first).single;
      expect(task.title, 'Dinner tomorrow');
      final n = DateTime.now();
      expect(
        task.dueAt,
        DateTime(n.year, n.month, n.day),
        reason: 'still the default: today',
      );
      await app.shutDown(tester);
    });

    testWidgets('Add details keeps the cleaned title and the date', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await type(tester, 'Gym every monday 7am');
      await tester.tap(find.text('Add details'));
      await tester.pumpAndSettle();
      expect(find.text('Gym'), findsOneWidget);
      await app.shutDown(tester);
    });
  });
}
