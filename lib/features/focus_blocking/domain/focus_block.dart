import 'dart:typed_data';

import '../../settings/domain/app_settings.dart';
import 'block_schedule.dart';

/// Where a focus session starts: decides which switch applies.
enum BlockSource { pomodoro, clock }

/// What the phone allows right now.
class FocusBlockStatus {
  const FocusBlockStatus({
    this.usageAccess = false,
    this.overlay = false,
    this.notificationAccess = false,
    this.batteryExempt = false,
    this.active = false,
  });

  /// Lets the app see which app is in front (required).
  final bool usageAccess;

  /// Lets it draw the Stay focused screen over another app (required).
  final bool overlay;

  /// Lets it remove notifications of blocked apps (optional).
  final bool notificationAccess;

  /// Not stopped by battery saving (recommended).
  final bool batteryExempt;

  /// A session is blocking right now.
  final bool active;

  /// The two permissions without which nothing can be blocked.
  bool get ready => usageAccess && overlay;
}

/// An app that can be blocked.
class InstalledApp {
  const InstalledApp({required this.package, required this.label});

  final String package;
  final String label;
}

/// Popular distractions, shown first when they are installed.
const suggestedBlockPackages = <String, String>{
  'com.instagram.android': 'Instagram',
  'com.whatsapp': 'WhatsApp',
  'com.facebook.katana': 'Facebook',
  'com.google.android.youtube': 'YouTube',
  'com.snapchat.android': 'Snapchat',
  'com.twitter.android': 'X',
  'com.zhiliaoapp.musically': 'TikTok',
  'com.reddit.frontpage': 'Reddit',
  'org.telegram.messenger': 'Telegram',
  'com.netflix.mediaclient': 'Netflix',
};

/// Whether a session started from [source] should block anything now.
bool shouldBlock(AppSettings s, BlockSource source) =>
    s.focusBlocking &&
    s.blockedApps.isNotEmpty &&
    (source == BlockSource.pomodoro ? s.blockWithPomodoro : s.blockWithClock);

/// What [FocusBlocker.begin] did.
enum BlockStart {
  started,

  /// Off, no apps chosen, or not for this source: nothing to do.
  notNeeded,

  /// Usage access or display-over-apps is missing.
  needsPermission,
  failed,
}

/// The phone side of blocking. A seam: tests use a fake.
abstract interface class FocusBlockGateway {
  Future<FocusBlockStatus> status();

  /// Opens the system screen for [kind]: usage, overlay, notification, battery.
  Future<void> openSettings(String kind);

  Future<List<InstalledApp>> installedApps();

  /// A small PNG of the app's icon, null when it has none.
  Future<Uint8List?> appIcon(String package);

  /// Starts blocking [packages] until [until] (null = until stopped).
  /// Throws when the permissions are missing.
  Future<void> start({
    required List<String> packages,
    DateTime? until,
    required bool silence,
  });

  Future<void> stop();

  /// Hands the repeating windows to the phone, which starts and stops
  /// blocking at their edges even when the app is closed. [enabled] false (or
  /// an empty list) clears them.
  Future<void> setSchedules({
    required List<BlockSchedule> schedules,
    required List<String> packages,
    required bool silence,
    required bool enabled,
  });

  /// How many times "I need it" was used.
  Future<int> bypassCount();
}
