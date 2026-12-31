import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backup_service.dart';
import 'drive_backup_service.dart';
import 'drive_gateway.dart';

/// Remembers whether this device offloaded its data to the cloud on sign-out,
/// so the next login knows to fetch it back. One flag per tenant (prefixed).
abstract interface class OffloadStore {
  Future<bool> isOffloaded();
  Future<void> set(bool value);
}

class PrefsOffloadStore implements OffloadStore {
  PrefsOffloadStore({this.prefix = ''});

  final String prefix;
  String get _key => '${prefix}backup.offloaded';

  @override
  Future<bool> isOffloaded() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_key) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> set(bool value) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (value) {
        await p.setBool(_key, true);
      } else {
        await p.remove(_key);
      }
    } catch (e) {
      debugPrint('Could not save the offload flag: $e');
    }
  }
}

/// Moves this device's data to the cloud on sign-out and brings it back on the
/// next login, so nothing personal stays on the device while signed out.
///
/// The golden rule: **local data is erased only after a cloud copy is uploaded
/// AND re-downloaded and fully parsed.** Any failure leaves the data in place.
class OffloadService {
  OffloadService({
    required DriveBackupService backup,
    required BackupService service,
    required OffloadStore flag,
    Future<void> Function()? onWipe,
  }) : _backup = backup,
       _service = service,
       _flag = flag,
       _onWipe = onWipe;

  final DriveBackupService _backup;
  final BackupService _service;
  final OffloadStore _flag;

  /// Deletes files kept outside the database (attachments), run just before
  /// the rows that point to them are erased. Best effort.
  final Future<void> Function()? _onWipe;

  /// Backs up, verifies the cloud copy, then erases local data. Returns true
  /// when the device was offloaded. Never throws and never erases data unless
  /// a verified cloud copy exists.
  Future<bool> offloadOnSignOut({
    Duration timeout = const Duration(seconds: 90),
  }) async {
    final gateway = _backup.gateway;
    if (!gateway.isConfigured) return false;
    try {
      if (await gateway.signedInEmail() == null) return false;

      // Count the live data before the upload so a truncated cloud copy is
      // caught (upload is one shot, but be sure before erasing).
      final liveRows = (await _service.snapshot()).totalRows;

      final uploaded = await _backup.backupNow().timeout(timeout);
      // Verify: re-download and fully parse the copy we just wrote.
      final verified = await _backup.fetch(uploaded);
      if (verified.totalRows < liveRows) return false; // incomplete → keep data

      // Flag first: if the app dies mid-wipe, the next login still restores
      // (restore replaces everything, so running it over leftover rows is
      // safe). Erasing without the flag set is the only outcome that could
      // strand data, so it must never happen.
      await _flag.set(true);
      try {
        await _onWipe?.call();
      } catch (e) {
        debugPrint('Offload: could not delete attachment files: $e');
      }
      await _service.clearAll();
      return true;
    } catch (e) {
      debugPrint('Offload on sign-out failed, data kept on device: $e');
      return false;
    }
  }

  /// If this device was offloaded, fetches the latest cloud backup and restores
  /// it. Returns true when data was restored. Throws [DriveException] (or
  /// another error) when the device was offloaded but the data could not be
  /// brought back — the caller must then keep the person signed out and let
  /// them retry, never imply the data is lost.
  Future<bool> restoreOnLogin() async {
    if (!await _flag.isOffloaded()) return false;
    final list = await _backup.backups();
    if (list.isEmpty) {
      // Offloaded but nothing in the cloud: do not clear the flag (so a retry
      // is still possible) and surface it.
      throw const DriveException('No backup was found in the cloud.');
    }
    final snapshot = await _backup.fetch(list.first);
    await _service.restore(snapshot);
    await _flag.set(false);
    return true;
  }
}
