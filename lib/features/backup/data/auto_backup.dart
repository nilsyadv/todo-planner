import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'drive_backup_service.dart';
import 'drive_gateway.dart';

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

/// Backs up to the connected cloud when the person leaves: the app goes to
/// the background or closes, or they sign out. Silent: it never interrupts;
/// the Backup screen shows the result. One backup is kept in the cloud.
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

  /// Leaving and coming back quickly must not upload again and again.
  static const attemptGap = Duration(minutes: 1);

  DriveGateway get _gateway => backup.gateway;

  /// True when a backup was made. [force] (sign out) ignores the gap.
  /// Never throws: a failure is stored for the Backup screen.
  Future<bool> backupNow({
    bool force = false,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    if (_running || !_gateway.isConfigured) return false;
    final now = _now();
    final tried = _lastAttempt;
    if (!force && tried != null && now.difference(tried) < attemptGap) {
      return false;
    }
    _running = true;
    _lastAttempt = now;
    try {
      final email = await _gateway.signedInEmail();
      if (email == null) return false; // no cloud account to back up to
      await backup.backupNow().timeout(timeout);
      await store.saveSuccess(now);
      return true;
    } on DriveException catch (e) {
      await store.saveError(e.message);
      return false;
    } on TimeoutException {
      await store.saveError('Backup took too long. It will retry next time.');
      return false;
    } catch (e) {
      await store.saveError('$e');
      return false;
    } finally {
      _running = false;
    }
  }
}
