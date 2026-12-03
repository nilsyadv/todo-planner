// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(alarmGateway)
final alarmGatewayProvider = AlarmGatewayProvider._();

final class AlarmGatewayProvider
    extends $FunctionalProvider<AlarmGateway, AlarmGateway, AlarmGateway>
    with $Provider<AlarmGateway> {
  AlarmGatewayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'alarmGatewayProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$alarmGatewayHash();

  @$internal
  @override
  $ProviderElement<AlarmGateway> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AlarmGateway create(Ref ref) {
    return alarmGateway(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AlarmGateway value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AlarmGateway>(value),
    );
  }
}

String _$alarmGatewayHash() => r'd7892019cea727bb207f2f40443a84af31f9a1af';

/// Reminders ring (alarm) or notify, by the user's setting. See
/// [ModeSwitchingReminderScheduler].

@ProviderFor(reminderScheduler)
final reminderSchedulerProvider = ReminderSchedulerProvider._();

/// Reminders ring (alarm) or notify, by the user's setting. See
/// [ModeSwitchingReminderScheduler].

final class ReminderSchedulerProvider
    extends
        $FunctionalProvider<
          ReminderScheduler,
          ReminderScheduler,
          ReminderScheduler
        >
    with $Provider<ReminderScheduler> {
  /// Reminders ring (alarm) or notify, by the user's setting. See
  /// [ModeSwitchingReminderScheduler].
  ReminderSchedulerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reminderSchedulerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reminderSchedulerHash();

  @$internal
  @override
  $ProviderElement<ReminderScheduler> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ReminderScheduler create(Ref ref) {
    return reminderScheduler(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReminderScheduler value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReminderScheduler>(value),
    );
  }
}

String _$reminderSchedulerHash() => r'2df94e582d3a1cb54ce8a10fc466de4e464809b7';

/// Alarms ringing right now.

@ProviderFor(ringingAlarms)
final ringingAlarmsProvider = RingingAlarmsProvider._();

/// Alarms ringing right now.

final class RingingAlarmsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<RingingAlarm>>,
          List<RingingAlarm>,
          Stream<List<RingingAlarm>>
        >
    with
        $FutureModifier<List<RingingAlarm>>,
        $StreamProvider<List<RingingAlarm>> {
  /// Alarms ringing right now.
  RingingAlarmsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ringingAlarmsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ringingAlarmsHash();

  @$internal
  @override
  $StreamProviderElement<List<RingingAlarm>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<RingingAlarm>> create(Ref ref) {
    return ringingAlarms(ref);
  }
}

String _$ringingAlarmsHash() => r'8b1cd3bd7f59ba0d352054d9efbbb7e9ce3a7eb6';

@ProviderFor(reminderPermissions)
final reminderPermissionsProvider = ReminderPermissionsProvider._();

final class ReminderPermissionsProvider
    extends
        $FunctionalProvider<
          AsyncValue<ReminderPermissions>,
          ReminderPermissions,
          FutureOr<ReminderPermissions>
        >
    with
        $FutureModifier<ReminderPermissions>,
        $FutureProvider<ReminderPermissions> {
  ReminderPermissionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reminderPermissionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reminderPermissionsHash();

  @$internal
  @override
  $FutureProviderElement<ReminderPermissions> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ReminderPermissions> create(Ref ref) {
    return reminderPermissions(ref);
  }
}

String _$reminderPermissionsHash() =>
    r'83122570e39d45146d59aa94722e78e65c68b9d9';

/// Keeps scheduled notifications in line with the tasks. Watched once at the
/// app root.
///
/// Rebuilds the plan when: any task changes, the app starts, and the app is
/// resumed (covers zone changes and permission changes made in system
/// settings). Reboots and app updates are handled natively by the plugin's
/// boot receiver.

@ProviderFor(reminderSync)
final reminderSyncProvider = ReminderSyncProvider._();

/// Keeps scheduled notifications in line with the tasks. Watched once at the
/// app root.
///
/// Rebuilds the plan when: any task changes, the app starts, and the app is
/// resumed (covers zone changes and permission changes made in system
/// settings). Reboots and app updates are handled natively by the plugin's
/// boot receiver.

final class ReminderSyncProvider
    extends $FunctionalProvider<AsyncValue<void>, void, FutureOr<void>>
    with $FutureModifier<void>, $FutureProvider<void> {
  /// Keeps scheduled notifications in line with the tasks. Watched once at the
  /// app root.
  ///
  /// Rebuilds the plan when: any task changes, the app starts, and the app is
  /// resumed (covers zone changes and permission changes made in system
  /// settings). Reboots and app updates are handled natively by the plugin's
  /// boot receiver.
  ReminderSyncProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reminderSyncProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reminderSyncHash();

  @$internal
  @override
  $FutureProviderElement<void> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<void> create(Ref ref) {
    return reminderSync(ref);
  }
}

String _$reminderSyncHash() => r'73ced1a1c0d5c4c428fe2b231e65381d8438e608';
