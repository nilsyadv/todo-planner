import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/categories/domain/category.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/templates/domain/task_template.dart';

void main() {
  // Wednesday.
  final today = DateTime(2026, 11, 25);

  const categories = [
    Category(id: 'p', name: 'Personal', colorValue: 0, sortOrder: 0),
    Category(id: 'w', name: 'Work', colorValue: 0, sortOrder: 1),
    Category(id: 's', name: 'Study', colorValue: 0, sortOrder: 2),
  ];

  TaskTemplate template(String id) =>
      builtInTemplates.firstWhere((t) => t.id == id);

  test('nextWeekday: today counts, otherwise the next one', () {
    expect(nextWeekday(today, DateTime.wednesday), today);
    expect(nextWeekday(today, DateTime.thursday), DateTime(2026, 11, 26));
    expect(nextWeekday(today, DateTime.monday), DateTime(2026, 11, 30));
    expect(nextWeekday(today, DateTime.tuesday), DateTime(2026, 12, 1));
    // Across a month and a year end.
    expect(
      nextWeekday(DateTime(2026, 12, 31), DateTime.monday),
      DateTime(2027, 1, 4),
    );
  });

  group('templateToDrafts', () {
    test('weekday task: next such day, with time and weekly repeat', () {
      final d = templateToDrafts(
        template('work'),
        categories,
        today: today,
      ).first;
      expect(d.title, 'Plan the week');
      expect(d.dueAt, DateTime(2026, 11, 30, 9, 0)); // next Monday
      expect(d.hasDueTime, isTrue);
      expect(d.repeat!.frequency, RepeatFrequency.weekly);
      expect(d.repeat!.weekdays, {DateTime.monday});
      expect(d.reminderOffsets, [10]);
      expect(d.categoryId, 'w');
      expect(d.subtaskTitles, hasLength(3));
    });

    test('offset task: counted from today, date-only without a time', () {
      final d = templateToDrafts(
        template('travel'),
        categories,
        today: today,
      ).firstWhere((x) => x.title == 'Book transport and stay');
      expect(d.dueAt, DateTime(2026, 11, 26));
      expect(d.hasDueTime, isFalse);
      expect(d.repeat, isNull);
    });

    test('offset that crosses a month end', () {
      final d = templateToDrafts(
        template('travel'),
        categories,
        today: DateTime(2026, 11, 25),
      ).firstWhere((x) => x.title == 'Check in online');
      expect(d.dueAt, DateTime(2026, 12, 8, 8, 0)); // +13 days
      expect(d.reminderOffsets, [60]);
    });

    test('wishlist items have no date, repeat or reminder', () {
      for (final d in templateToDrafts(
        template('wishlist'),
        categories,
        today: today,
      )) {
        expect(d.dueAt, isNull, reason: d.title);
        expect(d.repeat, isNull);
        expect(d.reminderOffsets, isEmpty);
        expect(d.notes, isNotNull);
      }
    });

    test('yearly birthday repeat', () {
      final d = templateToDrafts(
        template('birthdays'),
        categories,
        today: today,
      ).first;
      expect(d.repeat!.frequency, RepeatFrequency.yearly);
      expect(d.reminderOffsets, [1440]);
    });

    test('categories are matched by name; missing ones are left empty', () {
      final withCats = templateToDrafts(
        template('study'),
        categories,
        today: today,
      );
      expect(withCats.every((d) => d.categoryId == 's'), isTrue);
      final without = templateToDrafts(
        template('study'),
        const [],
        today: today,
      );
      expect(without.every((d) => d.categoryId == null), isTrue);
    });

    test('the same template on another day moves every date', () {
      final a = templateToDrafts(
        template('travel'),
        categories,
        today: DateTime(2026, 1, 1),
      );
      final b = templateToDrafts(
        template('travel'),
        categories,
        today: DateTime(2026, 6, 1),
      );
      expect(a.first.dueAt, DateTime(2026, 1, 1));
      expect(b.first.dueAt, DateTime(2026, 6, 1));
    });
  });

  group('built-in templates are well formed', () {
    test('the six asked for exist, ids unique', () {
      expect(builtInTemplates.map((t) => t.id), [
        'work',
        'study',
        'fitness',
        'travel',
        'birthdays',
        'wishlist',
      ]);
      expect({for (final t in builtInTemplates) t.id}, hasLength(6));
    });

    for (final t in builtInTemplates) {
      test('${t.id}: every task is valid', () {
        expect(t.name, isNotEmpty);
        expect(t.description, isNotEmpty);
        expect(t.tasks, isNotEmpty);
        expect(t.tasks.length, lessThanOrEqualTo(10));

        for (final task in t.tasks) {
          expect(task.title.trim(), isNotEmpty);
          expect(task.title.length, lessThanOrEqualTo(200));
          if (task.time != null) {
            expect(
              task.time,
              matches(RegExp(r'^([01]\d|2[0-3]):[0-5]\d$')),
              reason: task.title,
            );
            expect(
              task.weekday != null || task.dayOffset != null,
              isTrue,
              reason: '${task.title}: a time needs a day',
            );
          }
          if (task.weekday != null) {
            expect(task.weekday, inInclusiveRange(1, 7));
          }
          if (task.repeat != null || task.reminderMinutesBefore != null) {
            expect(
              task.weekday != null || task.dayOffset != null,
              isTrue,
              reason: '${task.title}: repeat/reminder need a day',
            );
          }
          // Whatever the template says must produce a valid repeat rule.
          if (task.repeat != null) {
            expect(
              RepeatRule.tryParse(task.repeat!.toRruleString()),
              task.repeat,
            );
          }
        }
      });
    }

    test('every template turns into drafts the app can create', () {
      for (final t in builtInTemplates) {
        final drafts = templateToDrafts(t, categories, today: today);
        expect(drafts, hasLength(t.tasks.length));
        for (final d in drafts) {
          expect(d.title, isNotEmpty);
          // A repeat or reminder always has a due date to hang on.
          if (d.repeat != null || d.reminderOffsets.isNotEmpty) {
            expect(d.dueAt, isNotNull, reason: d.title);
          }
        }
      }
    });
  });
}
