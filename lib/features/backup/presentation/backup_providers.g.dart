// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backup_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(safetyCopyStore)
final safetyCopyStoreProvider = SafetyCopyStoreProvider._();

final class SafetyCopyStoreProvider
    extends
        $FunctionalProvider<SafetyCopyStore, SafetyCopyStore, SafetyCopyStore>
    with $Provider<SafetyCopyStore> {
  SafetyCopyStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'safetyCopyStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$safetyCopyStoreHash();

  @$internal
  @override
  $ProviderElement<SafetyCopyStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SafetyCopyStore create(Ref ref) {
    return safetyCopyStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SafetyCopyStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SafetyCopyStore>(value),
    );
  }
}

String _$safetyCopyStoreHash() => r'f0af0e90a4984caa53605bbbdfba0e742b5589c3';

@ProviderFor(backupService)
final backupServiceProvider = BackupServiceProvider._();

final class BackupServiceProvider
    extends $FunctionalProvider<BackupService, BackupService, BackupService>
    with $Provider<BackupService> {
  BackupServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backupServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backupServiceHash();

  @$internal
  @override
  $ProviderElement<BackupService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BackupService create(Ref ref) {
    return backupService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BackupService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BackupService>(value),
    );
  }
}

String _$backupServiceHash() => r'ab736fb4956fda072219254b030a1e9a63c7fef3';

@ProviderFor(backupFileGateway)
final backupFileGatewayProvider = BackupFileGatewayProvider._();

final class BackupFileGatewayProvider
    extends
        $FunctionalProvider<
          BackupFileGateway,
          BackupFileGateway,
          BackupFileGateway
        >
    with $Provider<BackupFileGateway> {
  BackupFileGatewayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backupFileGatewayProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backupFileGatewayHash();

  @$internal
  @override
  $ProviderElement<BackupFileGateway> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  BackupFileGateway create(Ref ref) {
    return backupFileGateway(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BackupFileGateway value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BackupFileGateway>(value),
    );
  }
}

String _$backupFileGatewayHash() => r'123bd5ee38283e13b245568eeadc2592b8f9587d';

@ProviderFor(driveGateway)
final driveGatewayProvider = DriveGatewayProvider._();

final class DriveGatewayProvider
    extends $FunctionalProvider<DriveGateway, DriveGateway, DriveGateway>
    with $Provider<DriveGateway> {
  DriveGatewayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'driveGatewayProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$driveGatewayHash();

  @$internal
  @override
  $ProviderElement<DriveGateway> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DriveGateway create(Ref ref) {
    return driveGateway(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DriveGateway value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DriveGateway>(value),
    );
  }
}

String _$driveGatewayHash() => r'b55ad423f8f330e70448c032e92037c343b7f8a7';

@ProviderFor(driveBackupService)
final driveBackupServiceProvider = DriveBackupServiceProvider._();

final class DriveBackupServiceProvider
    extends
        $FunctionalProvider<
          DriveBackupService,
          DriveBackupService,
          DriveBackupService
        >
    with $Provider<DriveBackupService> {
  DriveBackupServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'driveBackupServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$driveBackupServiceHash();

  @$internal
  @override
  $ProviderElement<DriveBackupService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DriveBackupService create(Ref ref) {
    return driveBackupService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DriveBackupService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DriveBackupService>(value),
    );
  }
}

String _$driveBackupServiceHash() =>
    r'ee81d98bb448459d6578dd6114df657f7bef63e0';

@ProviderFor(autoBackupStore)
final autoBackupStoreProvider = AutoBackupStoreProvider._();

final class AutoBackupStoreProvider
    extends
        $FunctionalProvider<AutoBackupStore, AutoBackupStore, AutoBackupStore>
    with $Provider<AutoBackupStore> {
  AutoBackupStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'autoBackupStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$autoBackupStoreHash();

  @$internal
  @override
  $ProviderElement<AutoBackupStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AutoBackupStore create(Ref ref) {
    return autoBackupStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AutoBackupStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AutoBackupStore>(value),
    );
  }
}

String _$autoBackupStoreHash() => r'e118fdadb7191df52d5e0317ff76aee48e4d745c';

@ProviderFor(autoBackupService)
final autoBackupServiceProvider = AutoBackupServiceProvider._();

final class AutoBackupServiceProvider
    extends
        $FunctionalProvider<
          AutoBackupService,
          AutoBackupService,
          AutoBackupService
        >
    with $Provider<AutoBackupService> {
  AutoBackupServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'autoBackupServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$autoBackupServiceHash();

  @$internal
  @override
  $ProviderElement<AutoBackupService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AutoBackupService create(Ref ref) {
    return autoBackupService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AutoBackupService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AutoBackupService>(value),
    );
  }
}

String _$autoBackupServiceHash() => r'9e86c256d4575a15f5255ec4ad0c18ab3a9e1646';

/// Backs up when the app is closed or sent to the background (if the
/// setting is on). Watched once at the app root.

@ProviderFor(autoBackupRunner)
final autoBackupRunnerProvider = AutoBackupRunnerProvider._();

/// Backs up when the app is closed or sent to the background (if the
/// setting is on). Watched once at the app root.

final class AutoBackupRunnerProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Backs up when the app is closed or sent to the background (if the
  /// setting is on). Watched once at the app root.
  AutoBackupRunnerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'autoBackupRunnerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$autoBackupRunnerHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return autoBackupRunner(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$autoBackupRunnerHash() => r'553e4427d7b0ff31d2497d609057cf0e6650a02f';

@ProviderFor(lastAutoBackup)
final lastAutoBackupProvider = LastAutoBackupProvider._();

final class LastAutoBackupProvider
    extends
        $FunctionalProvider<
          AsyncValue<(DateTime?, String?)>,
          (DateTime?, String?),
          FutureOr<(DateTime?, String?)>
        >
    with
        $FutureModifier<(DateTime?, String?)>,
        $FutureProvider<(DateTime?, String?)> {
  LastAutoBackupProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lastAutoBackupProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lastAutoBackupHash();

  @$internal
  @override
  $FutureProviderElement<(DateTime?, String?)> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<(DateTime?, String?)> create(Ref ref) {
    return lastAutoBackup(ref);
  }
}

String _$lastAutoBackupHash() => r'6d9e241a481ab5b92c93cbe8a6da21b6bc2fe341';
