import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/account_store.dart';
import '../../settings/presentation/settings_providers.dart';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/email_auth.dart';
import '../data/saved_login.dart';
import '../data/password_reset_mailer.dart';
import '../data/auth_gateway.dart';
import '../domain/account.dart';
import '../../../core/tenancy/tenant_providers.dart';
import '../../backup/presentation/backup_providers.dart';

part 'auth_providers.g.dart';

@Riverpod(keepAlive: true)
AccountStore accountStore(Ref ref) => PrefsAccountStore();

@Riverpod(keepAlive: true)
EmailCredentialStore emailCredentialStore(Ref ref) =>
    SecureEmailCredentialStore();

@Riverpod(keepAlive: true)
PasswordResetMailer passwordResetMailer(Ref ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  // Direct sending when the build carries a mail key; otherwise the proxy.
  final direct = DirectResendMailer(client);
  return direct.isConfigured ? direct : HttpPasswordResetMailer(client);
}

@Riverpod(keepAlive: true)
EmailAuthService emailAuthService(Ref ref) =>
    EmailAuthService(ref.watch(emailCredentialStoreProvider));

@Riverpod(keepAlive: true)
AuthGateway authGateway(Ref ref) => SocialAuthGateway();

/// The signed-in account (null = signed out). Loading while the saved account
/// is read at start.
@Riverpod(keepAlive: true)
class AuthController extends _$AuthController {
  @override
  Future<Account?> build() async {
    final saved = await ref.watch(accountStoreProvider).load();
    // A guest trial lasts for one run: the next start shows the login page.
    if (saved?.provider == AuthProvider.local) {
      await ref.read(accountStoreProvider).save(null);
      return null;
    }
    return saved;
  }

  /// Throws [AuthException] with a readable message.
  ///
  /// Someone this device has never seen is not logged straight in: they get
  /// the sign-up step first ([SignInOutcome.needsSignup], the account waits
  /// in [pendingSignupProvider]). Someone who signed in before, or the same
  /// person who had an email account here, goes straight in.
  Future<SignInOutcome> signIn(AuthProvider provider) async {
    final account = await ref.read(authGatewayProvider).signIn(provider);
    final registry = ref.read(tenantRegistryProvider);
    final key = account.tenantKey;
    if (!registry.isKnown(key)) {
      // The same address used an email account on this device before.
      registry.adopt(
        key,
        fromKey: Account(
          provider: AuthProvider.email,
          email: account.email,
          name: '',
        ).tenantKey,
      );
    }
    if (!registry.isKnown(key)) {
      ref.read(pendingSignupProvider.notifier).set(account);
      return SignInOutcome.needsSignup;
    }
    await _remember(account);
    state = AsyncData(account);
    return SignInOutcome.signedIn;
  }

  /// The sign-up step: creates the account on this device and signs in.
  Future<void> completeSignup({String? name}) async {
    final pending = ref.read(pendingSignupProvider);
    if (pending == null) return;
    final trimmed = name?.trim() ?? '';
    final account = trimmed.isEmpty ? pending : pending.copyWith(name: trimmed);
    ref.read(tenantRegistryProvider).resolve(account.tenantKey);
    ref.read(pendingSignupProvider.notifier).set(null);
    await _remember(account);
    state = AsyncData(account);
  }

  Future<void> _remember(Account account) async {
    final store = ref.read(accountStoreProvider);
    await store.save(account);
    await store.saveLast(account);
  }

  /// Quick login for the person who signed out last: the phone's fingerprint,
  /// face or screen lock instead of the Google screens. False when the
  /// unlock was cancelled or failed.
  Future<bool> quickLogin() async {
    final last = await ref.read(accountStoreProvider).loadLast();
    if (last == null) return false;
    final ok = await ref
        .read(deviceLockProvider)
        .unlock('Unlock to open TODO Planner');
    if (!ok) return false;
    await ref.read(accountStoreProvider).save(last);
    state = AsyncData(last);
    return true;
  }

  /// "Not you?": forgets the remembered person.
  Future<void> forgetLast() async {
    await ref.read(accountStoreProvider).saveLast(null);
  }

  /// "Use a different account" on the sign-up step.
  Future<void> cancelSignup() async {
    final pending = ref.read(pendingSignupProvider);
    ref.read(pendingSignupProvider.notifier).set(null);
    if (pending != null) {
      try {
        await ref.read(authGatewayProvider).signOut(pending.provider);
      } catch (_) {}
    }
  }

  /// Creates an email account on this device and signs in.
  Future<void> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    final account = await ref
        .read(emailAuthServiceProvider)
        .signUp(name: name, email: email, password: password);
    await ref.read(accountStoreProvider).save(account);
    state = AsyncData(account);
  }

  Future<void> logInWithEmail({
    required String email,
    required String password,
  }) async {
    final account = await ref
        .read(emailAuthServiceProvider)
        .logIn(email: email, password: password);
    await ref.read(accountStoreProvider).save(account);
    state = AsyncData(account);
  }

  /// "Forgot password?": makes a temporary password and emails it. The
  /// answer is the same whether or not the address has an account, so the
  /// screen never reveals which addresses are registered.
  Future<ResetOutcome> requestPasswordReset(String email) async {
    final service = ref.read(emailAuthServiceProvider);
    final String? temp;
    try {
      temp = await service.startReset(email);
    } on AuthException catch (e) {
      return ResetOutcome(ResetStatus.failed, message: e.message);
    }
    if (temp == null) return const ResetOutcome(ResetStatus.sent);

    final result = await ref
        .read(passwordResetMailerProvider)
        .send(
          email: EmailAuthService.normalizeEmail(email),
          tempPassword: temp,
          validMinutes: 30,
        );
    switch (result.outcome) {
      case MailOutcome.sent:
        return const ResetOutcome(ResetStatus.sent);
      case MailOutcome.notConfigured:
        // A debug build has no mail service: show the password so the whole
        // reset can still be tried. A release build never shows it.
        return kDebugMode
            ? ResetOutcome(ResetStatus.debugShown, debugPassword: temp)
            : const ResetOutcome(ResetStatus.notConfigured);
      case MailOutcome.failed:
        return ResetOutcome(ResetStatus.failed, message: result.message);
    }
  }

  /// After a temporary-password login: the new password.
  Future<void> setNewPassword(String newPassword) async {
    final current = state.value;
    if (current == null) return;
    await ref
        .read(emailAuthServiceProvider)
        .setPassword(current.email, newPassword);
    final next = current.copyWith(needsPasswordReset: false);
    await _keepSavedLoginInStep(current.email, newPassword);
    await ref.read(accountStoreProvider).save(next);
    state = AsyncData(next);
  }

  /// Settings > Change password.
  Future<void> changePassword({
    required String current,
    required String newPassword,
  }) async {
    final account = state.value;
    if (account == null) return;
    await ref
        .read(emailAuthServiceProvider)
        .changePassword(
          account.email,
          current: current,
          newPassword: newPassword,
        );
    await _keepSavedLoginInStep(account.email, newPassword);
  }

  /// A login saved on this device must follow a password change.
  Future<void> _keepSavedLoginInStep(String email, String password) async {
    try {
      await ref
          .read(savedLoginStoreProvider)
          .updatePasswordFor(EmailAuthService.normalizeEmail(email), password);
    } catch (_) {}
  }

  /// Try the app without an account. Not remembered: the next start shows
  /// the login page again. Tasks stay on the device.
  void continueAsGuest() {
    state = const AsyncData(
      Account(provider: AuthProvider.local, email: '', name: 'Guest'),
    );
  }

  /// The user edits their own profile (name, birthday, gender).
  Future<void> updateProfile({
    String? name,
    DateTime? birthday,
    bool clearBirthday = false,
    String? gender,
    bool clearGender = false,
    String? photoPath,
    bool clearPhoto = false,
  }) async {
    final current = state.value;
    if (current == null) return;
    final next = current.copyWith(
      name: name,
      birthday: birthday,
      clearBirthday: clearBirthday,
      gender: gender,
      clearGender: clearGender,
      photoPath: photoPath,
      clearPhoto: clearPhoto,
    );
    await ref.read(accountStoreProvider).save(next);
    state = AsyncData(next);
  }

  /// Backs up first (when there is a cloud account), then signs out.
  /// [onStep] tells the screen what is happening, so a wait is never blank.
  Future<void> signOut({void Function(String step)? onStep}) async {
    final current = state.value;
    if (current != null && current.provider != AuthProvider.local) {
      if ((ref.read(appSettingsControllerProvider).value?.autoBackup ?? true) &&
          current.provider == AuthProvider.google) {
        try {
          await ref
              .read(autoBackupServiceProvider)
              .backupNow(force: true, timeout: const Duration(seconds: 20));
        } catch (_) {
          // A failed backup must never trap someone in the app.
        }
      }
      onStep?.call('Signing out…');
      await ref.read(authGatewayProvider).signOut(current.provider);
    }
    await ref.read(accountStoreProvider).save(null);
    state = const AsyncData(null);
  }
}

/// Who signed in last on this device (offered for a quick unlock at login).
@Riverpod(keepAlive: true)
Future<Account?> lastAccount(Ref ref) async {
  ref.watch(authControllerProvider); // refresh after every sign in / out
  final last = await ref.read(accountStoreProvider).loadLast();
  if (last == null || last.provider != AuthProvider.google) return null;
  return last;
}

enum SignInOutcome { signedIn, needsSignup }

/// A first sign-in waiting for the person to create their account.
@Riverpod(keepAlive: true)
class PendingSignup extends _$PendingSignup {
  @override
  Account? build() => null;

  void set(Account? account) => state = account;
}

enum ResetStatus { sent, notConfigured, debugShown, failed }

class ResetOutcome {
  const ResetOutcome(this.status, {this.message, this.debugPassword});

  final ResetStatus status;
  final String? message;

  /// Only set in debug builds without a mail service.
  final String? debugPassword;
}
