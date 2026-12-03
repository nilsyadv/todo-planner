// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_zone_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Overridden in main() with the detected zone. The default only serves tests.

@ProviderFor(localZone)
final localZoneProvider = LocalZoneProvider._();

/// Overridden in main() with the detected zone. The default only serves tests.

final class LocalZoneProvider
    extends $FunctionalProvider<LocalZone, LocalZone, LocalZone>
    with $Provider<LocalZone> {
  /// Overridden in main() with the detected zone. The default only serves tests.
  LocalZoneProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localZoneProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localZoneHash();

  @$internal
  @override
  $ProviderElement<LocalZone> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LocalZone create(Ref ref) {
    return localZone(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LocalZone value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LocalZone>(value),
    );
  }
}

String _$localZoneHash() => r'38b17da42dc10fb21dabe3916a58ba636909faa8';
