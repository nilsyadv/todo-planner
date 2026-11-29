import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_providers.dart';
import '../data/channel_focus_block_gateway.dart';
import '../domain/focus_block.dart';

final focusBlockGatewayProvider = Provider<FocusBlockGateway>(
  (ref) => ChannelFocusBlockGateway(),
);

/// What the phone allows now. Invalidate it when the person comes back from a
/// system settings screen.
final focusBlockStatusProvider = FutureProvider.autoDispose<FocusBlockStatus>(
  (ref) => ref.watch(focusBlockGatewayProvider).status(),
);

/// Apps that can be blocked (launcher apps, minus the ones that never are).
final installedAppsProvider = FutureProvider.autoDispose<List<InstalledApp>>(
  (ref) => ref.watch(focusBlockGatewayProvider).installedApps(),
);

/// Starts and stops blocking for a focus session. Screens keep the object
/// they got in `initState` and call [end] from `dispose`.
class FocusBlocker {
  FocusBlocker(this._gateway, this._settings);

  final FocusBlockGateway _gateway;
  final AppSettings Function() _settings;
  bool _running = false;

  bool get running => _running;

  /// Blocks until [until] (null = until [end]) when the settings ask for it
  /// for this [source]. Safe to call again while running.
  Future<BlockStart> begin(BlockSource source, {DateTime? until}) async {
    final s = _settings();
    if (!shouldBlock(s, source)) return BlockStart.notNeeded;
    try {
      final status = await _gateway.status();
      if (!status.ready) return BlockStart.needsPermission;
      await _gateway.start(
        packages: s.blockedApps,
        until: until,
        silence: s.blockSilence && status.notificationAccess,
      );
      _running = true;
      return BlockStart.started;
    } catch (_) {
      return BlockStart.failed;
    }
  }

  Future<void> end() async {
    if (!_running) return;
    _running = false;
    await _gateway.stop();
  }
}

final focusBlockerProvider = Provider<FocusBlocker>((ref) {
  return FocusBlocker(
    ref.watch(focusBlockGatewayProvider),
    () => ref.read(appSettingsControllerProvider).value ?? const AppSettings(),
  );
});
