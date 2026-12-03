import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'drive_backup_service.dart';
import 'drive_gateway.dart';

/// How often an automatic backup is due.
const autoBackupInterval = Duration(hours: 2);

/// When the last automatic backup ran, and why the last attempt failed.
abstract interface class AutoBackupStore {
  Future<DateTime?> lastSuccess();
  Future<String?> lastError();
  Future<void> saveSuccess(DateTime at);
  Future<void> saveError(String message);
}

class PrefsAutoBackupStore implements AutoBackupStore {
  PrefsAutoBackupStore({this.prefix = ''});

  final String prefix;
  String get _okKey => '${prefix}backup.auto.last';
  String get _errKey => '${prefix}backup.auto.error';

  @override
  Future<DateTime?> lastSuccess() async {
    try {
      final ms = (await SharedPreferences.getInstance()).getInt(_okKey);
      return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> lastError() async {
    try {
      return (await SharedPreferences.getInstance()).getString(_errKey);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveSuccess(DateTime at) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_okKey, at.millisecondsSinceEpoch);
      await p.remove(_errKey);
    } catch (e) {
      debugPrint('Could not save auto-backup time: $e');
    }
  }

  @override
  Future<void> saveError(String message) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_errKey, message);
    } catch (_) {}
  }
}

/// Backs up to the connected cloud (Google Drive or OneDrive) every
/// [autoBackupInterval]. Runs while the app is open, and catches up when it is
/// opened or resumed after a longer gap. Silent: it never interrupts the user;
/// the Backup screen shows the result.
class AutoBackupService {
  AutoBackupService({
    required this.backup,
    required this.store,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final DriveBackupService backup;
  final AutoBackupStore store;
  final DateTime Function() _now;
  bool _running = false;
  DateTime? _lastAttempt;

  /// Minimum gap between attempts. Google's silent sign-in can show a system
  /// popup; that pauses/resumes the app, and a resume triggers a new attempt.
  /// Without this gap the popup would reopen forever.
  static const attemptGap = Duration(minutes: 10);

  DriveGateway get _gateway => backup.gateway;

  /// True when a backup was made.
  Future<bool> runIfDue() async {
    if (_running || !_gateway.isConfigured) return false;
    final now = _now();
    final tried = _lastAttempt;
    if (tried != null && now.difference(tried) < attemptGap) return false;
    // Not due yet: do not touch Google at all.
    final last = await store.lastSuccess();
    if (last != null && now.difference(last) < autoBackupInterval) {
      return false;
    }
    _running = true;
    _lastAttempt = now;
    try {
      final email = await _gateway.signedInEmail();
      if (email == null) return false; // cloud not connected yet
      await backup.backupNow();
      await store.saveSuccess(now);
      return true;
    } on DriveException catch (e) {
      await store.saveError(e.message);
      return false;
    } catch (e) {
      await store.saveError('$e');
      return false;
    } finally {
      _running = false;
    }
  }
}
