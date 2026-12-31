import 'dart:ui';

import 'package:flutter/painting.dart';

import '../../../core/theme/wallpaper.dart';
import '../../focus_blocking/domain/block_schedule.dart';

/// A theme is a whole look: color scheme, wallpaper, card style, default
/// font and its own app icon.
class AppThemeOption {
  const AppThemeOption(
    this.id,
    this.name,
    this.seed,
    this.motif, {
    this.forceDark = false,
    this.forceLight = false,
    this.font,
    this.tagline = '',
    this.iconId,
    this.displayFont,
  });

  final String id;
  final String name;
  final Color seed;

  /// Pattern of this theme's wallpaper.
  final WallpaperMotif motif;

  /// Always dark (e.g. Jarvis), whatever the light/dark setting says.
  final bool forceDark;

  /// Always light (Daylight), whatever the light/dark setting says.
  final bool forceLight;

  /// Google Fonts family used unless the person picks another; null = default.
  final String? font;
  final String tagline;

  /// Which launcher icon this theme uses when it has none of its own (the id
  /// of another theme); null = its own icon, named by [id].
  final String? iconId;

  /// Serif (or other) Google font for big headlines; null = the body font.
  final String? displayFont;

  /// The id of the launcher icon alias for this theme.
  String get launcherIcon => iconId ?? id;
}

const defaultThemeId = 'daylight';

/// Order = order shown in the theme screen. All free. Daylight is the
/// default (white cards on a pale lavender page, navy ink, Inter); Glass is
/// frosted cards on colour blobs; the calm themes are built to be easy on
/// the eyes: muted colours, no pure black or pure white, soft contrast.
const appThemeOptions = <AppThemeOption>[
  AppThemeOption(
    'daylight',
    'Daylight',
    Color(0xFF151A3B),
    WallpaperMotif.daylight,
    forceLight: true,
    font: 'Inter',
    tagline: 'Clean white cards on soft lavender light',
  ),
  AppThemeOption(
    'glass',
    'Glass',
    Color(0xFF5B4FCF),
    WallpaperMotif.glass,
    tagline: 'Frosted glass on soft indigo and peach light',
  ),
  AppThemeOption(
    'paper',
    'Paper',
    Color(0xFF8C7A5B),
    WallpaperMotif.calm,
    displayFont: 'Instrument Serif',
    tagline: 'Warm paper tones, like a printed page',
  ),
  AppThemeOption(
    'sage',
    'Sage',
    Color(0xFF6F8F76),
    WallpaperMotif.calm,
    tagline: 'Soft green: the easiest colour on the eyes',
  ),
  AppThemeOption(
    'mist',
    'Mist',
    Color(0xFF70859B),
    WallpaperMotif.calm,
    tagline: 'Quiet grey-blue, gentle all day',
  ),
  AppThemeOption(
    'sand',
    'Sand',
    Color(0xFFB08968),
    WallpaperMotif.calm,
    tagline: 'Warm sand and clay, low glare',
  ),
  AppThemeOption(
    'night',
    'Night shift',
    Color(0xFFC49A5E),
    WallpaperMotif.calm,
    forceDark: true,
    tagline: 'Always dark, warm amber: no blue light at night',
  ),
];

AppThemeOption themeById(String? id) => appThemeOptions.firstWhere(
  (t) => t.id == id,
  orElse: () => appThemeOptions.firstWhere((t) => t.id == defaultThemeId),
);

/// Fonts offered. `family` is a Google Fonts name (fetched once, then cached
/// on the device); null is the system default and needs no download.
class AppFont {
  const AppFont(this.id, this.label, this.family);

  final String id;
  final String label;
  final String? family;
}

const appFonts = <AppFont>[
  AppFont('default', 'Default', null),
  AppFont('poppins', 'Poppins', 'Poppins'),
  AppFont('nunito', 'Nunito', 'Nunito'),
  AppFont('space', 'Space Grotesk', 'Space Grotesk'),
  AppFont('merriweather', 'Merriweather', 'Merriweather'),
  AppFont('mono', 'JetBrains Mono', 'JetBrains Mono'),
  AppFont('orbitron', 'Orbitron', 'Orbitron'),
];

/// Light / dark / follow the phone.
enum AppThemeMode { system, light, dark }

class AppSettings {
  const AppSettings({
    this.themeId = defaultThemeId,
    this.themeMode = AppThemeMode.system,
    this.alarmMode = true,
    this.themeAppIcon = true,
    this.fontId,
    this.appIconId,
    this.wallpaperPath,
    this.autoBackup = true,
    this.appLock = false,
    this.nagMinutes = 0,
    this.focusMinutes = 25,
    this.breakMinutes = 5,
    this.focusGoalMinutes = 120,
    this.focusSound = '',
    this.clockBlack = true,
    this.focusBlocking = false,
    this.blockedApps = const [],
    this.blockSilence = true,
    this.blockWithPomodoro = true,
    this.blockWithClock = true,
    this.summaryMorning = false,
    this.summaryMorningMinutes = 8 * 60,
    this.summaryEvening = false,
    this.summaryEveningMinutes = 20 * 60,
    this.blockSchedules = const [],
    this.tourSeen = false,
  });

  final String themeId;
  final AppThemeMode themeMode;

  /// True: reminders ring like an alarm (loud, full-screen, until stopped).
  /// False: a quiet notification.
  final bool alarmMode;

  /// Also change the launcher icon when the color theme changes.
  final bool themeAppIcon;

  /// Picked font id (see [appFonts]); null = the theme's own font.
  final String? fontId;

  /// Launcher icon the person picked (a theme id); null = follow the theme.
  final String? appIconId;

  /// The person's own wallpaper photo; null = the theme's wallpaper.
  final String? wallpaperPath;

  /// Back up to the connected cloud every 2 hours.
  final bool autoBackup;

  /// Ask for the fingerprint / screen lock when the app opens (and when it
  /// comes back after a while).
  final bool appLock;

  /// A reminder rings again every this many minutes until the task is done
  /// (3 more times at most). 0 = off.
  final int nagMinutes;

  /// Pomodoro lengths.
  final int focusMinutes;
  final int breakMinutes;

  /// Focus time to reach each day.
  final int focusGoalMinutes;

  /// Plays while a Pomodoro block runs: a [FocusMode] name, '' = silent.
  final String focusSound;

  /// Focus clock cards: black, or the colours of the app theme.
  final bool clockBlack;

  /// Master switch: cover distracting apps during a focus session.
  final bool focusBlocking;

  /// Android package names to block (e.g. `com.instagram.android`).
  final List<String> blockedApps;

  /// Also remove those apps' notifications while blocking.
  final bool blockSilence;

  /// Block during a Pomodoro focus block / in the Focus clock's study, gym
  /// and calm modes.
  final bool blockWithPomodoro;
  final bool blockWithClock;

  /// A morning notification with the day's plan, and an evening check-in.
  /// Times are minutes after midnight.
  final bool summaryMorning;
  final int summaryMorningMinutes;
  final bool summaryEvening;
  final int summaryEveningMinutes;

  /// Windows when focus blocking runs by itself.
  final List<BlockSchedule> blockSchedules;

  /// The welcome tour was shown (or skipped) for this account.
  final bool tourSeen;

  AppSettings copyWith({
    String? themeId,
    AppThemeMode? themeMode,
    bool? alarmMode,
    bool? themeAppIcon,
    String? fontId,
    bool clearFont = false,
    String? appIconId,
    bool clearAppIcon = false,
    String? wallpaperPath,
    bool clearWallpaper = false,
    bool? autoBackup,
    bool? appLock,
    int? nagMinutes,
    int? focusMinutes,
    int? breakMinutes,
    int? focusGoalMinutes,
    String? focusSound,
    bool? clockBlack,
    bool? focusBlocking,
    List<String>? blockedApps,
    bool? blockSilence,
    bool? blockWithPomodoro,
    bool? blockWithClock,
    bool? summaryMorning,
    int? summaryMorningMinutes,
    bool? summaryEvening,
    int? summaryEveningMinutes,
    List<BlockSchedule>? blockSchedules,
    bool? tourSeen,
  }) => AppSettings(
    themeId: themeId ?? this.themeId,
    themeMode: themeMode ?? this.themeMode,
    alarmMode: alarmMode ?? this.alarmMode,
    themeAppIcon: themeAppIcon ?? this.themeAppIcon,
    fontId: clearFont ? null : (fontId ?? this.fontId),
    appIconId: clearAppIcon ? null : (appIconId ?? this.appIconId),
    wallpaperPath: clearWallpaper
        ? null
        : (wallpaperPath ?? this.wallpaperPath),
    autoBackup: autoBackup ?? this.autoBackup,
    appLock: appLock ?? this.appLock,
    nagMinutes: nagMinutes ?? this.nagMinutes,
    focusMinutes: focusMinutes ?? this.focusMinutes,
    breakMinutes: breakMinutes ?? this.breakMinutes,
    focusGoalMinutes: focusGoalMinutes ?? this.focusGoalMinutes,
    focusSound: focusSound ?? this.focusSound,
    clockBlack: clockBlack ?? this.clockBlack,
    focusBlocking: focusBlocking ?? this.focusBlocking,
    blockedApps: blockedApps ?? this.blockedApps,
    blockSilence: blockSilence ?? this.blockSilence,
    blockWithPomodoro: blockWithPomodoro ?? this.blockWithPomodoro,
    blockWithClock: blockWithClock ?? this.blockWithClock,
    summaryMorning: summaryMorning ?? this.summaryMorning,
    summaryMorningMinutes: summaryMorningMinutes ?? this.summaryMorningMinutes,
    summaryEvening: summaryEvening ?? this.summaryEvening,
    summaryEveningMinutes: summaryEveningMinutes ?? this.summaryEveningMinutes,
    blockSchedules: blockSchedules ?? this.blockSchedules,
    tourSeen: tourSeen ?? this.tourSeen,
  );

  /// The Google font in use, or null for the default.
  String? get fontFamily {
    final picked = appFonts.where((f) => f.id == fontId).firstOrNull;
    if (picked != null) return picked.family;
    return themeById(themeId).font;
  }

  /// Which launcher icon should show.
  String get launcherIconId => appIconId ?? themeById(themeId).launcherIcon;
}
