import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/tenancy/tenant_providers.dart';

import '../data/planner_api.dart';
import '../data/planner_settings_store.dart';
import '../data/speech_input.dart';
import '../domain/planner_settings.dart';

part 'planner_providers.g.dart';

/// Proxy address baked into the build, for apps you hand to others:
/// `--dart-define=PLANNER_PROXY_URL=https://planner.example.com`.
/// The user can still change it in the settings.
const defaultProxyUrl = String.fromEnvironment('PLANNER_PROXY_URL');

@Riverpod(keepAlive: true)
PlannerSettingsStore plannerSettingsStore(Ref ref) =>
    SecurePlannerSettingsStore(
      prefix: ref.watch(currentTenantProvider)?.prefix ?? 'u.none.',
    );

@Riverpod(keepAlive: true)
PlannerApi plannerApi(Ref ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return HttpPlannerApi(client);
}

@Riverpod(keepAlive: true)
SpeechInput speechInput(Ref ref) => SpeechToTextInput();

@Riverpod(keepAlive: true)
class PlannerSettingsController extends _$PlannerSettingsController {
  @override
  Future<PlannerSettings> build() async {
    final saved = await ref.watch(plannerSettingsStoreProvider).load();
    return saved.proxyUrl.isEmpty && defaultProxyUrl.isNotEmpty
        ? saved.copyWith(proxyUrl: defaultProxyUrl)
        : saved;
  }

  Future<void> save(PlannerSettings settings) async {
    await ref.read(plannerSettingsStoreProvider).save(settings);
    state = AsyncData(settings);
  }
}

/// keepAlive: it is only ever read, and an auto-disposed notifier would be
/// gone before [accept] finishes.
@Riverpod(keepAlive: true)
class PlannerConsent extends _$PlannerConsent {
  @override
  Future<bool> build() => ref.watch(plannerSettingsStoreProvider).hasConsent();

  Future<void> accept() async {
    await ref.read(plannerSettingsStoreProvider).setConsent(true);
    state = const AsyncData(true);
  }
}
