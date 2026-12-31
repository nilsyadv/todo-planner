import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../focus_blocking/domain/block_schedule.dart';
import '../domain/app_settings.dart';

abstract interface class AppSettingsStore {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}

/// Plain (unencrypted) preferences: nothing here is secret.
class PrefsAppSettingsStore implements AppSettingsStore {
  PrefsAppSettingsStore({this.prefix = '', this.signedOut = false});

  /// Nobody is signed in: the login pages keep the look used last on this
  /// device (theme, light/dark, font; not the photo, which is private).
  final bool signedOut;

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
  static const _focusGoal = 'settings.focusGoalMinutes';
  static const _focusSound = 'settings.focusSound';
  static const _clockBlack = 'settings.clockBlack';
  static const _blocking = 'settings.focusBlocking';
  static const _blockedApps = 'settings.blockedApps';
  static const _blockSilence = 'settings.blockSilence';
  static const _blockPomodoro = 'settings.blockWithPomodoro';
  static const _blockClock = 'settings.blockWithClock';
  static const _sumMorning = 'settings.summaryMorning';
  static const _sumMorningAt = 'settings.summaryMorningMinutes';
  static const _sumEvening = 'settings.summaryEvening';
  static const _sumEveningAt = 'settings.summaryEveningMinutes';
  static const _schedules = 'settings.blockSchedules';
  static const _tourSeen = 'settings.tourSeen';

  /// Set once the Daylight look was switched on for an existing user.
  static const _glassOnce = 'settings.daylightV1';

  // Not per user: what the login pages look like.
  static const _lookTheme = 'look.themeId';
  static const _lookMode = 'look.themeMode';
  static const _lookFont = 'look.fontId';

  Future<void> _rememberLook(SharedPreferences prefs, AppSettings s) async {
    if (signedOut) return;
    await prefs.setString(_lookTheme, s.themeId);
    await prefs.setString(_lookMode, s.themeMode.name);
    await _putString(prefs, _lookFont, s.fontId);
  }

  AppThemeMode _mode(String? name) => AppThemeMode.values.firstWhere(
    (m) => m.name == name,
    orElse: () => AppThemeMode.system,
  );

  String? _knownFont(String? id) => appFonts.any((f) => f.id == id) ? id : null;

  @override
  Future<AppSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (signedOut) {
        return AppSettings(
          themeId: themeById(prefs.getString(_lookTheme)).id,
          themeMode: _mode(prefs.getString(_lookMode)),
          fontId: _knownFont(prefs.getString(_lookFont)),
        );
      }
      // The Daylight redesign: everyone moves to it once; picking another
      // theme afterwards sticks.
      if (!(prefs.getBool(prefix + _glassOnce) ?? false)) {
        await prefs.setString(prefix + _themeId, defaultThemeId);
        await prefs.setBool(prefix + _glassOnce, true);
      }
      final settings = AppSettings(
        themeId: themeById(prefs.getString(prefix + _themeId)).id,
        themeMode: _mode(prefs.getString(prefix + _themeMode)),
        alarmMode: prefs.getBool(prefix + _alarmMode) ?? true,
        themeAppIcon: prefs.getBool(prefix + _themeAppIcon) ?? true,
        fontId: _knownFont(prefs.getString(prefix + _font)),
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
        focusGoalMinutes: prefs.getInt(prefix + _focusGoal) ?? 120,
        focusSound: prefs.getString(prefix + _focusSound) ?? '',
        clockBlack: prefs.getBool(prefix + _clockBlack) ?? true,
        focusBlocking: prefs.getBool(prefix + _blocking) ?? false,
        blockedApps: prefs.getStringList(prefix + _blockedApps) ?? const [],
        blockSilence: prefs.getBool(prefix + _blockSilence) ?? true,
        blockWithPomodoro: prefs.getBool(prefix + _blockPomodoro) ?? true,
        blockWithClock: prefs.getBool(prefix + _blockClock) ?? true,
        summaryMorning: prefs.getBool(prefix + _sumMorning) ?? false,
        summaryMorningMinutes: prefs.getInt(prefix + _sumMorningAt) ?? 480,
        summaryEvening: prefs.getBool(prefix + _sumEvening) ?? false,
        summaryEveningMinutes: prefs.getInt(prefix + _sumEveningAt) ?? 1200,
        blockSchedules: decodeSchedules(prefs.getString(prefix + _schedules)),
        tourSeen: prefs.getBool(prefix + _tourSeen) ?? false,
      );
      await _rememberLook(prefs, settings);
      return settings;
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
      await _rememberLook(prefs, s);
      await prefs.setString(prefix + _themeId, s.themeId);
      await prefs.setBool(prefix + _glassOnce, true);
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
      await prefs.setInt(prefix + _focusGoal, s.focusGoalMinutes);
      await prefs.setString(prefix + _focusSound, s.focusSound);
      await prefs.setBool(prefix + _clockBlack, s.clockBlack);
      await prefs.setBool(prefix + _blocking, s.focusBlocking);
      await prefs.setStringList(prefix + _blockedApps, s.blockedApps);
      await prefs.setBool(prefix + _blockSilence, s.blockSilence);
      await prefs.setBool(prefix + _blockPomodoro, s.blockWithPomodoro);
      await prefs.setBool(prefix + _blockClock, s.blockWithClock);
      await prefs.setBool(prefix + _sumMorning, s.summaryMorning);
      await prefs.setInt(prefix + _sumMorningAt, s.summaryMorningMinutes);
      await prefs.setBool(prefix + _sumEvening, s.summaryEvening);
      await prefs.setInt(prefix + _sumEveningAt, s.summaryEveningMinutes);
      await prefs.setString(
        prefix + _schedules,
        encodeSchedules(s.blockSchedules),
      );
      await prefs.setBool(prefix + _tourSeen, s.tourSeen);
    } catch (e) {
      debugPrint('Could not save settings: $e');
    }
  }
}
