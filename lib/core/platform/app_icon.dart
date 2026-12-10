import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

/// The one launcher alias in use, and every alias the manifest declares.
const currentLauncherIcon = 'indigo';
const launcherIcons = <String>[
  'jarvis',
  'indigo',
  'teal',
  'rose',
  'amber',
  'forest',
  'ocean',
  'violet',
  'slate',
  'sunset',
  'cocoa',
];

/// Switches the launcher icon to the one of the chosen color theme (Android:
/// activity-aliases). Not available everywhere, so failures are only logged.
abstract interface class AppIconGateway {
  Future<void> set(String themeId, List<String> allThemeIds);
}

class ChannelAppIconGateway implements AppIconGateway {
  static const _channel = MethodChannel('planner/app_icon');

  @override
  Future<void> set(String themeId, List<String> allThemeIds) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('set', {
        'id': themeId,
        'ids': allThemeIds,
      });
    } catch (e) {
      debugPrint('Could not change the app icon: $e');
    }
  }
}

/// Applies a launcher-icon change only when the app goes to the background.
///
/// Switching the launcher alias disables the entry the app was started from,
/// and some launchers (Samsung) then close the running app. Doing it while the
/// person is looking at the app made it "close after starting".
class AppIconSync {
  AppIconSync(this._gateway) {
    _listener = AppLifecycleListener(onHide: flush, onPause: flush);
  }

  final AppIconGateway _gateway;
  late final AppLifecycleListener _listener;
  String? _id;
  List<String> _ids = const [];
  String? _applied;

  /// Remembers the wanted icon; nothing changes on screen yet.
  void request(String id, List<String> allIds) {
    _id = id;
    _ids = allIds;
  }

  /// Applies the wanted icon if it differs from the last one applied.
  void flush() {
    final id = _id;
    _id = null;
    if (id == null || id == _applied) return;
    _applied = id;
    _gateway.set(id, _ids);
  }

  void dispose() => _listener.dispose();
}
