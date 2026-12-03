// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'calendar_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(CalendarController)
final calendarControllerProvider = CalendarControllerProvider._();

final class CalendarControllerProvider
    extends $NotifierProvider<CalendarController, CalendarState> {
  CalendarControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'calendarControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$calendarControllerHash();

  @$internal
  @override
  CalendarController create() => CalendarController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CalendarState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CalendarState>(value),
    );
  }
}

String _$calendarControllerHash() =>
    r'8effaa6b84b5fe2efa48e932b457b8d39828dcab';

abstract class _$CalendarController extends $Notifier<CalendarState> {
  CalendarState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CalendarState, CalendarState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CalendarState, CalendarState>,
              CalendarState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Entries whose local day is in [start, end). Both must be date-only so the
/// family key is stable.

@ProviderFor(entriesForRange)
final entriesForRangeProvider = EntriesForRangeFamily._();

/// Entries whose local day is in [start, end). Both must be date-only so the
/// family key is stable.

final class EntriesForRangeProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DayEntry>>,
          List<DayEntry>,
          FutureOr<List<DayEntry>>
        >
    with $FutureModifier<List<DayEntry>>, $FutureProvider<List<DayEntry>> {
  /// Entries whose local day is in [start, end). Both must be date-only so the
  /// family key is stable.
  EntriesForRangeProvider._({
    required EntriesForRangeFamily super.from,
    required (DateTime, DateTime) super.argument,
  }) : super(
         retry: null,
         name: r'entriesForRangeProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$entriesForRangeHash();

  @override
  String toString() {
    return r'entriesForRangeProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<List<DayEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<DayEntry>> create(Ref ref) {
    final argument = this.argument as (DateTime, DateTime);
    return entriesForRange(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is EntriesForRangeProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$entriesForRangeHash() => r'8182960006931769f8698130dea2236877b15f91';

/// Entries whose local day is in [start, end). Both must be date-only so the
/// family key is stable.

final class EntriesForRangeFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<List<DayEntry>>,
          (DateTime, DateTime)
        > {
  EntriesForRangeFamily._()
    : super(
        retry: null,
        name: r'entriesForRangeProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Entries whose local day is in [start, end). Both must be date-only so the
  /// family key is stable.

  EntriesForRangeProvider call(DateTime start, DateTime end) =>
      EntriesForRangeProvider._(argument: (start, end), from: this);

  @override
  String toString() => r'entriesForRangeProvider';
}

@ProviderFor(progress)
final progressProvider = ProgressProvider._();

final class ProgressProvider
    extends
        $FunctionalProvider<
          AsyncValue<ProgressStats>,
          ProgressStats,
          FutureOr<ProgressStats>
        >
    with $FutureModifier<ProgressStats>, $FutureProvider<ProgressStats> {
  ProgressProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'progressProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$progressHash();

  @$internal
  @override
  $FutureProviderElement<ProgressStats> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ProgressStats> create(Ref ref) {
    return progress(ref);
  }
}

String _$progressHash() => r'07ef08a0fe402cf4c2b9e0fab371c2f6233efbf6';
