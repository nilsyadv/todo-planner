import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/auth/data/email_auth.dart';
import 'package:planner/features/auth/data/saved_login.dart';
import 'package:planner/features/auth/domain/account.dart';

import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  test('the saved login stores only the email, never a password', () async {
    final store = MemorySavedLoginStore();
    await store.save(const SavedLogin(email: 'a@b.co'));
    final back = await store.read();
    expect(back?.email, 'a@b.co');
    // There is no password to leak: the type carries only the address.
    expect(back, isA<SavedLogin>());
    await store.clear();
    expect(await store.read(), isNull);
  });

  test(
    'accountForSaved restores the account from the credential, no password',
    () async {
      final creds = MemoryEmailCredentialStore();
      final service = EmailAuthService(creds, iterations: 50);
      await service.signUp(
        name: 'Sam',
        email: 'a@b.co',
        password: 'longenough',
      );

      final account = await service.accountForSaved('A@B.co');
      expect(account.provider, AuthProvider.email);
      expect(account.email, 'a@b.co');
      expect(account.name, 'Sam');
      expect(account.needsPasswordReset, isFalse);
    },
  );

  test('accountForSaved throws noAccount for an unknown email', () async {
    final service = EmailAuthService(MemoryEmailCredentialStore());
    await expectLater(
      service.accountForSaved('nobody@b.co'),
      throwsA(
        isA<AuthException>().having(
          (e) => e.code,
          'code',
          AuthException.noAccount,
        ),
      ),
    );
  });
}
