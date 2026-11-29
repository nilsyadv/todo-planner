// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(accountStore)
final accountStoreProvider = AccountStoreProvider._();

final class AccountStoreProvider
    extends $FunctionalProvider<AccountStore, AccountStore, AccountStore>
    with $Provider<AccountStore> {
  AccountStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountStoreHash();

  @$internal
  @override
  $ProviderElement<AccountStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AccountStore create(Ref ref) {
    return accountStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountStore>(value),
    );
  }
}

String _$accountStoreHash() => r'4c43ae4b2d0e64d5d0bd76d41564406feb44d862';

@ProviderFor(emailCredentialStore)
final emailCredentialStoreProvider = EmailCredentialStoreProvider._();

final class EmailCredentialStoreProvider
    extends
        $FunctionalProvider<
          EmailCredentialStore,
          EmailCredentialStore,
          EmailCredentialStore
        >
    with $Provider<EmailCredentialStore> {
  EmailCredentialStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'emailCredentialStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$emailCredentialStoreHash();

  @$internal
  @override
  $ProviderElement<EmailCredentialStore> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EmailCredentialStore create(Ref ref) {
    return emailCredentialStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EmailCredentialStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EmailCredentialStore>(value),
    );
  }
}

String _$emailCredentialStoreHash() =>
    r'f0dbe63d6c43479df3fe2780a90cd0e0a7e39bb9';

@ProviderFor(passwordResetMailer)
final passwordResetMailerProvider = PasswordResetMailerProvider._();

final class PasswordResetMailerProvider
    extends
        $FunctionalProvider<
          PasswordResetMailer,
          PasswordResetMailer,
          PasswordResetMailer
        >
    with $Provider<PasswordResetMailer> {
  PasswordResetMailerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'passwordResetMailerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$passwordResetMailerHash();

  @$internal
  @override
  $ProviderElement<PasswordResetMailer> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PasswordResetMailer create(Ref ref) {
    return passwordResetMailer(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PasswordResetMailer value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PasswordResetMailer>(value),
    );
  }
}

String _$passwordResetMailerHash() =>
    r'c7083d8bac51074e131eb60a3afc11c196372d3e';

@ProviderFor(emailAuthService)
final emailAuthServiceProvider = EmailAuthServiceProvider._();

final class EmailAuthServiceProvider
    extends
        $FunctionalProvider<
          EmailAuthService,
          EmailAuthService,
          EmailAuthService
        >
    with $Provider<EmailAuthService> {
  EmailAuthServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'emailAuthServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$emailAuthServiceHash();

  @$internal
  @override
  $ProviderElement<EmailAuthService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  EmailAuthService create(Ref ref) {
    return emailAuthService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EmailAuthService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EmailAuthService>(value),
    );
  }
}

String _$emailAuthServiceHash() => r'4831534ebfdc9cf568e67120cf6e47feaa024e93';

@ProviderFor(authGateway)
final authGatewayProvider = AuthGatewayProvider._();

final class AuthGatewayProvider
    extends $FunctionalProvider<AuthGateway, AuthGateway, AuthGateway>
    with $Provider<AuthGateway> {
  AuthGatewayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authGatewayProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authGatewayHash();

  @$internal
  @override
  $ProviderElement<AuthGateway> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AuthGateway create(Ref ref) {
    return authGateway(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AuthGateway value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AuthGateway>(value),
    );
  }
}

String _$authGatewayHash() => r'3564a345965c91b75e092dd55f849372794813e7';

/// The signed-in account (null = signed out). Loading while the saved account
/// is read at start.

@ProviderFor(AuthController)
final authControllerProvider = AuthControllerProvider._();

/// The signed-in account (null = signed out). Loading while the saved account
/// is read at start.
final class AuthControllerProvider
    extends $AsyncNotifierProvider<AuthController, Account?> {
  /// The signed-in account (null = signed out). Loading while the saved account
  /// is read at start.
  AuthControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authControllerHash();

  @$internal
  @override
  AuthController create() => AuthController();
}

String _$authControllerHash() => r'095d50fef48c88530fb6c0c25d7ad24e98c0537b';

/// The signed-in account (null = signed out). Loading while the saved account
/// is read at start.

abstract class _$AuthController extends $AsyncNotifier<Account?> {
  FutureOr<Account?> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<Account?>, Account?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<Account?>, Account?>,
              AsyncValue<Account?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
