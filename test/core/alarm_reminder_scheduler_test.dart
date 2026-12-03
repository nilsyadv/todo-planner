import 'dart:async';
import 'dart:convert';

import 'package:alarm/alarm.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/notifications/alarm_gateway.dart';
import 'package:planner/core/notifications/alarm_reminder_scheduler.dart';
import 'package:planner/features/tasks/domain/reminder.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import '../support/fake_scheduler.dart';

class FakeAlarmGateway implements AlarmGateway {
  final stored = <int, AlarmSettings>{};
  final ringingNow = <int>{};
  final stops = <int>[];
  final _ring = StreamController<Set<AlarmSettings>>.broadcast();

  @override
  Future<void> init() async {}

  @override
  Future<List<AlarmSettings>> alarms() async => stored.values.toList();

  @override
  Future<AlarmSettings?> alarm(int id) async => stored[id];

  @override
  Future<bool> set(AlarmSettings settings) async {
    stored[settings.id] = settings;
    return true;
  }

  @override
  Future<bool> stop(int id) async {
    stops.add(id);
    stored.remove(id);
    return true;
  }

  @override
  Future<bool> isRinging(int id) async => ringingNow.contains(id);

  @override
  Stream<Set<AlarmSettings>> get ringing => _ring.stream;

  void ring(Set<AlarmSettings> s) => _ring.add(s);
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  final now = DateTime(2026, 6, 1, 9);
  late FakeAlarmGateway gateway;
  late AlarmReminderScheduler scheduler;

  setUp(() {
    gateway = FakeAlarmGateway();
    scheduler = AlarmReminderScheduler(
      gateway,
      FakeReminderScheduler(),
      localZoneId: () => 'UTC',
      clock: () => now,
    );
  });

  final due = DateTime(2026, 6, 1, 18);
  Task task({bool done = false}) {
    final c = DateTime(2026, 1, 1);
    return Task(
      id: 't1',
      title: 'Pay rent',
      priority: Priority.none,
      isStarred: false,
      isDone: done,
      hasDueTime: true,
      createdAt: c,
      updatedAt: c,
      dueAt: due,
      completedAt: done ? due : null,
      reminders: const [Reminder(id: 'r1', offsetMinutes: 0)],
    );
  }

  test('schedules one ringing alarm per reminder', () async {
    await scheduler.sync([task()]);
    expect(gateway.stored, hasLength(1));
    final a = gateway.stored.values.single;
    expect(a.loopAudio, isTrue);
    expect(a.vibrate, isTrue);
    expect(a.androidFullScreenIntent, isTrue);
    expect(a.androidAlarmClock, isTrue);
    expect(a.assetAudioPath, AlarmReminderScheduler.assetPath);
  });

  test('syncing twice does not duplicate', () async {
    await scheduler.sync([task()]);
    final id = gateway.stored.keys.single;
    await scheduler.sync([task()]);
    expect(gateway.stored.keys, [id]);
    expect(gateway.stops, isEmpty);
  });

  test('done task drops its alarm', () async {
    await scheduler.sync([task()]);
    await scheduler.sync([task(done: true)]);
    expect(gateway.stored, isEmpty);
  });

  test('ringing alarm is never cut off', () async {
    await scheduler.sync([task()]);
    final id = gateway.stored.keys.single;
    gateway.ringingNow.add(id);
    await scheduler.sync(const []);
    expect(gateway.stored.containsKey(id), isTrue);
  });

  test(
    'snooze replaces the alarm with a later one and survives sync',
    () async {
      await scheduler.sync([task()]);
      final id = gateway.stored.keys.single;
      await scheduler.snoozeAlarm(id, const Duration(minutes: 5));

      expect(gateway.stored.containsKey(id), isFalse);
      final snooze = gateway.stored.values.single;
      expect(snooze.dateTime, now.add(const Duration(minutes: 5)));
      expect(jsonDecode(snooze.payload!)['snooze'], isTrue);

      await scheduler.sync([task()]);
      expect(gateway.stored.values.map((a) => a.id), contains(snooze.id));

      // Task finished: the snooze goes away.
      await scheduler.sync([task(done: true)]);
      expect(gateway.stored.containsKey(snooze.id), isFalse);
    },
  );

  test('ringing stream maps payload', () async {
    await scheduler.sync([task()]);
    final a = gateway.stored.values.single;
    final future = scheduler.ringing.first;
    gateway.ring({a});
    final r = (await future).single;
    expect(r.taskId, 't1');
    expect(r.id, a.id);
    expect(r.recurring, isFalse);
  });

  group('ring again until done', () {
    late DateTime clock;
    late AlarmReminderScheduler nagging;

    setUp(() {
      clock = now;
      nagging = AlarmReminderScheduler(
        gateway,
        FakeReminderScheduler(),
        localZoneId: () => 'UTC',
        clock: () => clock,
        nagMinutes: () => 10,
      );
    });

    test('off by default: one alarm only', () async {
      await scheduler.sync([task()]);
      expect(gateway.stored, hasLength(1));
    });

    test('three repeats every 10 minutes after the reminder', () async {
      await nagging.sync([task()]);
      final times = gateway.stored.values.map((a) => a.dateTime).toList()
        ..sort();
      expect(times, [
        due,
        due.add(const Duration(minutes: 10)),
        due.add(const Duration(minutes: 20)),
        due.add(const Duration(minutes: 30)),
      ]);
      final repeat = gateway.stored.values.firstWhere(
        (a) => jsonDecode(a.payload!)['nag'] == 1,
      );
      expect(repeat.notificationSettings.body, startsWith('Still open'));

      // Syncing again changes nothing.
      final ids = gateway.stored.keys.toSet();
      await nagging.sync([task()]);
      expect(gateway.stored.keys.toSet(), ids);
    });

    test('finishing the task cancels the repeats', () async {
      await nagging.sync([task()]);
      await nagging.sync([task(done: true)]);
      expect(gateway.stored, isEmpty);
    });

    test(
      'repeats stay after the first reminder went off, while open',
      () async {
        await nagging.sync([task()]);
        // The reminder has rung (and was stopped): it is gone, repeats remain.
        final first = gateway.stored.values.firstWhere(
          (a) => a.dateTime == due,
        );
        gateway.stored.remove(first.id);
        clock = due.add(const Duration(minutes: 1));

        await nagging.sync([task()]);
        expect(gateway.stored, hasLength(3), reason: 'not cancelled');

        await nagging.sync([task(done: true)]);
        expect(gateway.stored, isEmpty);
      },
    );

    test('turning repeats off removes the pending ones', () async {
      await nagging.sync([task()]);
      await scheduler.sync([task()]); // nag = off
      expect(gateway.stored, hasLength(1));
    });
  });
}
