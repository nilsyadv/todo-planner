import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/categories/domain/category.dart';
import 'package:planner/features/planner/domain/ai_plan.dart';
import 'package:planner/features/planner/domain/plan_mapping.dart';
import 'package:planner/features/planner/domain/planner_exception.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/task.dart';

void main() {
  final today = DateTime(2026, 11, 24);

  AiPlan parse(Object? json) => AiPlan.fromJson(json);

  Matcher invalid() => throwsA(
    isA<PlannerException>().having(
      (e) => e.kind,
      'kind',
      PlannerErrorKind.invalidResponse,
    ),
  );

  group('AiPlan.fromJson', () {
    test('reads every field', () {
      final plan = parse({
        'summary': ' A plan ',
        'tasks': [
          {
            'title': 'Revise',
            'notes': 'chapter 3',
            'date': '2026-11-25',
            'time': '09:30',
            'priority': 'high',
            'category': 'Study',
            'subtasks': ['notes', 'quiz'],
            'repeat': {
              'frequency': 'weekly',
              'interval': 2,
              'weekdays': [1, 3],
            },
            'reminderMinutesBefore': 15,
          },
        ],
      });

      expect(plan.summary, 'A plan');
      final t = plan.tasks.single;
      expect(t.title, 'Revise');
      expect(t.notes, 'chapter 3');
      expect(t.date, DateTime(2026, 11, 25));
      expect((t.hour, t.minute), (9, 30));
      expect(t.hasTime, isTrue);
      expect(t.priority, Priority.high);
      expect(t.category, 'Study');
      expect(t.subtasks, ['notes', 'quiz']);
      expect(t.repeat!.frequency, RepeatFrequency.weekly);
      expect(t.repeat!.interval, 2);
      expect(t.repeat!.weekdays, {1, 3});
      expect(t.reminderMinutesBefore, 15);
    });

    test('only a title is required; the rest has safe defaults', () {
      final t = parse({
        'tasks': [
          {'title': 'Just this'},
        ],
      }).tasks.single;
      expect(t.priority, Priority.none);
      expect(t.date, isNull);
      expect(t.hasTime, isFalse);
      expect(t.subtasks, isEmpty);
      expect(t.repeat, isNull);
    });

    test('drops invalid fields without failing the task', () {
      final t = parse({
        'tasks': [
          {
            'title': 'x',
            'date': '2026-02-30', // rolls over, so rejected
            'time': '25:00',
            'priority': 'urgent',
            'subtasks': ['', 5, ' ok '],
            'repeat': {'frequency': 'hourly'},
            'reminderMinutesBefore': -1,
          },
        ],
      }).tasks.single;
      expect(t.date, isNull);
      expect(t.hasTime, isFalse);
      expect(t.priority, Priority.none);
      expect(t.subtasks, ['ok']);
      expect(t.repeat, isNull);
      expect(t.reminderMinutesBefore, isNull);
    });

    test('repeat interval is clamped, weekdays only count for weekly', () {
      final plan = parse({
        'tasks': [
          {
            'title': 'a',
            'repeat': {
              'frequency': 'daily',
              'interval': 900,
              'weekdays': [1],
            },
          },
          {
            'title': 'b',
            'repeat': {
              'frequency': 'weekly',
              'weekdays': [0, 8, 2],
            },
          },
        ],
      });
      expect(plan.tasks[0].repeat!.interval, 99);
      expect(plan.tasks[0].repeat!.weekdays, isEmpty);
      expect(plan.tasks[1].repeat!.weekdays, {2});
    });

    test('skips junk entries, keeps good ones, caps at 20', () {
      final plan = parse({
        'tasks': [
          null,
          'x',
          {'title': ''},
          {'title': 'Real'},
          for (var i = 0; i < 40; i++) {'title': 'T$i'},
        ],
      });
      expect(plan.tasks.first.title, 'Real');
      expect(plan.tasks, hasLength(20));
    });

    test('an answer that is not a plan is an invalidResponse error', () {
      expect(() => parse(null), invalid());
      expect(() => parse('hi'), invalid());
      expect(() => parse(<String, Object?>{}), invalid());
      expect(() => parse({'tasks': 'no'}), invalid());
      expect(() => parse({'tasks': <Object>[]}), invalid());
      expect(
        () => parse({
          'tasks': [
            {'title': ''},
          ],
        }),
        invalid(),
      );
    });
  });

  group('planToDrafts', () {
    const categories = [
      Category(id: 'c1', name: 'Study', colorValue: 0, sortOrder: 0),
      Category(id: 'c2', name: 'Work', colorValue: 0, sortOrder: 1),
    ];

    TaskDraft one(
      Map<String, Object?> task, {
      List<Category> cats = categories,
    }) => planToDrafts(
      parse({
        'tasks': [task],
      }),
      cats,
      today: today,
    ).single;

    test('timed task', () {
      final d = one({'title': 'a', 'date': '2026-11-25', 'time': '09:30'});
      expect(d.dueAt, DateTime(2026, 11, 25, 9, 30));
      expect(d.hasDueTime, isTrue);
    });

    test('date-only task', () {
      final d = one({'title': 'a', 'date': '2026-11-25'});
      expect(d.dueAt, DateTime(2026, 11, 25));
      expect(d.hasDueTime, isFalse);
    });

    test('no date and nothing that needs one: stays undated', () {
      final d = one({'title': 'a', 'priority': 'low'});
      expect(d.dueAt, isNull);
      expect(d.priority, Priority.low);
    });

    test('a time, repeat or reminder without a date lands on today', () {
      expect(
        one({'title': 'a', 'time': '08:00'}).dueAt,
        DateTime(2026, 11, 24, 8),
      );
      final r = one({
        'title': 'a',
        'repeat': {'frequency': 'daily'},
      });
      expect(r.dueAt, today);
      expect(r.repeat!.frequency, RepeatFrequency.daily);
      expect(one({'title': 'a', 'reminderMinutesBefore': 5}).dueAt, today);
    });

    test('repeat carries interval and weekly weekdays', () {
      final d = one({
        'title': 'a',
        'date': '2026-11-25',
        'repeat': {
          'frequency': 'weekly',
          'interval': 2,
          'weekdays': [1, 3],
        },
      });
      expect(d.repeat!.interval, 2);
      expect(d.repeat!.weekdays, {1, 3});
      // It round-trips into the app's own RRULE format.
      expect(RepeatRule.tryParse(d.repeat!.toRruleString()), d.repeat);
    });

    test('reminder becomes an offset', () {
      final d = one({
        'title': 'a',
        'date': '2026-11-25',
        'time': '09:00',
        'reminderMinutesBefore': 30,
      });
      expect(d.reminderOffsets, [30]);
    });

    test('category matched by name, ignoring case and spaces', () {
      expect(one({'title': 'a', 'category': ' study '}).categoryId, 'c1');
      expect(one({'title': 'a', 'category': 'WORK'}).categoryId, 'c2');
      expect(one({'title': 'a', 'category': 'Gym'}).categoryId, isNull);
      expect(one({'title': 'a'}).categoryId, isNull);
      expect(
        one({'title': 'a', 'category': 'Study'}, cats: const []).categoryId,
        isNull,
      );
    });

    test('subtasks become checklist items', () {
      final d = one({
        'title': 'a',
        'subtasks': ['x', 'y'],
      });
      expect(d.subtaskTitles, ['x', 'y']);
    });
  });
}
