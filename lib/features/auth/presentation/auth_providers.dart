import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/account_store.dart';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/email_auth.dart';
import '../data/saved_login.dart';
import '../data/password_reset_mailer.dart';
import '../data/auth_gateway.dart';
import '../domain/account.dart';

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
  Future<void> signIn(AuthProvider provider) async {
    final account = await ref.read(authGatewayProvider).signIn(provider);
    await ref.read(accountStoreProvider).save(account);
    state = AsyncData(account);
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

  Future<void> signOut() async {
    final current = state.value;
    if (current != null && current.provider != AuthProvider.local) {
      await ref.read(authGatewayProvider).signOut(current.provider);
    }
    await ref.read(accountStoreProvider).save(null);
    state = const AsyncData(null);
  }
}

enum ResetStatus { sent, notConfigured, debugShown, failed }

class ResetOutcome {
  const ResetOutcome(this.status, {this.message, this.debugPassword});

  final ResetStatus status;
  final String? message;

  /// Only set in debug builds without a mail service.
  final String? debugPassword;
}
