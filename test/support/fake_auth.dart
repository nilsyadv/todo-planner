import 'package:planner/features/auth/data/account_store.dart';
import 'package:planner/features/auth/data/auth_gateway.dart';
import 'package:planner/features/auth/data/email_auth.dart';
import 'package:planner/features/auth/data/password_reset_mailer.dart';
import 'package:planner/features/auth/data/saved_login.dart';
import 'package:planner/features/auth/domain/account.dart';

const testAccount = Account(
  provider: AuthProvider.google,
  email: 'olivia@example.com',
  name: 'Olivia Mitchell',
);

class MemoryAccountStore implements AccountStore {
  MemoryAccountStore([this.account]);

  Account? account;

  @override
  Future<Account?> load() async => account;

  @override
  Future<void> save(Account? a) async => account = a;

  Account? last;

  @override
  Future<Account?> loadLast() async => last;

  @override
  Future<void> saveLast(Account? a) async => last = a;
}

class FakeAuthGateway implements AuthGateway {
  FakeAuthGateway({this.configured = true});

  bool configured;
  Account? next = testAccount;
  AuthException? error;
  final signedOut = <AuthProvider>[];

  @override
  bool isConfigured(AuthProvider p) => configured;

  @override
  Future<Account> signIn(AuthProvider p) async {
    final e = error;
    if (e != null) throw e;
    return next!;
  }

  @override
  Future<void> signOut(AuthProvider p) async => signedOut.add(p);
}

class MemoryEmailCredentialStore implements EmailCredentialStore {
  final accounts = <String, EmailCredential>{};

  @override
  Future<EmailCredential?> read(String email) async => accounts[email];

  @override
  Future<void> write(String email, EmailCredential c) async =>
      accounts[email] = c;
}

class FakeMailer implements PasswordResetMailer {
  MailResult result = const MailResult(MailOutcome.sent);
  final sent = <({String email, String temp, int minutes})>[];

  @override
  Future<MailResult> send({
    required String email,
    required String tempPassword,
    required int validMinutes,
  }) async {
    sent.add((email: email, temp: tempPassword, minutes: validMinutes));
    return result;
  }
}

class FakeDeviceLock implements DeviceLock {
  FakeDeviceLock({this.available = true, this.unlocks = true});

  bool available;
  bool unlocks;
  final reasons = <String>[];

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> unlock(String reason) async {
    reasons.add(reason);
    return unlocks;
  }
}

class MemorySavedLoginStore implements SavedLoginStore {
  SavedLogin? login;

  @override
  Future<SavedLogin?> read() async => login;

  @override
  Future<void> save(SavedLogin l) async => login = l;

  @override
  Future<void> clear() async => login = null;

  @override
  Future<void> updatePasswordFor(String email, String password) async {
    final l = login;
    if (l != null && l.email == email) {
      login = SavedLogin(email: email, password: password);
    }
  }
}
