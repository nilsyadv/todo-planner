import 'package:alarm/alarm.dart';

/// The `alarm` plugin as the app uses it. A seam so the scheduling logic can
/// be tested without a phone.
abstract interface class AlarmGateway {
  Future<void> init();

  /// Every alarm that is scheduled (not yet rung).
  Future<List<AlarmSettings>> alarms();

  Future<AlarmSettings?> alarm(int id);

  /// Replaces an existing alarm with the same id.
  Future<bool> set(AlarmSettings settings);

  Future<bool> stop(int id);
  Future<bool> isRinging(int id);

  /// Alarms ringing now. Replays the current state to new listeners, so an
  /// alarm that woke the app is seen too.
  Stream<Set<AlarmSettings>> get ringing;
}

class PackageAlarmGateway implements AlarmGateway {
  @override
  Future<void> init() => Alarm.init();

  @override
  Future<List<AlarmSettings>> alarms() => Alarm.getAlarms();

  @override
  Future<AlarmSettings?> alarm(int id) => Alarm.getAlarm(id);

  @override
  Future<bool> set(AlarmSettings settings) =>
      Alarm.set(alarmSettings: settings);

  @override
  Future<bool> stop(int id) => Alarm.stop(id);

  @override
  Future<bool> isRinging(int id) => Alarm.isRinging(id);

  @override
  Stream<Set<AlarmSettings>> get ringing =>
      Alarm.ringing.map((set) => set.alarms.toSet());
}
