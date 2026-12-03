import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../time/local_zone.dart';

part 'local_zone_provider.g.dart';

/// Overridden in main() with the detected zone. The default only serves tests.
@Riverpod(keepAlive: true)
LocalZone localZone(Ref ref) => LocalZone('UTC');
