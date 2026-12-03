// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'planner_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(plannerSettingsStore)
final plannerSettingsStoreProvider = PlannerSettingsStoreProvider._();

final class PlannerSettingsStoreProvider
    extends
        $FunctionalProvider<
          PlannerSettingsStore,
          PlannerSettingsStore,
          PlannerSettingsStore
        >
    with $Provider<PlannerSettingsStore> {
  PlannerSettingsStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'plannerSettingsStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$plannerSettingsStoreHash();

  @$internal
  @override
  $ProviderElement<PlannerSettingsStore> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PlannerSettingsStore create(Ref ref) {
    return plannerSettingsStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlannerSettingsStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlannerSettingsStore>(value),
    );
  }
}

String _$plannerSettingsStoreHash() =>
    r'b97f5a1d5fb22f52f2945d13614d7be4d89bc38c';

@ProviderFor(plannerApi)
final plannerApiProvider = PlannerApiProvider._();

final class PlannerApiProvider
    extends $FunctionalProvider<PlannerApi, PlannerApi, PlannerApi>
    with $Provider<PlannerApi> {
  PlannerApiProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'plannerApiProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$plannerApiHash();

  @$internal
  @override
  $ProviderElement<PlannerApi> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PlannerApi create(Ref ref) {
    return plannerApi(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlannerApi value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlannerApi>(value),
    );
  }
}

String _$plannerApiHash() => r'40493f8b23c43ea655e2bc0f0dcbab29d4439db0';

@ProviderFor(speechInput)
final speechInputProvider = SpeechInputProvider._();

final class SpeechInputProvider
    extends $FunctionalProvider<SpeechInput, SpeechInput, SpeechInput>
    with $Provider<SpeechInput> {
  SpeechInputProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'speechInputProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$speechInputHash();

  @$internal
  @override
  $ProviderElement<SpeechInput> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SpeechInput create(Ref ref) {
    return speechInput(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SpeechInput value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SpeechInput>(value),
    );
  }
}

String _$speechInputHash() => r'61cfd8be5bb5d2d10ecd869d16b0665824b1fc01';

@ProviderFor(PlannerSettingsController)
final plannerSettingsControllerProvider = PlannerSettingsControllerProvider._();

final class PlannerSettingsControllerProvider
    extends $AsyncNotifierProvider<PlannerSettingsController, PlannerSettings> {
  PlannerSettingsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'plannerSettingsControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$plannerSettingsControllerHash();

  @$internal
  @override
  PlannerSettingsController create() => PlannerSettingsController();
}

String _$plannerSettingsControllerHash() =>
    r'cd7675b88f4abf2a6dbeb9ba625e5fa8020c2c17';

abstract class _$PlannerSettingsController
    extends $AsyncNotifier<PlannerSettings> {
  FutureOr<PlannerSettings> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<PlannerSettings>, PlannerSettings>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<PlannerSettings>, PlannerSettings>,
              AsyncValue<PlannerSettings>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// keepAlive: it is only ever read, and an auto-disposed notifier would be
/// gone before [accept] finishes.

@ProviderFor(PlannerConsent)
final plannerConsentProvider = PlannerConsentProvider._();

/// keepAlive: it is only ever read, and an auto-disposed notifier would be
/// gone before [accept] finishes.
final class PlannerConsentProvider
    extends $AsyncNotifierProvider<PlannerConsent, bool> {
  /// keepAlive: it is only ever read, and an auto-disposed notifier would be
  /// gone before [accept] finishes.
  PlannerConsentProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'plannerConsentProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$plannerConsentHash();

  @$internal
  @override
  PlannerConsent create() => PlannerConsent();
}

String _$plannerConsentHash() => r'0247c9ceb169331622b4ea069584dca971067906';

/// keepAlive: it is only ever read, and an auto-disposed notifier would be
/// gone before [accept] finishes.

abstract class _$PlannerConsent extends $AsyncNotifier<bool> {
  FutureOr<bool> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<bool>, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<bool>, bool>,
              AsyncValue<bool>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
