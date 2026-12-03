// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'fullscreen.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Keeps the app fullscreen: Android can bring the status and navigation bars
/// back (after a system dialog, say), so hide them again whenever the app
/// returns to the front.

@ProviderFor(fullscreen)
final fullscreenProvider = FullscreenProvider._();

/// Keeps the app fullscreen: Android can bring the status and navigation bars
/// back (after a system dialog, say), so hide them again whenever the app
/// returns to the front.

final class FullscreenProvider extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Keeps the app fullscreen: Android can bring the status and navigation bars
  /// back (after a system dialog, say), so hide them again whenever the app
  /// returns to the front.
  FullscreenProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'fullscreenProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$fullscreenHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return fullscreen(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$fullscreenHash() => r'2390dc419f213aad0c01d499f3b342b9004c0a13';
