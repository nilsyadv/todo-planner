import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:planner/features/tasks/domain/task_filter.dart';

Task t(
  String id, {
  String title = 'task',
  String? notes,
  String? categoryId,
  Priority priority = Priority.none,
  bool starred = false,
  bool done = false,
  DateTime? due,
  bool hasTime = false,
  DateTime? created,
}) {
  final c = created ?? DateTime(2026, 1, 1);
  return Task(
    id: id,
    title: title,
    notes: notes,
    categoryId: categoryId,
    priority: priority,
    isStarred: starred,
    isDone: done,
    dueAt: due,
    hasDueTime: hasTime,
    createdAt: c,
    updatedAt: c,
  );
}

void main() {
  group('applyTaskFilter', () {
    test('filters by category', () {
      final r = applyTaskFilter([
        t('a', categoryId: 'x'),
        t('b', categoryId: 'y'),
        t('c'),
      ], const TaskFilter(categoryId: 'x'));
      expect(r.map((e) => e.id), ['a']);
    });

    test('hides completed when showCompleted is false', () {
      final r = applyTaskFilter([
        t('a', done: true),
        t('b'),
      ], const TaskFilter(showCompleted: false));
      expect(r.map((e) => e.id), ['b']);
    });

    test('searches title and notes, case-insensitive', () {
      final r = applyTaskFilter([
        t('a', title: 'Buy MILK'),
        t('b', title: 'x', notes: 'remember milk'),
        t('c', title: 'other'),
      ], const TaskFilter(query: ' milk '));
      expect(r.map((e) => e.id).toSet(), {'a', 'b'});
    });
  });

  group('sorting', () {
    test('open before done', () {
      final r = applyTaskFilter([
        t('done', done: true, starred: true),
        t('open'),
      ], const TaskFilter());
      expect(r.map((e) => e.id), ['open', 'done']);
    });

    test('starred, then priority, then due date, then newest', () {
      final r = applyTaskFilter([
        t('newest', created: DateTime(2026, 3, 1)),
        t('oldest', created: DateTime(2026, 1, 1)),
        t('dueLate', due: DateTime(2026, 6, 10)),
        t('dueSoon', due: DateTime(2026, 6, 1)),
        t('high', priority: Priority.high),
        t('star', starred: true),
      ], const TaskFilter());
      expect(r.map((e) => e.id), [
        'star',
        'high',
        'dueSoon',
        'dueLate',
        'newest',
        'oldest',
      ]);
    });
  });

  group('Task.isOverdue', () {
    final now = DateTime(2026, 6, 15, 12);

    test('date-only task due today is not overdue', () {
      expect(t('a', due: DateTime(2026, 6, 15)).isOverdue(now), isFalse);
    });

    test('date-only task due yesterday is overdue', () {
      expect(t('a', due: DateTime(2026, 6, 14)).isOverdue(now), isTrue);
    });

    test('timed task earlier today is overdue', () {
      final task = t('a', due: DateTime(2026, 6, 15, 9), hasTime: true);
      expect(task.isOverdue(now), isTrue);
    });

    test('done task is never overdue', () {
      expect(
        t('a', due: DateTime(2026, 6, 1), done: true).isOverdue(now),
        isFalse,
      );
    });
  });
}
