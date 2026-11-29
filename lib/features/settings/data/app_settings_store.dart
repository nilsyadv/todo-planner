import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_settings.dart';

abstract interface class AppSettingsStore {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}

/// Plain (unencrypted) preferences: nothing here is secret.
class PrefsAppSettingsStore implements AppSettingsStore {
  PrefsAppSettingsStore({this.prefix = ''});

  /// The tenant's key namespace (see `Tenant.prefix`).
  final String prefix;

  static const _themeId = 'settings.themeId';
  static const _themeMode = 'settings.themeMode';
  static const _alarmMode = 'settings.alarmMode';
  static const _themeAppIcon = 'settings.themeAppIcon';
  static const _font = 'settings.fontId';
  static const _appIcon = 'settings.appIconId';
  static const _wallpaper = 'settings.wallpaperPath';
  static const _autoBackup = 'settings.autoBackup';
  static const _appLock = 'settings.appLock';
  static const _nag = 'settings.nagMinutes';
  static const _focus = 'settings.focusMinutes';
  static const _break = 'settings.breakMinutes';
  static const _blocking = 'settings.focusBlocking';
  static const _blockedApps = 'settings.blockedApps';
  static const _blockSilence = 'settings.blockSilence';
  static const _blockPomodoro = 'settings.blockWithPomodoro';
  static const _blockClock = 'settings.blockWithClock';

  @override
  Future<AppSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final mode = AppThemeMode.values.where(
        (m) => m.name == prefs.getString(prefix + _themeMode),
      );
      return AppSettings(
        themeId: themeById(prefs.getString(prefix + _themeId)).id,
        themeMode: mode.isEmpty ? AppThemeMode.system : mode.first,
        alarmMode: prefs.getBool(prefix + _alarmMode) ?? true,
        themeAppIcon: prefs.getBool(prefix + _themeAppIcon) ?? true,
        fontId: appFonts.any((f) => f.id == prefs.getString(prefix + _font))
            ? prefs.getString(prefix + _font)
            : null,
        appIconId:
            appThemeOptions.any(
              (t) =>
                  t.iconId == null &&
                  t.id == prefs.getString(prefix + _appIcon),
            )
            ? prefs.getString(prefix + _appIcon)
            : null,
        wallpaperPath: prefs.getString(prefix + _wallpaper),
        autoBackup: prefs.getBool(prefix + _autoBackup) ?? true,
        appLock: prefs.getBool(prefix + _appLock) ?? false,
        nagMinutes: prefs.getInt(prefix + _nag) ?? 0,
        focusMinutes: prefs.getInt(prefix + _focus) ?? 25,
        breakMinutes: prefs.getInt(prefix + _break) ?? 5,
        focusBlocking: prefs.getBool(prefix + _blocking) ?? false,
        blockedApps: prefs.getStringList(prefix + _blockedApps) ?? const [],
        blockSilence: prefs.getBool(prefix + _blockSilence) ?? true,
        blockWithPomodoro: prefs.getBool(prefix + _blockPomodoro) ?? true,
        blockWithClock: prefs.getBool(prefix + _blockClock) ?? true,
      );
    } catch (e) {
      // Settings are a convenience: never block the app on them.
      debugPrint('Could not read settings: $e');
      return const AppSettings();
    }
  }

  Future<void> _putString(SharedPreferences p, String key, String? v) async {
    if (v == null) {
      await p.remove(key);
    } else {
      await p.setString(key, v);
    }
  }

  @override
  Future<void> save(AppSettings s) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefix + _themeId, s.themeId);
      await prefs.setString(prefix + _themeMode, s.themeMode.name);
      await prefs.setBool(prefix + _alarmMode, s.alarmMode);
      await prefs.setBool(prefix + _themeAppIcon, s.themeAppIcon);
      await _putString(prefs, prefix + _font, s.fontId);
      await _putString(prefs, prefix + _appIcon, s.appIconId);
      await _putString(prefs, prefix + _wallpaper, s.wallpaperPath);
      await prefs.setBool(prefix + _autoBackup, s.autoBackup);
      await prefs.setBool(prefix + _appLock, s.appLock);
      await prefs.setInt(prefix + _nag, s.nagMinutes);
      await prefs.setInt(prefix + _focus, s.focusMinutes);
      await prefs.setInt(prefix + _break, s.breakMinutes);
      await prefs.setBool(prefix + _blocking, s.focusBlocking);
      await prefs.setStringList(prefix + _blockedApps, s.blockedApps);
      await prefs.setBool(prefix + _blockSilence, s.blockSilence);
      await prefs.setBool(prefix + _blockPomodoro, s.blockWithPomodoro);
      await prefs.setBool(prefix + _blockClock, s.blockWithClock);
    } catch (e) {
      debugPrint('Could not save settings: $e');
    }
  }
}
