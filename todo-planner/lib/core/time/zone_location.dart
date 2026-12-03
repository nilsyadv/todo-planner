import 'package:timezone/timezone.dart' as tz;

/// `tz.getLocation('UTC')` throws: the database only knows "Etc/UTC" style
/// names. Our fallback zone id is plain 'UTC', so resolve it here.
tz.Location zoneLocation(String id) =>
    id == 'UTC' ? tz.UTC : tz.getLocation(id);
