// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settings_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(appSettingsStore)
final appSettingsStoreProvider = AppSettingsStoreProvider._();

final class AppSettingsStoreProvider
    extends
        $FunctionalProvider<
          AppSettingsStore,
          AppSettingsStore,
          AppSettingsStore
        >
    with $Provider<AppSettingsStore> {
  AppSettingsStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appSettingsStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appSettingsStoreHash();

  @$internal
  @override
  $ProviderElement<AppSettingsStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppSettingsStore create(rp.Ref ref) {
    return appSettingsStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppSettingsStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppSettingsStore>(value),
    );
  }
}

String _$appSettingsStoreHash() => r'b1e47e87b9afd7b91bf9c354af5f0bed6b7392e1';

@ProviderFor(appIconGateway)
final appIconGatewayProvider = AppIconGatewayProvider._();

final class AppIconGatewayProvider
    extends $FunctionalProvider<AppIconGateway, AppIconGateway, AppIconGateway>
    with $Provider<AppIconGateway> {
  AppIconGatewayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appIconGatewayProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appIconGatewayHash();

  @$internal
  @override
  $ProviderElement<AppIconGateway> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppIconGateway create(rp.Ref ref) {
    return appIconGateway(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppIconGateway value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppIconGateway>(value),
    );
  }
}

String _$appIconGatewayHash() => r'6ebe2185916930e06142f237099b3e636430d93f';

@ProviderFor(userMedia)
final userMediaProvider = UserMediaProvider._();

final class UserMediaProvider
    extends
        $FunctionalProvider<
          UserMediaGateway,
          UserMediaGateway,
          UserMediaGateway
        >
    with $Provider<UserMediaGateway> {
  UserMediaProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'userMediaProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$userMediaHash();

  @$internal
  @override
  $ProviderElement<UserMediaGateway> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  UserMediaGateway create(rp.Ref ref) {
    return userMedia(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(UserMediaGateway value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<UserMediaGateway>(value),
    );
  }
}

String _$userMediaHash() => r'00b5848a23c136072567fbb815479fa799ee91d8';

@ProviderFor(AppSettingsController)
final appSettingsControllerProvider = AppSettingsControllerProvider._();

final class AppSettingsControllerProvider
    extends $AsyncNotifierProvider<AppSettingsController, AppSettings> {
  AppSettingsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appSettingsControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appSettingsControllerHash();

  @$internal
  @override
  AppSettingsController create() => AppSettingsController();
}

String _$appSettingsControllerHash() =>
    r'31ca3d2e4577c3a1a1231a032119509fcbcc1051';

abstract class _$AppSettingsController extends $AsyncNotifier<AppSettings> {
  FutureOr<AppSettings> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<rp.AsyncValue<AppSettings>, AppSettings>;
    final element =
        ref.element
            as $ClassProviderElement<
              rp.AnyNotifier<rp.AsyncValue<AppSettings>, AppSettings>,
              rp.AsyncValue<AppSettings>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
