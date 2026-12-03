// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tenant_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// `main()` replaces this with the registry loaded from disk.

@ProviderFor(tenantRegistry)
final tenantRegistryProvider = TenantRegistryProvider._();

/// `main()` replaces this with the registry loaded from disk.

final class TenantRegistryProvider
    extends $FunctionalProvider<TenantRegistry, TenantRegistry, TenantRegistry>
    with $Provider<TenantRegistry> {
  /// `main()` replaces this with the registry loaded from disk.
  TenantRegistryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tenantRegistryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tenantRegistryHash();

  @$internal
  @override
  $ProviderElement<TenantRegistry> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TenantRegistry create(Ref ref) {
    return tenantRegistry(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TenantRegistry value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TenantRegistry>(value),
    );
  }
}

String _$tenantRegistryHash() => r'63ff2ea69139cac84fe5e8d7c3085ba1d8cd92da';

/// The user whose data is on screen, or null while nobody is signed in.

@ProviderFor(currentTenant)
final currentTenantProvider = CurrentTenantProvider._();

/// The user whose data is on screen, or null while nobody is signed in.

final class CurrentTenantProvider
    extends $FunctionalProvider<Tenant?, Tenant?, Tenant?>
    with $Provider<Tenant?> {
  /// The user whose data is on screen, or null while nobody is signed in.
  CurrentTenantProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentTenantProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentTenantHash();

  @$internal
  @override
  $ProviderElement<Tenant?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Tenant? create(Ref ref) {
    return currentTenant(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Tenant? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Tenant?>(value),
    );
  }
}

String _$currentTenantHash() => r'608599ef4fcc6cf72b729a7f05e14007dde3467c';
