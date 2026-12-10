import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/block_schedule.dart';
import '../domain/focus_block.dart';

/// Talks to `FocusBlockBridge.kt`. Android only; elsewhere everything is off.
class ChannelFocusBlockGateway implements FocusBlockGateway {
  static const _channel = MethodChannel('planner/focus_block');

  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<FocusBlockStatus> status() async {
    if (!_android) return const FocusBlockStatus();
    try {
      final m = await _channel.invokeMapMethod<String, bool>('status');
      if (m == null) return const FocusBlockStatus();
      return FocusBlockStatus(
        usageAccess: m['usageAccess'] ?? false,
        overlay: m['overlay'] ?? false,
        notificationAccess: m['notificationAccess'] ?? false,
        batteryExempt: m['batteryExempt'] ?? false,
        active: m['active'] ?? false,
      );
    } catch (e) {
      debugPrint('Focus block status failed: $e');
      return const FocusBlockStatus();
    }
  }

  @override
  Future<void> openSettings(String kind) async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>('openSettings', {'kind': kind});
    } catch (e) {
      debugPrint('Could not open settings: $e');
    }
  }

  @override
  Future<List<InstalledApp>> installedApps() async {
    if (!_android) return const [];
    try {
      final list = await _channel.invokeListMethod<Map<Object?, Object?>>(
        'installedApps',
      );
      return [
        for (final m in list ?? const <Map<Object?, Object?>>[])
          InstalledApp(
            package: m['package'] as String,
            label: m['label'] as String,
          ),
      ];
    } catch (e) {
      debugPrint('Could not list apps: $e');
      return const [];
    }
  }

  @override
  Future<Uint8List?> appIcon(String package) async {
    if (!_android) return null;
    try {
      return await _channel.invokeMethod<Uint8List>('appIcon', {
        'package': package,
      });
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> start({
    required List<String> packages,
    DateTime? until,
    required bool silence,
  }) async {
    await _channel.invokeMethod<bool>('start', {
      'packages': packages,
      'endAtMs': until?.millisecondsSinceEpoch ?? 0,
      'silence': silence,
    });
  }

  @override
  Future<void> stop() async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (e) {
      debugPrint('Could not stop focus blocking: $e');
    }
  }

  @override
  Future<void> setSchedules({
    required List<BlockSchedule> schedules,
    required List<String> packages,
    required bool silence,
    required bool enabled,
  }) async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>('setSchedules', {
        'schedules': encodeSchedules(schedules),
        'packages': packages,
        'silence': silence,
        'enabled': enabled,
      });
    } catch (e) {
      debugPrint('Could not set focus schedules: $e');
    }
  }

  @override
  Future<int> bypassCount() async {
    if (!_android) return 0;
    try {
      return await _channel.invokeMethod<int>('bypassCount') ?? 0;
    } catch (_) {
      return 0;
    }
  }
}
