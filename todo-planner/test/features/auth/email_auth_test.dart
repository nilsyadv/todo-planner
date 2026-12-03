import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

  group('screens', () {
    Future<void> enter(WidgetTester tester, String label, String text) async {
      final f = find.widgetWithText(TextField, label);
      await tester.ensureVisible(f);
      await tester.enterText(f, text);
    }

    Future<void> tapButton(WidgetTester tester, String text) async {
      final f = find.widgetWithText(FilledButton, text);
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('sign up with email opens the app, then log in again', (
      tester,
    ) async {
      final app = TestApp(signedIn: false);
      await app.pump(tester);

      await tester.tap(find.text('Sign up'));
      await tester.pumpAndSettle();
      await enter(tester, 'Your name', 'Olivia Mitchell');
      await enter(tester, 'Email', 'olivia@example.com');
      await enter(tester, 'Password', 'longenough1');
      await enter(tester, 'Confirm password', 'longenough1');
      await tapButton(tester, 'Create account');

      expect(find.text("What's up, Olivia!"), findsOneWidget);
      expect(app.accounts.account?.provider, AuthProvider.email);
      // The app offers to keep the login on the device; decline here.
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();

      // Sign out, log in with the same email and password.
      await tester.tap(find.byTooltip('Menu').first);
      await tester.pumpAndSettle();
      final out = find.descendant(
        of: find.byType(Drawer),
        matching: find.text('Sign out'),
      );
      await tester.ensureVisible(out);
      await tester.pumpAndSettle();
      await tester.tap(out);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
      await tester.pumpAndSettle();

      await enter(tester, 'Email', 'Olivia@Example.com');
      await enter(tester, 'Password', 'longenough1');
      await tapButton(tester, 'Log in');
      expect(find.text("What's up, Olivia!"), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('mistakes are explained on the page', (tester) async {
      final app = TestApp(signedIn: false);
      await app.pump(tester);

      await enter(tester, 'Email', 'nobody@example.com');
      await enter(tester, 'Password', 'whatever123');
      await tapButton(tester, 'Log in');
      expect(find.textContaining('no account with this email'), findsOneWidget);
      // One tap to the next step, email kept.
      await tester.ensureVisible(
        find.text('Create an account with this email'),
      );
      await tester.tap(find.text('Create an account with this email'));
      await tester.pumpAndSettle();
      expect(find.text('Create your account'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, 'Email'))
            .controller!
            .text,
        'nobody@example.com',
      );
      await tester.tap(find.text('Log in').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sign up'));
      await tester.pumpAndSettle();
      await enter(tester, 'Email', 'bad-email');
      await enter(tester, 'Password', 'longenough1');
      await enter(tester, 'Confirm password', 'longenough1');
      await tapButton(tester, 'Create account');
      expect(find.text('Enter a valid email address.'), findsOneWidget);

      await enter(tester, 'Email', 'ok@example.com');
      await enter(tester, 'Confirm password', 'different-one');
      await tapButton(tester, 'Create account');
      expect(find.text('The two passwords are not the same.'), findsOneWidget);

      await enter(tester, 'Password', 'short');
      await enter(tester, 'Confirm password', 'short');
      await tapButton(tester, 'Create account');
      expect(find.textContaining('at least 8'), findsWidgets);
      expect(app.accounts.account, isNull);
      await app.shutDown(tester);
    });

    testWidgets('a wrong password is refused', (tester) async {
      final app = TestApp(signedIn: false);
      await EmailAuthService(
        app.emailAccounts,
        iterations: 50,
      ).signUp(name: 'Sam', email: 'sam@example.com', password: 'rightpass1');
      await app.pump(tester);
      await enter(tester, 'Email', 'sam@example.com');
      await enter(tester, 'Password', 'wrongpass1');
      await tapButton(tester, 'Log in');
      expect(find.text('Wrong password.'), findsOneWidget);
      expect(find.text("What's up, Sam!"), findsNothing);
      await app.shutDown(tester);
    });

    testWidgets('password can be shown; forgot password explains', (
      tester,
    ) async {
      final app = TestApp(signedIn: false);
      await app.pump(tester);
      await enter(tester, 'Password', 'abc12345');
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, 'Password'))
            .obscureText,
        isTrue,
      );
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, 'Password'))
            .obscureText,
        isFalse,
      );
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.text('Reset your password'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('login and sign up fit a tiny screen at 200% font', (
      tester,
    ) async {
      final app = TestApp(signedIn: false);
      await app.pump(tester, size: const Size(320, 568), textScale: 2);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Sign up'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await app.shutDown(tester);
    });

    testWidgets('two emails on one device keep separate data', (tester) async {
      // Different emails give different tenant keys (see tenancy tests).
      expect(
        const Account(
          provider: AuthProvider.email,
          email: 'a@x.co',
          name: '',
        ).tenantKey,
        isNot(
          const Account(
            provider: AuthProvider.email,
            email: 'b@x.co',
            name: '',
          ).tenantKey,
        ),
      );
    });
  });
}
