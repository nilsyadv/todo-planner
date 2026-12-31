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
import '../../attachments/presentation/attachment_providers.dart';
import '../data/auto_backup.dart';
import '../data/backup_file_gateway.dart';
import '../data/backup_service.dart';
import '../data/drive_backup_service.dart';
import '../data/drive_gateway.dart';
import '../data/offload.dart';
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
  final account = ref.watch(authControllerProvider).value;
  if (account?.provider == AuthProvider.microsoft) return OneDriveGateway();
  // The Google account the person signed in with: never asks again.
  return GoogleDriveGateway(
    accountEmail: () =>
        account?.provider == AuthProvider.google ? account?.email : null,
  );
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

@Riverpod(keepAlive: true)
OffloadStore offloadStore(Ref ref) => PrefsOffloadStore(
  prefix: ref.watch(currentTenantProvider)?.prefix ?? 'u.none.',
);

/// Offloads this device's data to the cloud on sign-out and restores it on
/// login (only for an account with a cloud: Google here).
@Riverpod(keepAlive: true)
OffloadService offloadService(Ref ref) {
  final db = ref.watch(appDatabaseProvider);
  final files = ref.watch(attachmentFilesProvider);
  return OffloadService(
    backup: ref.watch(driveBackupServiceProvider),
    service: ref.watch(backupServiceProvider),
    flag: ref.watch(offloadStoreProvider),
    // Delete the files the attachments point to before their rows are erased;
    // they live outside the database so clearAll would orphan them.
    onWipe: () async {
      final rows = await db.select(db.attachments).get();
      for (final r in rows) {
        await files.delete(r.path);
      }
    },
  );
}

/// Whether this device offloaded its data to the cloud on the last sign-out and
/// so must restore before the app is usable. Cheap (reads a flag). The gate
/// shows the app while this is loading or false, so a normal login never waits.
@riverpod
Future<bool> deviceOffloaded(Ref ref) async {
  final account = ref.watch(authControllerProvider).value;
  if (account == null || account.provider != AuthProvider.google) return false;
  return ref.watch(offloadStoreProvider).isOffloaded();
}

/// Completes once an offloaded device's data has been fetched back from the
/// cloud. Throws if it cannot (offline, cloud copy missing) — the gate then
/// keeps the person out of the (empty) app and offers a retry. Watched by the
/// restore gate only when [deviceOffloadedProvider] is true.
///
/// Depends on authController and offloadService; authController depends on
/// neither, so there is no cycle (unlike reading offload from AuthController).
@riverpod
Future<void> appDataReady(Ref ref) async {
  final account = ref.watch(authControllerProvider).value;
  if (account == null || account.provider != AuthProvider.google) return;
  await ref.read(offloadServiceProvider).restoreOnLogin();
}

/// Backs up when the app is closed or sent to the background (if the
/// setting is on). Watched once at the app root.
@Riverpod(keepAlive: true)
void autoBackupRunner(Ref ref) {
  final enabled =
      ref.watch(appSettingsControllerProvider).value?.autoBackup ?? true;
  if (!enabled) return;
  final service = ref.watch(autoBackupServiceProvider);

  void leave() => unawaited(
    service.backupNow().then((made) {
      if (made) ref.invalidate(lastAutoBackupProvider);
    }),
  );

  final lifecycle = AppLifecycleListener(
    onHide: leave,
    onPause: leave,
    onDetach: leave,
  );
  ref.onDispose(lifecycle.dispose);
}

@riverpod
Future<(DateTime?, String?)> lastAutoBackup(Ref ref) async {
  final store = ref.watch(autoBackupStoreProvider);
  return (await store.lastSuccess(), await store.lastError());
}
