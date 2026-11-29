/// Which AI service the user's own API key belongs to. The names are what the
/// proxy expects (server/src/providers.js).
enum AiProvider {
  anthropic('Anthropic (Claude)', 'claude-opus-5-5'),
  openai('OpenAI', null),
  gemini('Google Gemini', null);

  const AiProvider(this.label, this.defaultModel);

  final String label;

  /// Pre-filled model name, when there is a sensible one.
  final String? defaultModel;

  String get wire => name;

  /// Shown in the empty model field. Model names change often: these are
  /// examples, the user types the one their account has.
  String get modelHint => switch (this) {
    AiProvider.anthropic => 'e.g. claude-opus-5-5 or claude-haiku-5-5',
    AiProvider.openai => 'e.g. gpt-4o-mini',
    AiProvider.gemini => 'e.g. gemini-2.0-flash',
  };

  static AiProvider? fromWire(String? s) {
    for (final p in values) {
      if (p.name == s) return p;
    }
    return null;
  }
}

class PlannerSettings {
  const PlannerSettings({
    this.provider = AiProvider.anthropic,
    this.model = '',
    this.proxyUrl = '',
    this.accessToken = '',
    this.apiKey = '',
  });

  final AiProvider provider;
  final String model;

  /// Base URL of the self-hosted proxy, e.g. https://planner.example.com
  final String proxyUrl;

  /// Optional shared secret for the proxy (X-Proxy-Token).
  final String accessToken;

  /// The user's own key for [provider]. Stored encrypted on the device.
  final String apiKey;

  bool get isComplete =>
      model.trim().isNotEmpty &&
      apiKey.trim().isNotEmpty &&
      proxyUrl.trim().isNotEmpty;

  PlannerSettings copyWith({
    AiProvider? provider,
    String? model,
    String? proxyUrl,
    String? accessToken,
    String? apiKey,
  }) => PlannerSettings(
    provider: provider ?? this.provider,
    model: model ?? this.model,
    proxyUrl: proxyUrl ?? this.proxyUrl,
    accessToken: accessToken ?? this.accessToken,
    apiKey: apiKey ?? this.apiKey,
  );
}

final _modelPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:-]{0,99}$');

/// Same rule as the proxy, so a name accepted here is never refused there.
String? validateModel(String value) {
  final v = value.trim();
  if (v.isEmpty) return 'Enter the model name.';
  if (!_modelPattern.hasMatch(v)) {
    return 'Use only letters, digits and . _ : - (no spaces).';
  }
  return null;
}

/// https is required (the user's API key travels in the request). Plain http
/// is accepted only when [allowCleartext] is set, which the app does in debug
/// builds so a proxy on the local network can be tried.
String? validateProxyUrl(String value, {required bool allowCleartext}) {
  final v = value.trim();
  if (v.isEmpty) return 'Enter the proxy address.';
  final uri = Uri.tryParse(v);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
    return 'Enter a full address like https://planner.example.com';
  }
  final https = uri.scheme == 'https';
  final http = uri.scheme == 'http';
  if (!https && !(http && allowCleartext)) {
    return http
        ? 'Use https:// so your API key is encrypted in transit.'
        : 'The address must start with https://';
  }
  if (uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment) {
    return 'Leave out credentials, ? and # from the address.';
  }
  return null;
}

/// No trailing slash, no surrounding spaces.
String normalizeProxyUrl(String value) {
  var v = value.trim();
  while (v.endsWith('/')) {
    v = v.substring(0, v.length - 1);
  }
  return v;
}
