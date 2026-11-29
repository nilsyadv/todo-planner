import 'package:flutter_riverpod/flutter_riverpod.dart' as rp;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/platform/app_icon.dart';
import '../../../core/platform/user_media.dart';
import '../../../core/tenancy/tenant_providers.dart';
import '../data/app_settings_store.dart';
import '../domain/app_settings.dart';

part 'settings_providers.g.dart';

@Riverpod(keepAlive: true)
AppSettingsStore appSettingsStore(Ref ref) => PrefsAppSettingsStore(
  prefix: ref.watch(currentTenantProvider)?.prefix ?? 'u.none.',
);

@Riverpod(keepAlive: true)
AppIconGateway appIconGateway(Ref ref) => ChannelAppIconGateway();

/// Holds a wanted launcher icon until the app is in the background.
final appIconSyncProvider = rp.Provider<AppIconSync>((ref) {
  final sync = AppIconSync(ref.watch(appIconGatewayProvider));
  ref.onDispose(sync.dispose);
  return sync;
});

@Riverpod(keepAlive: true)
UserMediaGateway userMedia(Ref ref) => FileUserMediaGateway();

@Riverpod(keepAlive: true)
class AppSettingsController extends _$AppSettingsController {
  @override
  Future<AppSettings> build() => ref.watch(appSettingsStoreProvider).load();

  Future<void> setThemeMode(AppThemeMode mode) =>
      _update((s) => s.copyWith(themeMode: mode));

  Future<void> setTheme(String id) => _update((s) => s.copyWith(themeId: id));

  Future<void> setFont(String? id) =>
      _update((s) => s.copyWith(fontId: id, clearFont: id == null));

  Future<void> setAppIcon(String? id) =>
      _update((s) => s.copyWith(appIconId: id, clearAppIcon: id == null));

  Future<void> setWallpaper(String? path) => _update(
    (s) => s.copyWith(wallpaperPath: path, clearWallpaper: path == null),
  );

  Future<void> setAutoBackup(bool on) =>
      _update((s) => s.copyWith(autoBackup: on));

  Future<void> setAppLock(bool on) => _update((s) => s.copyWith(appLock: on));

  Future<void> setNagMinutes(int minutes) =>
      _update((s) => s.copyWith(nagMinutes: minutes));

  Future<void> setFocusMinutes(int minutes) =>
      _update((s) => s.copyWith(focusMinutes: minutes));

  Future<void> setBreakMinutes(int minutes) =>
      _update((s) => s.copyWith(breakMinutes: minutes));

  Future<void> setFocusBlocking(bool on) =>
      _update((s) => s.copyWith(focusBlocking: on));

  Future<void> setBlockedApps(List<String> packages) =>
      _update((s) => s.copyWith(blockedApps: packages));

  Future<void> setBlockSilence(bool on) =>
      _update((s) => s.copyWith(blockSilence: on));

  Future<void> setBlockWithPomodoro(bool on) =>
      _update((s) => s.copyWith(blockWithPomodoro: on));

  Future<void> setBlockWithClock(bool on) =>
      _update((s) => s.copyWith(blockWithClock: on));

  Future<void> setThemeAppIcon(bool on) =>
      _update((s) => s.copyWith(themeAppIcon: on));

  Future<void> setAlarmMode(bool on) =>
      _update((s) => s.copyWith(alarmMode: on));

  Future<void> _update(AppSettings Function(AppSettings) change) async {
    final next = change(state.value ?? const AppSettings());
    state = AsyncData(next);
    await ref.read(appSettingsStoreProvider).save(next);
  }
}
