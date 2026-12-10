import '../domain/backup_snapshot.dart';
import 'backup_service.dart';
import 'drive_gateway.dart';

/// Exactly one backup stays in the cloud: the newest. The older one is
/// removed right after a new upload succeeds, so there is never a moment
/// without a good copy.
const driveBackupsToKeep = 1;

/// Backup and restore through Google Drive, on top of [BackupService].
class DriveBackupService {
  DriveBackupService(this._gateway, this._backup, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final DriveGateway _gateway;
  final BackupService _backup;
  final DateTime Function() _now;

  DriveGateway get gateway => _gateway;

  /// Uploads the current data, then prunes old backups.
  ///
  /// A failed prune does not fail the backup: the new copy is already safe.
  Future<DriveBackup> backupNow() async {
    final json = await _backup.exportJson();
    final uploaded = await _gateway.upload(_backup.suggestedFileName(), json);
    try {
      final all = await _gateway.list();
      for (final old in all.skip(driveBackupsToKeep)) {
        if (old.id != uploaded.id) await _gateway.delete(old.id);
      }
    } on DriveException {
      // Keep the successful upload; pruning happens on the next backup.
    }
    return uploaded;
  }

  Future<List<DriveBackup>> backups() => _gateway.list();

  /// Downloads and validates a backup without touching the data, so the UI
  /// can show what it contains and ask for confirmation.
  Future<BackupSnapshot> fetch(DriveBackup backup) async =>
      _backup.parse(await _gateway.download(backup.id));

  DateTime get now => _now();
}
