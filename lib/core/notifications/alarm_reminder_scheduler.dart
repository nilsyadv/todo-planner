import 'dart:async';
import 'dart:convert';

import 'package:alarm/alarm.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../features/tasks/domain/daily_summary.dart';
import '../../features/tasks/domain/reminder_planner.dart';
import '../../features/tasks/domain/task.dart' show Task;
import 'alarm_gateway.dart';
import 'reminder_scheduler.dart';

/// Reminders that RING, like the Clock app: loud looping sound, vibration,
/// full-screen over the lock screen, until the user stops or snoozes it.
///
/// Each reminder planned by [planNotifications] becomes one alarm. Alarms are
/// armed with `setAlarmClock`, which Doze and battery savers do not delay, and
/// survive a reboot. Permissions are delegated to [_permissions] (the
/// notification plugin already knows how to ask for them).
class AlarmReminderScheduler implements ReminderScheduler {
  AlarmReminderScheduler(
    this._gateway,
    this._permissions, {
    required String Function() localZoneId,
    DateTime Function()? clock,
    int Function()? nagMinutes,
  }) : _zoneOf = localZoneId,
       _now = clock ?? DateTime.now,
       _nagMinutes = nagMinutes ?? (() => 0);

  final AlarmGateway _gateway;

  /// Only asked for permissions, tap routing and launch details.
  final ReminderScheduler _permissions;
  final String Function() _zoneOf;
  final DateTime Function() _now;

  /// "Ring again until done": minutes between repeats, 0 = off.
  final int Function() _nagMinutes;

  /// How many extra rings follow a reminder that was not answered.
  static const nagRepeats = 3;

  static const assetPath = 'assets/audio/alarm.wav';
  static const defaultSnooze = Duration(minutes: 5);

  Future<void> _queue = Future.value();

  // ---------------------------------------------------------------- setup

  @override
  Future<void> init({void Function(String taskId)? onTap}) async {
    await _permissions.init(onTap: onTap);
    await _gateway.init();
  }

  @override
  Future<String?> launchTaskId() => _permissions.launchTaskId();

  @override
  Future<void> syncSummaries(List<SummaryNotification> plan) =>
      _permissions.syncSummaries(plan);

  @override
  Future<ReminderPermissions> permissions() => _permissions.permissions();

  @override
  Future<bool> requestNotificationPermission() =>
      _permissions.requestNotificationPermission();

  @override
  Future<void> requestExactAlarmPermission() =>
      _permissions.requestExactAlarmPermission();

  // ----------------------------------------------------------------- sync

  @override
  Future<void> sync(List<Task> tasks) {
    _queue = _queue.then((_) => _syncNow(tasks)).catchError((Object e) {
      debugPrint('Alarm sync failed: $e');
    });
    return _queue;
  }

  Future<void> _syncNow(List<Task> tasks) async {
    final plan = planNotifications(
      tasks: tasks,
      now: _now(),
      localZoneId: _zoneOf(),
    );
    final desired = {
      for (final n in plan) n.id: _toSettings(n),
      for (final n in _nags(plan)) n.id: _toSettings(n, nag: n.nagIndex),
    };
    final existing = await _gateway.alarms();

    for (final e in existing) {
      final want = desired[e.id];
      if (want != null) {
        if (e.dateTime == want.dateTime) {
          desired.remove(e.id); // already right, leave it alone
        } else if (_isSnoozeOf(e, want)) {
          desired.remove(e.id); // the user snoozed it: keep the later time
        }
        // otherwise the time changed: set() below replaces it
        continue;
      }
      if (await _gateway.isRinging(e.id)) continue; // never cut one off
      if (_isSnoozeKept(e, tasks)) continue;
      await _gateway.stop(e.id);
    }

    for (final settings in desired.values) {
      await _gateway.set(settings);
    }
  }

  /// Repeat rings for each planned reminder: every [_nagMinutes] minutes,
  /// [nagRepeats] times. They disappear on the next sync once the task is
  /// done, because the plan no longer contains it (and see [_isSnoozeKept]).
  List<_Nag> _nags(List<PlannedNotification> plan) {
    final every = _nagMinutes();
    if (every <= 0) return const [];
    return [
      for (final n in plan)
        for (var k = 1; k <= nagRepeats; k++)
          _Nag(n, k, stableNotificationId('nag|${n.id}|$k'), every),
    ];
  }

  /// A snooze keeps the alarm's id and original time in its payload but moves
  /// its ring time later.
  bool _isSnoozeOf(AlarmSettings existing, AlarmSettings wanted) {
    final at = _payload(existing)['at'];
    final wantedAt = _payload(wanted)['at'];
    return at != null &&
        at == wantedAt &&
        existing.dateTime.isAfter(wanted.dateTime);
  }

  /// A snooze made from the ring screen has its own id. Keep it while the
  /// task is still open, drop it once the task is done or gone.
  bool _isSnoozeKept(AlarmSettings a, List<Task> tasks) {
    final p = _payload(a);
    // A repeat ring stays while its task is open and repeating is still on.
    final isNag = p['nag'] != null && _nagMinutes() > 0;
    if (p['snooze'] != true && !isNag) return false;
    final id = p['task'];
    final task = tasks.where((t) => t.id == id).firstOrNull;
    if (task == null) return false;
    if (!task.isRecurring) return !task.isDone;
    final occ = p['occ'];
    return occ is int && !task.handledOccurrences.contains(occ);
  }

  Map<String, dynamic> _payload(AlarmSettings a) {
    try {
      final decoded = jsonDecode(a.payload ?? '');
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }

  AlarmSettings _toSettings(PlannedNotification n, {int? nag}) => AlarmSettings(
    id: n.id,
    dateTime: DateTime.fromMillisecondsSinceEpoch(
      n.fireAt.millisecondsSinceEpoch,
    ),
    assetAudioPath: assetPath,
    loopAudio: true,
    vibrate: true,
    androidFullScreenIntent: true,
    androidAlarmClock: true,
    // Keep ringing if the user swipes the app away.
    androidStopAlarmOnTermination: false,
    warningNotificationOnKill: false,
    androidSnoozeDuration: defaultSnooze,
    volumeSettings: VolumeSettings.fade(
      volume: 0.85,
      fadeDuration: const Duration(seconds: 6),
    ),
    notificationSettings: NotificationSettings(
      title: n.title,
      body: n.body,
      stopButton: 'Stop',
      androidSnoozeButton: 'Snooze 5 min',
      iconColor: const Color(0xFF3F51B5),
    ),
    payload: jsonEncode({
      'task': n.taskId,
      'occ': n.occurrenceMs,
      'rec': n.recurring,
      'at': n.fireAt.millisecondsSinceEpoch,
      'body': n.body,
      'nag': ?nag,
    }),
  );

  // -------------------------------------------------------------- ringing

  @override
  Stream<List<RingingAlarm>> get ringing =>
      _gateway.ringing.map((set) => [for (final a in set) _toRinging(a)]);

  RingingAlarm _toRinging(AlarmSettings a) {
    final p = _payload(a);
    return RingingAlarm(
      id: a.id,
      title: a.notificationSettings.title,
      body: (p['body'] as String?) ?? a.notificationSettings.body,
      taskId: p['task'] as String?,
      occurrenceMs: p['occ'] as int?,
      recurring: p['rec'] == true,
    );
  }

  @override
  Future<void> stopAlarm(int id) async {
    await _gateway.stop(id);
  }

  @override
  Future<void> snoozeAlarm(int id, Duration by) async {
    final current = await _gateway.alarm(id);
    await _gateway.stop(id);
    if (current == null) return;

    final p = _payload(current)..['snooze'] = true;
    final snoozeId = stableNotificationId(
      'snooze|$id|${_now().millisecondsSinceEpoch}',
    );
    await _gateway.set(
      current.copyWith(
        id: snoozeId,
        dateTime: _now().add(by),
        payload: () => jsonEncode(p),
      ),
    );
  }
}

/// A repeat of a planned reminder, later by [index] x [every] minutes.
class _Nag extends PlannedNotification {
  _Nag(PlannedNotification n, this.nagIndex, int id, int every)
    : super(
        id: id,
        taskId: n.taskId,
        title: n.title,
        body: 'Still open: ${n.body}',
        fireAt: n.fireAt.add(Duration(minutes: every * nagIndex)),
        occurrenceMs: n.occurrenceMs,
        recurring: n.recurring,
      );

  final int nagIndex;
}
