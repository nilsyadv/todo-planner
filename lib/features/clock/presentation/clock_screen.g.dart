// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'clock_screen.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Next few timed events, recomputed when tasks change.

@ProviderFor(upcoming)
final upcomingProvider = UpcomingProvider._();

/// Next few timed events, recomputed when tasks change.

final class UpcomingProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DayEntry>>,
          List<DayEntry>,
          FutureOr<List<DayEntry>>
        >
    with $FutureModifier<List<DayEntry>>, $FutureProvider<List<DayEntry>> {
  /// Next few timed events, recomputed when tasks change.
  UpcomingProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'upcomingProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$upcomingHash();

  @$internal
  @override
  $FutureProviderElement<List<DayEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<DayEntry>> create(Ref ref) {
    return upcoming(ref);
  }
}

String _$upcomingHash() => r'833487990a9772e0f56364a26929e552d89c5162';

@ProviderFor(focusSongStore)
final focusSongStoreProvider = FocusSongStoreProvider._();

final class FocusSongStoreProvider
    extends $FunctionalProvider<FocusSongStore, FocusSongStore, FocusSongStore>
    with $Provider<FocusSongStore> {
  FocusSongStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'focusSongStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$focusSongStoreHash();

  @$internal
  @override
  $ProviderElement<FocusSongStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FocusSongStore create(Ref ref) {
    return focusSongStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FocusSongStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FocusSongStore>(value),
    );
  }
}

String _$focusSongStoreHash() => r'318cd8c4418bf711bffe9b88d638388e48c8f5de';

@ProviderFor(focusAudio)
final focusAudioProvider = FocusAudioProvider._();

final class FocusAudioProvider
    extends $FunctionalProvider<FocusAudio, FocusAudio, FocusAudio>
    with $Provider<FocusAudio> {
  FocusAudioProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'focusAudioProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$focusAudioHash();

  @$internal
  @override
  $ProviderElement<FocusAudio> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FocusAudio create(Ref ref) {
    return focusAudio(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FocusAudio value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FocusAudio>(value),
    );
  }
}

String _$focusAudioHash() => r'5134066a1b7d3c54e039937ea9b3f4e2fc235a16';
