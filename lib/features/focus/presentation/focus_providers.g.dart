// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'focus_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(focusRepository)
final focusRepositoryProvider = FocusRepositoryProvider._();

final class FocusRepositoryProvider
    extends
        $FunctionalProvider<FocusRepository, FocusRepository, FocusRepository>
    with $Provider<FocusRepository> {
  FocusRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'focusRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$focusRepositoryHash();

  @$internal
  @override
  $ProviderElement<FocusRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FocusRepository create(rp.Ref ref) {
    return focusRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FocusRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FocusRepository>(value),
    );
  }
}

String _$focusRepositoryHash() => r'f56a41ebc6e908fa5328f24bee3a17bba0af9ff3';

/// task id -> total focus seconds.

@ProviderFor(focusSecondsByTask)
final focusSecondsByTaskProvider = FocusSecondsByTaskProvider._();

/// task id -> total focus seconds.

final class FocusSecondsByTaskProvider
    extends
        $FunctionalProvider<
          rp.AsyncValue<Map<String, int>>,
          Map<String, int>,
          Stream<Map<String, int>>
        >
    with $FutureModifier<Map<String, int>>, $StreamProvider<Map<String, int>> {
  /// task id -> total focus seconds.
  FocusSecondsByTaskProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'focusSecondsByTaskProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$focusSecondsByTaskHash();

  @$internal
  @override
  $StreamProviderElement<Map<String, int>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Map<String, int>> create(rp.Ref ref) {
    return focusSecondsByTask(ref);
  }
}

String _$focusSecondsByTaskHash() =>
    r'aa5dcab137f5bdacba5e758c81389dfecf6b352a';
