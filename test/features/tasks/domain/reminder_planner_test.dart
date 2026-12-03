import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/reminder.dart';
import 'package:planner/features/tasks/domain/reminder_planner.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:timezone/data/latest.dart' as tz_data;

Task task({
  String id = 't1',
  String title = 'Pay rent',
  DateTime? due,
  bool hasTime = true,
  List<int> offsets = const [0],
  bool done = false,
  RepeatRule? repeat,
  Set<int> handled = const {},
  String zone = 'UTC',
}) {
  final c = DateTime.utc(2026, 1, 1);
  return Task(
    id: id,
    title: title,
    priority: Priority.none,
    isStarred: false,
    isDone: done,
    hasDueTime: hasTime,
    createdAt: c,
    updatedAt: c,
    dueAt: due,
    seriesStart: repeat == null ? null : due,
    rrule: repeat?.toRruleString(),
    timezone: repeat == null ? null : zone,
    completedOccurrences: handled,
    reminders: [
      for (var i = 0; i < offsets.length; i++)
        Reminder(id: 'r$i', offsetMinutes: offsets[i]),
    ],
  );
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  final now = DateTime.utc(2026, 6, 10, 8);

  List<PlannedNotification> plan(
    List<Task> tasks, {
    int maxTotal = 50,
    int perTask = 5,
  }) => planNotifications(
    tasks: tasks,
    now: now,
    localZoneId: 'UTC',
    maxTotal: maxTotal,
    occurrencesPerTask: perTask,
  );

  test('one-off timed task: one notification per reminder', () {
    final r = plan([
      task(due: DateTime.utc(2026, 6, 10, 9), offsets: [0, 30]),
    ]);
    expect(r.map((n) => n.fireAt.toUtc()), [
      DateTime.utc(2026, 6, 10, 8, 30),
      DateTime.utc(2026, 6, 10, 9),
    ]);
    expect(r.map((n) => n.body), ['Due in 30 minutes', 'Due now']);
    expect(r.first.title, 'Pay rent');
    expect(r.first.taskId, 't1');
  });

  test('reminders already in the past are dropped', () {
    final r = plan([
      task(due: DateTime.utc(2026, 6, 10, 8, 20), offsets: [0, 60]),
    ]);
    expect(r.map((n) => n.fireAt.toUtc()), [DateTime.utc(2026, 6, 10, 8, 20)]);
  });

  test('date-only task fires at 9:00 on the due date', () {
    final r = plan([
      task(due: DateTime.utc(2026, 6, 11), hasTime: false, offsets: [0, 1440]),
    ]);
    expect(r.map((n) => n.fireAt.toUtc()), [
      DateTime.utc(2026, 6, 10, 9), // one day before
      DateTime.utc(2026, 6, 11, 9),
    ]);
    expect(r.map((n) => n.body), ['Due tomorrow', 'Due today']);
  });

  test('done tasks, tasks without reminders or due date are skipped', () {
    expect(
      plan([
        task(id: 'a', due: DateTime.utc(2026, 6, 11, 9), done: true),
        task(id: 'b', due: DateTime.utc(2026, 6, 11, 9), offsets: const []),
        task(id: 'c', due: null),
      ]),
      isEmpty,
    );
  });

  test('recurring: next N open occurrences, handled ones skipped', () {
    final start = DateTime.utc(2026, 6, 10, 9);
    final r = plan([
      task(
        due: start,
        repeat: const RepeatRule(frequency: RepeatFrequency.daily),
        handled: {start.millisecondsSinceEpoch}, // today's already done
      ),
    ], perTask: 3);
    expect(r.map((n) => n.fireAt.toUtc().day), [11, 12, 13]);
  });

  test('recurring date-only keeps a today reminder that is still ahead', () {
    // Occurrence is today at 00:00 (past) but 9:00 is still ahead of 08:00.
    final r = plan([
      task(
        due: DateTime.utc(2026, 6, 10),
        hasTime: false,
        repeat: const RepeatRule(frequency: RepeatFrequency.daily),
      ),
    ], perTask: 2);
    expect(r.first.fireAt.toUtc(), DateTime.utc(2026, 6, 10, 9));
  });

  test('finite recurring series stops at its end', () {
    final r = plan([
      task(
        due: DateTime.utc(2026, 6, 10, 9),
        repeat: const RepeatRule(frequency: RepeatFrequency.daily, count: 2),
      ),
    ]);
    expect(r, hasLength(2));
  });

  test('overall cap keeps the soonest notifications', () {
    final r = plan([
      task(id: 'late', due: DateTime.utc(2026, 6, 20, 9)),
      task(id: 'soon', due: DateTime.utc(2026, 6, 10, 9)),
      task(id: 'mid', due: DateTime.utc(2026, 6, 15, 9)),
    ], maxTotal: 2);
    expect(r.map((n) => n.taskId), ['soon', 'mid']);
  });

  test('ids are stable and unique per occurrence and reminder', () {
    final tasks = [
      task(
        due: DateTime.utc(2026, 6, 10, 9),
        offsets: [0, 30],
        repeat: const RepeatRule(frequency: RepeatFrequency.daily),
      ),
    ];
    final a = plan(tasks, perTask: 3);
    final b = plan(tasks, perTask: 3);
    expect(a.map((n) => n.id), b.map((n) => n.id));
    expect(a.map((n) => n.id).toSet(), hasLength(a.length));
    expect(a.every((n) => n.id >= 0 && n.id <= 0x7FFFFFFF), isTrue);
  });

  test('DST: daily 9:00 New York reminder moves in UTC, not on the clock', () {
    final ny = DateTime.utc(2026, 3, 6, 14); // 9:00 EST
    final r = planNotifications(
      tasks: [
        task(
          due: ny,
          repeat: const RepeatRule(frequency: RepeatFrequency.daily),
          zone: 'America/New_York',
        ),
      ],
      now: DateTime.utc(2026, 3, 6, 13),
      localZoneId: 'America/New_York',
      occurrencesPerTask: 4,
    );
    expect(r.map((n) => n.fireAt.hour), [9, 9, 9, 9]);
    expect(r.map((n) => n.fireAt.toUtc().hour), [14, 14, 13, 13]);
  });

  group('reminderBody', () {
    test('timed', () {
      expect(reminderBody(0, true), 'Due now');
      expect(reminderBody(60, true), 'Due in 1 hour');
      expect(reminderBody(120, true), 'Due in 2 hours');
      expect(reminderBody(1440, true), 'Due in 1 day');
      expect(reminderBody(7, true), 'Due in 7 minutes');
    });
  });
}
