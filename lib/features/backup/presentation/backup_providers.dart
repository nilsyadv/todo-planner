import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';

import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/providers/database_provider.dart';
import '../../../core/tenancy/tenant_providers.dart';
import '../../auth/domain/account.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../settings/presentation/settings_providers.dart';
import '../data/auto_backup.dart';
import '../data/backup_file_gateway.dart';
import '../data/backup_service.dart';
import '../data/drive_backup_service.dart';
import '../data/drive_gateway.dart';
import '../data/onedrive_gateway.dart';
import '../data/safety_copy_store.dart';

part 'backup_providers.g.dart';

@Riverpod(keepAlive: true)
SafetyCopyStore safetyCopyStore(Ref ref) => FileSafetyCopyStore(() async {
  final base = await getApplicationSupportDirectory();
  return Directory('${base.path}/backups');
});

@Riverpod(keepAlive: true)
BackupService backupService(Ref ref) => BackupService(
  ref.watch(appDatabaseProvider),
  ref.watch(safetyCopyStoreProvider),
);

@Riverpod(keepAlive: true)
BackupFileGateway backupFileGateway(Ref ref) => FilePickerBackupFileGateway();

@Riverpod(keepAlive: true)
DriveGateway driveGateway(Ref ref) {
  // Backups go to the cloud of the account the user signed in with.
  final provider = ref.watch(authControllerProvider).value?.provider;
  return provider == AuthProvider.microsoft
      ? OneDriveGateway()
      : GoogleDriveGateway();
}

@Riverpod(keepAlive: true)
DriveBackupService driveBackupService(Ref ref) => DriveBackupService(
  ref.watch(driveGatewayProvider),
  ref.watch(backupServiceProvider),
);

@Riverpod(keepAlive: true)
AutoBackupStore autoBackupStore(Ref ref) => PrefsAutoBackupStore(
  prefix: ref.watch(currentTenantProvider)?.prefix ?? 'u.none.',
);

@Riverpod(keepAlive: true)
AutoBackupService autoBackupService(Ref ref) => AutoBackupService(
  backup: ref.watch(driveBackupServiceProvider),
  store: ref.watch(autoBackupStoreProvider),
);

/// Keeps the 2-hour automatic backup going. Watched once at the app root.
@Riverpod(keepAlive: true)
void autoBackupRunner(Ref ref) {
  final enabled =
      ref.watch(appSettingsControllerProvider).value?.autoBackup ?? true;
  if (!enabled) return;
  final service = ref.watch(autoBackupServiceProvider);

  void tick() => unawaited(
    service.runIfDue().then((made) {
      if (made) ref.invalidate(lastAutoBackupProvider);
    }),
  );

  // Soon after start, then every 15 minutes (the service only acts when 2
  // hours have passed), and whenever the app comes back to the front.
  final first = Timer(const Duration(seconds: 20), tick);
  final timer = Timer.periodic(const Duration(minutes: 15), (_) => tick());
  final lifecycle = AppLifecycleListener(onResume: tick);
  ref.onDispose(() {
    first.cancel();
    timer.cancel();
    lifecycle.dispose();
  });
}

@riverpod
Future<(DateTime?, String?)> lastAutoBackup(Ref ref) async {
  final store = ref.watch(autoBackupStoreProvider);
  return (await store.lastSuccess(), await store.lastError());
}
