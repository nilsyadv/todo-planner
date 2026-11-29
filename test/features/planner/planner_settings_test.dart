import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/planner/domain/planner_settings.dart';

void main() {
  group('validateModel', () {
    test('accepts typical names', () {
      for (final ok in [
        'claude-opus-5-5',
        'gpt-4o-mini',
        'gemini-2.0-flash',
        'llama3:8b',
        ' claude-haiku-5-5 ',
      ]) {
        expect(validateModel(ok), isNull, reason: ok);
      }
    });

    test('rejects what the proxy would refuse', () {
      for (final bad in ['', '  ', 'a b', '../x', '-start', 'x/y', 'a' * 101]) {
        expect(validateModel(bad), isNotNull, reason: bad);
      }
    });
  });

  group('validateProxyUrl', () {
    String? v(String s, {bool cleartext = false}) =>
        validateProxyUrl(s, allowCleartext: cleartext);

    test('https is fine, with or without port and path', () {
      expect(v('https://planner.example.com'), isNull);
      expect(v('https://planner.example.com:8443'), isNull);
      expect(v('https://example.com/planner'), isNull);
      expect(v('  https://planner.example.com/  '), isNull);
    });

    test('http only when explicitly allowed (debug builds)', () {
      expect(v('http://192.168.1.20:8787'), contains('https'));
      expect(v('http://192.168.1.20:8787', cleartext: true), isNull);
    });

    test('rejects the rest', () {
      expect(v(''), isNotNull);
      expect(v('planner.example.com'), isNotNull);
      expect(v('ftp://example.com'), isNotNull);
      expect(v('https://'), isNotNull);
      expect(v('https://user:pw@example.com'), isNotNull);
      expect(v('https://example.com?x=1'), isNotNull);
      expect(v('https://example.com#frag'), isNotNull);
    });
  });

  test('normalizeProxyUrl', () {
    expect(normalizeProxyUrl(' https://a.com/ '), 'https://a.com');
    expect(normalizeProxyUrl('https://a.com///'), 'https://a.com');
    expect(normalizeProxyUrl('https://a.com/x'), 'https://a.com/x');
  });

  test('isComplete needs model, key and proxy', () {
    const full = PlannerSettings(
      model: 'm',
      apiKey: 'k',
      proxyUrl: 'https://a',
    );
    expect(full.isComplete, isTrue);
    expect(full.copyWith(model: ' ').isComplete, isFalse);
    expect(full.copyWith(apiKey: '').isComplete, isFalse);
    expect(full.copyWith(proxyUrl: '').isComplete, isFalse);
    expect(const PlannerSettings().isComplete, isFalse);
  });

  test('providers', () {
    expect(AiProvider.fromWire('openai'), AiProvider.openai);
    expect(AiProvider.fromWire('nope'), isNull);
    expect(AiProvider.fromWire(null), isNull);
    expect(AiProvider.anthropic.defaultModel, 'claude-opus-5-5');
    expect(AiProvider.openai.defaultModel, isNull);
    expect(
      {for (final p in AiProvider.values) p.wire},
      {'anthropic', 'openai', 'gemini'},
    );
  });
}
