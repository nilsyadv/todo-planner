import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:planner/features/planner/data/planner_api.dart';
import 'package:planner/features/planner/domain/planner_exception.dart';
import 'package:planner/features/planner/domain/planner_settings.dart';

void main() {
  const settings = PlannerSettings(
    provider: AiProvider.openai,
    model: 'gpt-test',
    proxyUrl: 'https://planner.example.com/',
    apiKey: 'sk-secret-123456',
    accessToken: 'tok-1',
  );

  final okBody = jsonEncode({
    'summary': 'S',
    'tasks': [
      {'title': 'One', 'date': '2026-11-25'},
    ],
  });

  Future<PlannerException> failure(
    http.Client client, {
    PlannerSettings s = settings,
    Duration? timeout,
  }) async {
    try {
      await HttpPlannerApi(
        client,
        timeout: timeout ?? const Duration(seconds: 5),
      ).plan(
        settings: s,
        text: 'goal',
        today: DateTime(2026, 11, 24),
        timezone: 'UTC',
        categories: const [],
      );
    } on PlannerException catch (e) {
      return e;
    }
    fail('expected a PlannerException');
  }

  Future<PlannerException> failWith(int status, Object? body) => failure(
    MockClient(
      (_) async =>
          http.Response(body is String ? body : jsonEncode(body), status),
    ),
  );

  Object err(String code, [String message = 'm']) => {
    'error': {'code': code, 'message': message},
  };

  test('sends the request the proxy expects', () async {
    late http.Request seen;
    final client = MockClient((r) async {
      seen = r;
      return http.Response(okBody, 200);
    });

    final plan = await HttpPlannerApi(client).plan(
      settings: settings,
      text: '  Plan my week  ',
      today: DateTime(2026, 11, 24),
      timezone: 'Asia/Kolkata',
      categories: const ['Work', 'Study'],
    );

    expect(plan.tasks.single.title, 'One');
    expect(plan.summary, 'S');

    expect(seen.method, 'POST');
    // Trailing slash on the saved address must not double up.
    expect(seen.url.toString(), 'https://planner.example.com/v1/plan');
    expect(seen.headers['content-type'], startsWith('application/json'));
    expect(seen.headers['x-provider-key'], 'sk-secret-123456');
    expect(seen.headers['x-proxy-token'], 'tok-1');
    expect(jsonDecode(seen.body), {
      'provider': 'openai',
      'model': 'gpt-test',
      'text': 'Plan my week',
      'today': '2026-11-24',
      'timezone': 'Asia/Kolkata',
      'categories': ['Work', 'Study'],
    });
  });

  test('the key travels in a header only, never in the URL or body', () async {
    late http.Request seen;
    await HttpPlannerApi(
      MockClient((r) async {
        seen = r;
        return http.Response(okBody, 200);
      }),
    ).plan(
      settings: settings,
      text: 'g',
      today: DateTime(2026, 11, 24),
      timezone: 'UTC',
      categories: const [],
    );
    expect(seen.url.toString(), isNot(contains('sk-secret')));
    expect(seen.body, isNot(contains('sk-secret')));
  });

  test('no token header when none is set', () async {
    late http.Request seen;
    await HttpPlannerApi(
      MockClient((r) async {
        seen = r;
        return http.Response(okBody, 200);
      }),
    ).plan(
      settings: settings.copyWith(accessToken: ''),
      text: 'g',
      today: DateTime(2026, 11, 24),
      timezone: 'UTC',
      categories: const [],
    );
    expect(seen.headers.containsKey('x-proxy-token'), isFalse);
  });

  test('incomplete settings never reach the network', () async {
    var calls = 0;
    final e = await failure(
      MockClient((_) async {
        calls++;
        return http.Response(okBody, 200);
      }),
      s: settings.copyWith(apiKey: ''),
    );
    expect(e.kind, PlannerErrorKind.notConfigured);
    expect(e.needsSettings, isTrue);
    expect(calls, 0);
  });

  group('proxy errors map to something actionable', () {
    final cases = <String, (int, PlannerErrorKind, bool)>{
      'key_rejected': (401, PlannerErrorKind.keyRejected, true),
      'proxy_token': (401, PlannerErrorKind.proxyToken, true),
      'model_not_found': (400, PlannerErrorKind.badRequest, true),
      'bad_request': (400, PlannerErrorKind.badRequest, true),
      'upstream_rejected': (400, PlannerErrorKind.badRequest, true),
      'rate_limited': (429, PlannerErrorKind.rateLimited, false),
      'upstream_timeout': (504, PlannerErrorKind.timeout, false),
      'upstream_unreachable': (502, PlannerErrorKind.network, false),
      'refused': (422, PlannerErrorKind.refused, false),
      'truncated': (502, PlannerErrorKind.invalidResponse, false),
      'invalid_output': (502, PlannerErrorKind.invalidResponse, false),
      'upstream_error': (502, PlannerErrorKind.server, false),
    };
    cases.forEach((code, expected) {
      test(code, () async {
        final e = await failWith(expected.$1, err(code));
        expect(e.kind, expected.$2);
        expect(e.needsSettings, expected.$3);
        expect(e.message, isNotEmpty);
      });
    });

    test('a bad key message never repeats the key', () async {
      final e = await failWith(
        401,
        err('key_rejected', 'bad key sk-secret-123456'),
      );
      expect(e.message, isNot(contains('sk-secret')));
    });
  });

  test('a non-JSON answer (wrong address) mentions the status', () async {
    final e = await failWith(404, '<html>Not found</html>');
    expect(e.kind, PlannerErrorKind.server);
    expect(e.message, contains('HTTP 404'));
    expect(e.message, contains('proxy address'));
  });

  test('plain 429 without a body is a rate limit', () async {
    final e = await failWith(429, '');
    expect(e.kind, PlannerErrorKind.rateLimited);
  });

  test('a 200 that is not a plan is an invalidResponse', () async {
    final e = await failWith(200, {'hello': 'world'});
    expect(e.kind, PlannerErrorKind.invalidResponse);
    final e2 = await failWith(200, 'not json at all');
    expect(e2.kind, PlannerErrorKind.invalidResponse);
  });

  test('network failure and timeout', () async {
    final net = await failure(
      MockClient((_) async => throw http.ClientException('boom')),
    );
    expect(net.kind, PlannerErrorKind.network);

    final slow = await failure(
      MockClient((_) => Completer<http.Response>().future),
      timeout: const Duration(milliseconds: 50),
    );
    expect(slow.kind, PlannerErrorKind.timeout);
  });

  test('a malformed saved address is reported, not thrown', () async {
    final e = await failure(
      MockClient((_) async => http.Response(okBody, 200)),
      s: settings.copyWith(proxyUrl: 'http://[bad'),
    );
    expect(e.kind, PlannerErrorKind.badRequest);
  });
}
