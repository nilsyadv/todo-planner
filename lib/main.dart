import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/diagnostics/error_reporting.dart';
import 'core/providers/local_zone_provider.dart';
import 'core/tenancy/tenant.dart';
import 'core/tenancy/tenant_providers.dart';
import 'core/time/local_zone.dart';
import 'features/widget/data/widget_background.dart';

Future<void> main() => runGuarded(_start);

Future<void> _start() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Switching user opens their database file while the previous one closes a
  // moment later: two files, so drift's "same executor" warning is noise.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  // Fullscreen: the status and navigation bars are hidden; swipe from the
  // edge of the screen to bring them back for a moment.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final zone = await initLocalZone();
  final tenants = await PrefsTenantRegistry.load();
  await registerWidgetBackgroundCallback();
  runApp(
    ProviderScope(
      overrides: [
        localZoneProvider.overrideWithValue(zone),
        tenantRegistryProvider.overrideWithValue(tenants),
      ],
      child: const PlannerApp(),
    ),
  );
}
