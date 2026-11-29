import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'zone_location.dart';

/// The device's IANA zone (e.g. "Asia/Kolkata"). Mutable so it can be
/// refreshed when the app resumes after a zone change.
class LocalZone {
  LocalZone(this.id);

  String id;

  /// Re-reads the device zone. Returns true if it changed.
  Future<bool> refresh() async {
    final next = await detect();
    final changed = next != id;
    id = next;
    return changed;
  }

  static Future<String> detect() async {
    try {
      final id = (await FlutterTimezone.getLocalTimezone()).identifier;
      zoneLocation(id); // throws if the database does not know it
      return id;
    } catch (_) {
      return 'UTC';
    }
  }
}

/// Loads the timezone database and detects the device zone. Call before
/// runApp.
Future<LocalZone> initLocalZone() async {
  tz_data.initializeTimeZones();
  final zone = LocalZone(await LocalZone.detect());
  tz.setLocalLocation(zoneLocation(zone.id));
  return zone;
}
