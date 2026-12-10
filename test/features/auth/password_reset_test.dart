import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:planner/features/auth/data/email_auth.dart';
import 'package:planner/features/auth/data/password_reset_mailer.dart';
import 'package:planner/features/auth/domain/account.dart';

import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  group('temporary password (service)', () {
    late MemoryEmailCredentialStore store;
    late EmailAuthService service;
    var now = DateTime(2026, 6, 1, 10);

    setUp(() {
      store = MemoryEmailCredentialStore();
      now = DateTime(2026, 6, 1, 10);
      service = EmailAuthService(
        store,
        iterations: 20,
        random: Random(3),
        clock: () => now,
      );
    });

    Future<void> signUp() => service.signUp(
      name: 'Sam',
      email: 'sam@example.com',
      password: 'original-pass',
    );

    test('makes a 10-character password without look-alike letters', () async {
      await signUp();
      final temp = (await service.startReset('sam@example.com'))!;
      expect(temp, hasLength(10));
      expect(temp, matches(RegExp(r'^[A-HJ-NP-Za-km-z2-9]{10}$')));
    });

    test('an unknown address gets nothing (and nothing is revealed)', () async {
      expect(await service.startReset('nobody@example.com'), isNull);
    });

    test('the temporary password logs in and demands a new password', () async {
      await signUp();
      final temp = (await service.startReset('sam@example.com'))!;
      final a = await service.logIn(email: 'sam@example.com', password: temp);
      expect(a.needsPasswordReset, isTrue);
      expect(a.name, 'Sam');
    });

    test('the old password keeps working until a new one is set', () async {
      await signUp();
      await service.startReset('sam@example.com');
      final a = await service.logIn(
        email: 'sam@example.com',
        password: 'original-pass',
      );
      expect(a.needsPasswordReset, isFalse);
    });

    test('it expires after 30 minutes', () async {
      await signUp();
      final temp = (await service.startReset('sam@example.com'))!;
      now = now.add(const Duration(minutes: 31));
      await expectLater(
        service.logIn(email: 'sam@example.com', password: temp),
        throwsA(isA<AuthException>()),
      );
    });

    test(
      'it works once: the next login with it fails, reset stays pending',
      () async {
        await signUp();
        final temp = (await service.startReset('sam@example.com'))!;
        await service.logIn(email: 'sam@example.com', password: temp);
        await expectLater(
          service.logIn(email: 'sam@example.com', password: temp),
          throwsA(isA<AuthException>()),
        );
        // The normal password still logs in, but a new one is still required.
        final a = await service.logIn(
          email: 'sam@example.com',
          password: 'original-pass',
        );
        expect(a.needsPasswordReset, isTrue);
      },
    );

    test('choosing the new password ends the reset', () async {
      await signUp();
      final temp = (await service.startReset('sam@example.com'))!;
      await service.logIn(email: 'sam@example.com', password: temp);
      await service.setPassword('sam@example.com', 'brand-new-pass');

      final ok = await service.logIn(
        email: 'sam@example.com',
        password: 'brand-new-pass',
      );
      expect(ok.needsPasswordReset, isFalse);
      await expectLater(
        service.logIn(email: 'sam@example.com', password: 'original-pass'),
        throwsA(isA<AuthException>()),
      );
    });

    test(
      'setPassword needs a reset in progress and a long enough password',
      () async {
        await signUp();
        await expectLater(
          service.setPassword('sam@example.com', 'whatever-long'),
          throwsA(isA<AuthException>()),
          reason:
              'no reset in progress: cannot be used to take over an account',
        );
        final temp = (await service.startReset('sam@example.com'))!;
        await service.logIn(email: 'sam@example.com', password: temp);
        await expectLater(
          service.setPassword('sam@example.com', 'short'),
          throwsA(isA<AuthException>()),
        );
      },
    );

    test('changePassword asks for the current password', () async {
      await signUp();
      await expectLater(
        service.changePassword(
          'sam@example.com',
          current: 'wrong-current',
          newPassword: 'another-long-pass',
        ),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            contains('current password is wrong'),
          ),
        ),
      );
      await service.changePassword(
        'sam@example.com',
        current: 'original-pass',
        newPassword: 'another-long-pass',
      );
      expect(
        (await service.logIn(
          email: 'sam@example.com',
          password: 'another-long-pass',
        )).email,
        'sam@example.com',
      );
    });

    test('the temporary password is stored hashed, never in clear', () async {
      await signUp();
      final temp = (await service.startReset('sam@example.com'))!;
      expect(
        store.accounts['sam@example.com']!.toJson().toString(),
        isNot(contains(temp)),
      );
    });
  });

  directMailerTests();

  group('HttpPasswordResetMailer', () {
    HttpPasswordResetMailer mailer(
      MockClient c, {
      String url = 'https://p.example.com/',
    }) => HttpPasswordResetMailer(c, baseUrl: url, token: 'tok');

    test('posts the fixed request to the proxy', () async {
      late http.Request seen;
      final m = mailer(
        MockClient((r) async {
          seen = r;
          return http.Response('{"sent":true}', 200);
        }),
      );
      final r = await m.send(
        email: 'a@b.co',
        tempPassword: 'Ab3dEf6hJk',
        validMinutes: 30,
      );
      expect(r.outcome, MailOutcome.sent);
      expect(seen.url.toString(), 'https://p.example.com/v1/mail/reset');
      expect(seen.headers['x-proxy-token'], 'tok');
      expect(jsonDecode(seen.body), {
        'email': 'a@b.co',
        'tempPassword': 'Ab3dEf6hJk',
        'validMinutes': 30,
      });
    });

    test('no relay address in the build: not configured', () async {
      final m = HttpPasswordResetMailer(
        MockClient((_) async => http.Response('', 200)),
        baseUrl: '',
        token: '',
      );
      expect(
        (await m.send(
          email: 'a@b.co',
          tempPassword: 'x' * 8,
          validMinutes: 30,
        )).outcome,
        MailOutcome.notConfigured,
      );
    });

    test('503 mail_not_configured, 429 and errors map to outcomes', () async {
      Future<MailResult> with_(int status, String body) =>
          mailer(MockClient((_) async => http.Response(body, status)))
              .send(email: 'a@b.co', tempPassword: 'x' * 8, validMinutes: 30);

      expect(
        (await with_(503, '{"error":{"code":"mail_not_configured"}}')).outcome,
        MailOutcome.notConfigured,
      );
      final limited = await with_(429, '{}');
      expect(limited.outcome, MailOutcome.failed);
      expect(limited.message, contains('Too many'));
      expect((await with_(502, '{}')).outcome, MailOutcome.failed);
    });

    test('network trouble is a readable failure', () async {
      final m = mailer(
        MockClient((_) async => throw http.ClientException('x')),
      );
      final r = await m.send(
        email: 'a@b.co',
        tempPassword: 'x' * 8,
        validMinutes: 30,
      );
      expect(r.outcome, MailOutcome.failed);
      expect(r.message, contains('Could not reach'));
    });
  });
}

class _MemRates implements MailRateStore {
  final data = <String, List<DateTime>>{};
  @override
  Future<List<DateTime>> sentTimes(String email) async =>
      data[email] ?? const [];
  @override
  Future<void> save(String email, List<DateTime> times) async =>
      data[email] = times;
}

void directMailerTests() {
  group('DirectResendMailer (no server)', () {
    var now = DateTime(2026, 6, 1, 10);
    late _MemRates rates;
    late List<http.Request> calls;
    var status = 200;

    DirectResendMailer make({
      String key = 're_test',
      String from = 'App <a@b.co>',
    }) => DirectResendMailer(
      MockClient((r) async {
        calls.add(r);
        return http.Response('{"id":"x"}', status);
      }),
      apiKey: key,
      from: from,
      url: 'https://mail.example/emails',
      appName: 'TODO Planner',
      rates: rates,
      clock: () => now,
    );

    setUp(() {
      now = DateTime(2026, 6, 1, 10);
      rates = _MemRates();
      calls = [];
      status = 200;
    });

    test('calls the mail API with the key and a fixed message', () async {
      final r = await make().send(
        email: 'sam@example.com',
        tempPassword: 'Ab3dEf6hJk',
        validMinutes: 30,
      );
      expect(r.outcome, MailOutcome.sent);
      expect(calls.single.headers['authorization'], 'Bearer re_test');
      final body = jsonDecode(calls.single.body) as Map;
      expect(body['from'], 'App <a@b.co>');
      expect(body['to'], ['sam@example.com']);
      expect(body['text'], contains('Ab3dEf6hJk'));
      expect(body['text'], contains('30 minutes'));
      expect(body['subject'], contains('temporary password'));
    });

    test(
      'without a key or sender it is not configured, and sends nothing',
      () async {
        final r = await make(key: '')
            .send(email: 'a@b.co', tempPassword: 'x' * 8, validMinutes: 30);
        expect(r.outcome, MailOutcome.notConfigured);
        expect(calls, isEmpty);
        expect(make(from: '').isConfigured, isFalse);
      },
    );

    test('3 mails per address per hour, then it frees up', () async {
      final m = make();
      for (var i = 0; i < 3; i++) {
        expect(
          (await m.send(
            email: 'a@b.co',
            tempPassword: 'x' * 8,
            validMinutes: 30,
          )).outcome,
          MailOutcome.sent,
        );
      }
      final blocked = await m.send(
        email: 'a@b.co',
        tempPassword: 'x' * 8,
        validMinutes: 30,
      );
      expect(blocked.outcome, MailOutcome.failed);
      expect(blocked.message, contains('Too many'));
      expect(calls, hasLength(3), reason: 'the 4th never left the phone');

      // Another address is separate.
      expect(
        (await m.send(
          email: 'c@d.co',
          tempPassword: 'x' * 8,
          validMinutes: 30,
        )).outcome,
        MailOutcome.sent,
      );
      now = now.add(const Duration(minutes: 61));
      expect(
        (await m.send(
          email: 'a@b.co',
          tempPassword: 'x' * 8,
          validMinutes: 30,
        )).outcome,
        MailOutcome.sent,
      );
    });

    test(
      'a refusal explains the likely cause; failures are not counted',
      () async {
        status = 403;
        final m = make();
        final r = await m.send(
          email: 'a@b.co',
          tempPassword: 'x' * 8,
          validMinutes: 30,
        );
        expect(r.outcome, MailOutcome.failed);
        expect(r.message, contains('verified domain'));
        expect(rates.data['a@b.co'], isNull);
      },
    );
  });
}
