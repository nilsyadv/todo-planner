import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:planner/features/auth/data/auth_gateway.dart';
import 'package:planner/features/auth/data/google_account_picker.dart';
import 'package:planner/features/auth/data/profile_fetch.dart';
import 'package:planner/features/auth/domain/account.dart';
import 'package:planner/core/platform/user_media.dart';
import 'package:planner/features/shell/presentation/profile_dialog.dart'
    show birthdayLabel;

class _Picker implements GoogleAccountPicker {
  @override
  Future<void> clearToken(String token) async {}

  _Picker(this.result, {this.error, this.tokens = const {}});
  final String? result;
  final Map<String, String> tokens; // scope fragment -> token
  final requested = <List<String>>[];
  final AuthException? error;
  int calls = 0;

  @override
  Future<String?> pick() async {
    calls++;
    if (error != null) throw error!;
    return result;
  }

  @override
  Future<String?> accessToken(String email, List<String> scopes) async {
    requested.add(scopes);
    for (final e in tokens.entries) {
      if (scopes.any((s) => s.contains(e.key))) return e.value;
    }
    return null;
  }
}

void main() {
  group('Google without a Cloud client: the device account picker', () {
    test('the chosen Google account signs the person in', () async {
      final picker = _Picker('  Sam.Lee@Gmail.com ');
      final g = SocialAuthGateway(picker: picker);
      final a = await g.signIn(AuthProvider.google);
      expect(picker.calls, 1);
      expect(a.provider, AuthProvider.google);
      expect(a.email, 'sam.lee@gmail.com');
      expect(a.name, 'Sam Lee');
    });

    test('the same Google account is the same user next time', () async {
      final g = SocialAuthGateway(picker: _Picker('sam@gmail.com'));
      final first = await g.signIn(AuthProvider.google);
      final again = await g.signIn(AuthProvider.google);
      expect(first.tenantKey, again.tenantKey);
    });

    test('cancelling is explained, not an error screen', () async {
      final g = SocialAuthGateway(picker: _Picker(null));
      expect(
        g.signIn(AuthProvider.google),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'Sign-in was cancelled.',
          ),
        ),
      );
    });

    test('a picker failure becomes a readable message', () async {
      final g = SocialAuthGateway(
        picker: _Picker(null, error: const AuthException('No list.')),
      );
      expect(
        g.signIn(AuthProvider.google),
        throwsA(isA<AuthException>().having((e) => e.message, 'm', 'No list.')),
      );
    });
  });

  group('profile from the picked account', () {
    http.Response json(Object o) => http.Response(jsonEncode(o), 200);

    MockClient google({bool people = true}) => MockClient((r) async {
      final auth = r.headers['Authorization'];
      if (r.url.host == 'www.googleapis.com') {
        return auth == 'Bearer basic-token'
            ? json({
                'name': 'Sam Lee',
                'picture': 'https://pic.example/sam.jpg',
              })
            : http.Response('', 401);
      }
      if (r.url.host == 'people.googleapis.com') {
        return people && auth == 'Bearer people-token'
            ? json({
                'birthdays': [
                  {
                    'date': {'year': 1992, 'month': 5, 'day': 17},
                  },
                ],
                'genders': [
                  {'value': 'male', 'formattedValue': 'Male'},
                ],
              })
            : http.Response('', 403);
      }
      if (r.url.host == 'pic.example') {
        return http.Response.bytes([1, 2, 3], 200);
      }
      return http.Response('', 404);
    });

    final tokens = {
      'userinfo.profile': 'basic-token',
      'birthday': 'people-token',
    };

    test('name, photo, birthday and gender come from Google', () async {
      final g = SocialAuthGateway(
        picker: _Picker('sam@gmail.com', tokens: tokens),
        client: google(),
        media: _Media(),
      );
      final a = await g.signIn(AuthProvider.google);
      expect(a.name, 'Sam Lee');
      expect(a.photoUrl, 'https://pic.example/sam.jpg');
      expect(a.photoPath, isNotNull, reason: 'kept on the device');
      expect(a.birthday, DateTime(1992, 5, 17));
      expect(a.gender, 'Male');
    });

    test('the two scopes are asked separately (basic first)', () async {
      final picker = _Picker('sam@gmail.com', tokens: tokens);
      await SocialAuthGateway(
        picker: picker,
        client: google(),
        media: _Media(),
      ).signIn(AuthProvider.google);
      expect(picker.requested, hasLength(2));
      expect(picker.requested.first.join(), contains('userinfo.profile'));
      expect(picker.requested.last.join(), contains('birthday'));
    });

    test('declining the sensitive part still gives name and photo', () async {
      final g = SocialAuthGateway(
        picker: _Picker(
          'sam@gmail.com',
          tokens: {'userinfo.profile': 'basic-token'},
        ),
        client: google(),
        media: _Media(),
      );
      final a = await g.signIn(AuthProvider.google);
      expect(a.name, 'Sam Lee');
      expect(a.birthday, isNull);
      expect(a.gender, isNull);
    });

    test(
      'declining everything still signs in, with a name from the email',
      () async {
        final g = SocialAuthGateway(
          picker: _Picker('sam.lee@gmail.com'),
          client: google(),
          media: _Media(),
        );
        final a = await g.signIn(AuthProvider.google);
        expect(a.email, 'sam.lee@gmail.com');
        expect(a.name, 'Sam Lee');
        expect(a.photoUrl, isNull);
      },
    );

    test('a failing Google answer never blocks the sign-in', () async {
      final g = SocialAuthGateway(
        picker: _Picker('sam@gmail.com', tokens: tokens),
        client: MockClient((_) async => http.Response('boom', 500)),
        media: _Media(),
      );
      final a = await g.signIn(AuthProvider.google);
      expect(a.email, 'sam@gmail.com');
      expect(a.name, 'Sam');
    });

    test('parsing the OpenID userinfo', () {
      final p = parseGoogleUserInfo({
        'name': ' Ann ',
        'picture': 'https://x/p.png',
      });
      expect(p.name, 'Ann');
      expect(p.photoUrl, 'https://x/p.png');
      expect(parseGoogleUserInfo({}).name, isNull);
    });
  });

  test('names from emails', () {
    expect(Account.nameFromEmail('sam.lee@x.com'), 'Sam Lee');
    expect(Account.nameFromEmail('olivia_mitchell@x.com'), 'Olivia Mitchell');
    expect(Account.nameFromEmail('tester@example.com'), 'Tester');
    expect(Account.nameFromEmail('dev123@x.com'), 'Dev');
    expect(Account.nameFromEmail('123@x.com'), '');
  });

  group('birthday and gender after Google sign-in', () {
    MockClient people() => MockClient((r) async {
      final full = r.headers['Authorization'] == 'Bearer full';
      return http.Response(
        jsonEncode({
          'names': [
            {'displayName': 'Sam Lee'},
          ],
          if (full)
            'birthdays': [
              {
                'date': {'month': 5, 'day': 17},
                'metadata': {
                  'source': {'type': 'PROFILE'},
                },
              },
              {
                'date': {'year': 1992, 'month': 5, 'day': 17},
              },
            ],
          if (full)
            'genders': [
              {'value': 'female'},
            ],
        }),
        200,
      );
    });
    const basic = {'Authorization': 'Bearer basic'};

    test('allowed: both arrive, and the date with a year wins', () async {
      final i = await fetchGoogleDetails(
        basic,
        askMore: () async => {'Authorization': 'Bearer full'},
        client: people(),
      );
      expect(i.birthday, DateTime(1992, 5, 17));
      expect(i.gender, 'Female');
    });

    test('declined or failed: the basic profile still arrives', () async {
      for (final ask in <Future<Map<String, String>?> Function()>[
        () async => null,
        () async => throw Exception('cancelled'),
      ]) {
        final i = await fetchGoogleDetails(
          basic,
          askMore: ask,
          client: people(),
        );
        expect(i.name, 'Sam Lee');
        expect(i.birthday, isNull);
        expect(i.gender, isNull);
      }
    });

    test('a birthday without a year never shows a made-up year', () {
      final i = parseGooglePerson({
        'birthdays': [
          {
            'date': {'month': 7, 'day': 4},
          },
        ],
      });
      expect(birthdayLabel(i.birthday!), 'July 4');
      expect(birthdayLabel(DateTime(1990, 7, 4)), 'July 4, 1990');
    });
  });
}

class _Media implements UserMediaGateway {
  @override
  Future<String?> pickImage(String name) async => null;
  @override
  Future<String?> pickAudio(String name) async => null;
  @override
  Future<String?> saveBytes(
    String name,
    List<int> bytes, {
    String? ext,
  }) async => '/fake/$name.jpg';
  @override
  Future<void> delete(String? path) async {}
}
