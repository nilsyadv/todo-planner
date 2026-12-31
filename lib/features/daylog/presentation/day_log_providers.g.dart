// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'day_log_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(dayLogRepository)
final dayLogRepositoryProvider = DayLogRepositoryProvider._();

final class DayLogRepositoryProvider
    extends
        $FunctionalProvider<
          DayLogRepository,
          DayLogRepository,
          DayLogRepository
        >
    with $Provider<DayLogRepository> {
  DayLogRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dayLogRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dayLogRepositoryHash();

  @$internal
  @override
  $ProviderElement<DayLogRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DayLogRepository create(Ref ref) {
    return dayLogRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DayLogRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DayLogRepository>(value),
    );
  }
}

String _$dayLogRepositoryHash() => r'29976a6128963d8bb937a2c1ac6d2e299b0d19e8';

/// Today's log (water, wake-up, bedtime).

@ProviderFor(todayLog)
final todayLogProvider = TodayLogProvider._();

/// Today's log (water, wake-up, bedtime).

final class TodayLogProvider
    extends $FunctionalProvider<AsyncValue<DayLog>, DayLog, Stream<DayLog>>
    with $FutureModifier<DayLog>, $StreamProvider<DayLog> {
  /// Today's log (water, wake-up, bedtime).
  TodayLogProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'todayLogProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$todayLogHash();

  @$internal
  @override
  $StreamProviderElement<DayLog> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<DayLog> create(Ref ref) {
    return todayLog(ref);
  }
}

String _$todayLogHash() => r'6b7ab203e255387575d1a3004b122f2f9af30434';

/// The last 7 days' logs (today included), by yyyy-MM-dd: sleep and mood
/// history on Home.

@ProviderFor(weekLogs)
final weekLogsProvider = WeekLogsProvider._();

/// The last 7 days' logs (today included), by yyyy-MM-dd: sleep and mood
/// history on Home.

final class WeekLogsProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, DayLog>>,
          Map<String, DayLog>,
          Stream<Map<String, DayLog>>
        >
    with
        $FutureModifier<Map<String, DayLog>>,
        $StreamProvider<Map<String, DayLog>> {
  /// The last 7 days' logs (today included), by yyyy-MM-dd: sleep and mood
  /// history on Home.
  WeekLogsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'weekLogsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$weekLogsHash();

  @$internal
  @override
  $StreamProviderElement<Map<String, DayLog>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Map<String, DayLog>> create(Ref ref) {
    return weekLogs(ref);
  }
}

String _$weekLogsHash() => r'1ec1b15e5787c0e2f97c6d091373d0aeda1d9157';
