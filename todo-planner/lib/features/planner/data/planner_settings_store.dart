import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/planner_settings.dart';

/// Where the planner settings live. The API key and proxy token are secrets:
/// the real store keeps everything in the platform's encrypted storage.
abstract interface class PlannerSettingsStore {
  Future<PlannerSettings> load();
  Future<void> save(PlannerSettings settings);

  /// Whether the user has agreed to sending goals to their proxy and AI
  /// provider.
  Future<bool> hasConsent();
  Future<void> setConsent(bool value);
}

class SecurePlannerSettingsStore implements PlannerSettingsStore {
  SecurePlannerSettingsStore({FlutterSecureStorage? storage, this.prefix = ''})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  /// The tenant's key namespace: every user has their own AI key and consent.
  final String prefix;

  static const _provider = 'planner.provider';
  static const _model = 'planner.model';
  static const _proxyUrl = 'planner.proxyUrl';
  static const _accessToken = 'planner.accessToken';
  static const _apiKey = 'planner.apiKey';
  static const _consent = 'planner.consent';

  @override
  Future<PlannerSettings> load() async {
    final all = await _storage.readAll();
    return PlannerSettings(
      provider:
          AiProvider.fromWire(all[prefix + _provider]) ?? AiProvider.anthropic,
      model: all[prefix + _model] ?? '',
      proxyUrl: all[prefix + _proxyUrl] ?? '',
      accessToken: all[prefix + _accessToken] ?? '',
      apiKey: all[prefix + _apiKey] ?? '',
    );
  }

  @override
  Future<void> save(PlannerSettings s) async {
    await _write(prefix + _provider, s.provider.wire);
    await _write(prefix + _model, s.model.trim());
    await _write(prefix + _proxyUrl, normalizeProxyUrl(s.proxyUrl));
    await _write(prefix + _accessToken, s.accessToken.trim());
    await _write(prefix + _apiKey, s.apiKey.trim());
  }

  /// Empty value = delete the entry.
  Future<void> _write(String key, String value) => value.isEmpty
      ? _storage.delete(key: key)
      : _storage.write(key: key, value: value);

  @override
  Future<bool> hasConsent() async =>
      (await _storage.read(key: prefix + _consent)) == '1';

  @override
  Future<void> setConsent(bool value) => value
      ? _storage.write(key: prefix + _consent, value: '1')
      : _storage.delete(key: prefix + _consent);
}
