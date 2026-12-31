import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/auth/data/email_auth.dart';
import 'package:planner/features/auth/domain/account.dart';

import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  group('EmailAuthService', () {
    late MemoryEmailCredentialStore store;
    late EmailAuthService service;
    var now = DateTime(2026, 6, 1, 10);

    setUp(() {
      store = MemoryEmailCredentialStore();
      now = DateTime(2026, 6, 1, 10);
      service = EmailAuthService(
        store,
        iterations: 50,
        random: Random(1),
        clock: () => now,
      );
    });

    test('sign up then log in, email is case-insensitive', () async {
      final a = await service.signUp(
        name: ' Olivia ',
        email: 'Olivia@Example.com ',
        password: 'correct horse',
      );
      expect(a.provider, AuthProvider.email);
      expect(a.email, 'olivia@example.com');
      expect(a.name, 'Olivia');

      final b = await service.logIn(
        email: 'OLIVIA@example.com',
        password: 'correct horse',
      );
      expect(b.email, 'olivia@example.com');
      expect(b.name, 'Olivia');
    });

    test('the password is never stored, only a salted hash', () async {
      await service.signUp(name: '', email: 'a@b.co', password: 'secret-pass');
      final c = store.accounts['a@b.co']!;
      expect(c.toJson().toString(), isNot(contains('secret-pass')));
      expect(c.salt, isNotEmpty);
      expect(c.hash, isNotEmpty);

      // Same password, another account: another salt, another hash.
      await service.signUp(name: '', email: 'c@d.co', password: 'secret-pass');
      final d = store.accounts['c@d.co']!;
      expect(d.salt, isNot(c.salt));
      expect(d.hash, isNot(c.hash));
    });

    test('readable errors', () async {
      Future<String> msg(Future<Object?> f) async {
        try {
          await f;
        } on AuthException catch (e) {
          return e.message;
        }
        return '';
      }

      expect(
        await msg(
          service.signUp(name: '', email: 'nope', password: 'longenough'),
        ),
        'Enter a valid email address.',
      );
      expect(
        await msg(service.signUp(name: '', email: 'a@b.co', password: 'short')),
        contains('at least 8'),
      );
      await service.signUp(name: '', email: 'a@b.co', password: 'longenough');
      expect(
        await msg(
          service.signUp(name: '', email: 'A@b.co', password: 'longenough'),
        ),
        contains('already has an account'),
      );
      expect(
        await msg(service.logIn(email: 'x@y.co', password: 'whatever12')),
        contains('no account with this email'),
      );
      expect(
        await msg(service.logIn(email: 'a@b.co', password: 'wrongpass')),
        'Wrong password.',
      );
    });

    test('5 wrong tries lock for 30 seconds, then it works again', () async {
      await service.signUp(name: '', email: 'a@b.co', password: 'longenough');
      for (var i = 0; i < 5; i++) {
        await expectLater(
          service.logIn(email: 'a@b.co', password: 'bad-password'),
          throwsA(isA<AuthException>()),
        );
      }
      // Even the right password waits.
      await expectLater(
        service.logIn(email: 'a@b.co', password: 'longenough'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            contains('Wait'),
          ),
        ),
      );
      now = now.add(const Duration(seconds: 31));
      expect(
        (await service.logIn(email: 'a@b.co', password: 'longenough')).email,
        'a@b.co',
      );
    });

    test(
      'the lockout survives a restart (persisted on the credential)',
      () async {
        await service.signUp(name: '', email: 'a@b.co', password: 'longenough');
        for (var i = 0; i < 5; i++) {
          await expectLater(
            service.logIn(email: 'a@b.co', password: 'bad-password'),
            throwsA(isA<AuthException>()),
          );
        }
        // A fresh service over the same store = the app relaunched. The lock
        // must still hold instead of resetting to zero.
        final afterRestart = EmailAuthService(
          store,
          iterations: 50,
          clock: () => now,
        );
        await expectLater(
          afterRestart.logIn(email: 'a@b.co', password: 'longenough'),
          throwsA(
            isA<AuthException>().having(
              (e) => e.message,
              'message',
              contains('Wait'),
            ),
          ),
        );
        now = now.add(const Duration(seconds: 31));
        expect(
          (await afterRestart.logIn(
            email: 'a@b.co',
            password: 'longenough',
          )).email,
          'a@b.co',
        );
      },
    );

    test('hashing is PBKDF2-HMAC-SHA256 (RFC 7914 known answer)', () {
      // PBKDF2-HMAC-SHA-256("passwd", "salt", c=1, dkLen=32).
      final out = EmailAuthService.pbkdf2(
        'passwd',
        Uint8List.fromList('salt'.codeUnits),
        1,
      );
      final hex = out.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      expect(
        hex,
        '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc',
      );
    });
  });
}
