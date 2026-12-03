import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:planner/features/backup/data/drive_gateway.dart';
import 'package:planner/features/backup/data/onedrive_gateway.dart';

class _MemTokens implements OneDriveTokenStore {
  _MemTokens([this.tokens]);
  OneDriveTokens? tokens;
  @override
  Future<OneDriveTokens?> load() async => tokens;
  @override
  Future<void> save(OneDriveTokens? t) async => tokens = t;
}

class _FakeMs implements MicrosoftTokenClient {
  int refreshes = 0;
  OneDriveTokens next = OneDriveTokens(
    accessToken: 'fresh',
    refreshToken: 'r2',
    expiresAt: DateTime.utc(2030),
    email: 'me@outlook.com',
  );

  @override
  Future<OneDriveTokens> signIn() async => next;

  @override
  Future<OneDriveTokens> refresh(String refreshToken, String email) async {
    refreshes++;
    return next;
  }
}

void main() {
  final now = DateTime.utc(2026, 6, 1, 12);
  OneDriveTokens valid({DateTime? expires}) => OneDriveTokens(
    accessToken: 'tok',
    refreshToken: 'r1',
    expiresAt: expires ?? now.add(const Duration(hours: 1)),
    email: 'me@outlook.com',
  );

  OneDriveGateway gateway(
    MockClient client, {
    _MemTokens? store,
    _FakeMs? ms,
  }) => OneDriveGateway(
    auth: ms ?? _FakeMs(),
    tokens: store ?? _MemTokens(valid()),
    client: client,
    clientId: 'client-id',
    clock: () => now,
  );

  test('upload PUTs into the app folder with a bearer token', () async {
    late http.Request seen;
    final g = gateway(
      MockClient((req) async {
        seen = req;
        return http.Response(
          jsonEncode({
            'id': 'abc',
            'name': 'b.json',
            'lastModifiedDateTime': '2026-06-01T10:00:00Z',
            'size': 12,
          }),
          201,
        );
      }),
    );
    final b = await g.upload('b 1.json', '{"x":1}');
    expect(seen.method, 'PUT');
    expect(
      seen.url.toString(),
      'https://graph.microsoft.com/v1.0/me/drive/special/approot:/b%201.json:/content',
    );
    expect(seen.headers['Authorization'], 'Bearer tok');
    expect(seen.body, '{"x":1}');
    expect(b.id, 'abc');
    expect(b.sizeBytes, 12);
  });

  test('list is newest first', () async {
    final g = gateway(
      MockClient(
        (_) async => http.Response(
          jsonEncode({
            'value': [
              {
                'id': '1',
                'name': 'old',
                'lastModifiedDateTime': '2026-01-01T00:00:00Z',
                'size': 1,
              },
              {
                'id': '2',
                'name': 'new',
                'lastModifiedDateTime': '2026-05-01T00:00:00Z',
                'size': 2,
              },
            ],
          }),
          200,
        ),
      ),
    );
    expect((await g.list()).map((b) => b.id), ['2', '1']);
  });

  test('download takes the pre-authorized link without the token', () async {
    final calls = <http.Request>[];
    final g = gateway(
      MockClient((req) async {
        calls.add(req);
        if (req.url.host == 'graph.microsoft.com') {
          return http.Response(
            jsonEncode({
              '@microsoft.graph.downloadUrl': 'https://cdn.example/f',
            }),
            200,
          );
        }
        return http.Response('{"hello":"world"}', 200);
      }),
    );
    expect(await g.download('abc'), '{"hello":"world"}');
    expect(calls[1].url.host, 'cdn.example');
    expect(calls[1].headers.containsKey('Authorization'), isFalse);
  });

  test('delete sends DELETE for the item', () async {
    late http.Request seen;
    final g = gateway(
      MockClient((req) async {
        seen = req;
        return http.Response('', 204);
      }),
    );
    await g.delete('abc');
    expect(seen.method, 'DELETE');
    expect(seen.url.path, '/v1.0/me/drive/items/abc');
  });

  test('an expired token is refreshed and saved first', () async {
    final store = _MemTokens(
      valid(expires: now.subtract(const Duration(minutes: 5))),
    );
    final ms = _FakeMs();
    String? auth;
    final g = gateway(
      MockClient((req) async {
        auth = req.headers['Authorization'];
        return http.Response(jsonEncode({'value': []}), 200);
      }),
      store: store,
      ms: ms,
    );
    await g.list();
    expect(ms.refreshes, 1);
    expect(auth, 'Bearer fresh');
    expect(store.tokens?.refreshToken, 'r2');
  });

  test('errors become readable messages', () async {
    Future<String> msgFor(int status) async {
      final g = gateway(MockClient((_) async => http.Response('', status)));
      try {
        await g.list();
      } on DriveException catch (e) {
        return e.message;
      }
      return '';
    }

    expect(await msgFor(401), contains('expired'));
    expect(await msgFor(403), contains('refused'));
    expect(await msgFor(507), contains('full'));
    expect(await msgFor(500), contains('500'));
  });

  test('no connection is reported plainly', () async {
    final g = gateway(MockClient((_) async => throw http.ClientException('x')));
    expect(
      g.list(),
      throwsA(
        isA<DriveException>().having(
          (e) => e.message,
          'm',
          contains('No connection'),
        ),
      ),
    );
  });

  test('sign in stores the tokens; sign out clears them', () async {
    final store = _MemTokens();
    final g = OneDriveGateway(
      auth: _FakeMs(),
      tokens: store,
      client: MockClient((_) async => http.Response('', 200)),
      clientId: 'client-id',
    );
    expect(await g.signedInEmail(), isNull);
    expect(await g.signIn(), 'me@outlook.com');
    expect(store.tokens?.refreshToken, 'r2');
    expect(await g.signedInEmail(), 'me@outlook.com');
    await g.signOut();
    expect(await g.signedInEmail(), isNull);
  });
}
