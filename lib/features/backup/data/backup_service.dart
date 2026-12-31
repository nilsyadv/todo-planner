import 'package:intl/intl.dart';

import '../../../core/db/app_database.dart';
import '../domain/backup_snapshot.dart';
import 'safety_copy_store.dart';

class RestoreResult {
  const RestoreResult({required this.summary, required this.safetyCopy});

  final BackupSummary summary;
  final SafetyCopy safetyCopy;
}

/// Export and restore of the whole database as one JSON snapshot.
class BackupService {
  BackupService(this._db, this._safety, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final SafetyCopyStore _safety;
  final DateTime Function() _now;

  /// The current data, soft-deleted rows included.
  Future<BackupSnapshot> snapshot() async {
    // One transaction = one consistent view across all tables.
    return _db.transaction(() async {
      return BackupSnapshot(
        schemaVersion: _db.schemaVersion,
        createdAt: _now(),
        categories: await _db.select(_db.categories).get(),
        tasks: await _db.select(_db.tasks).get(),
        subtasks: await _db.select(_db.subtasks).get(),
        reminders: await _db.select(_db.reminders).get(),
        recurrenceExceptions: await _db.select(_db.recurrenceExceptions).get(),
        completions: await _db.select(_db.taskCompletions).get(),
        notes: await _db.select(_db.notes).get(),
        habits: await _db.select(_db.habits).get(),
        habitLogs: await _db.select(_db.habitLogs).get(),
        focusSessions: await _db.select(_db.focusSessions).get(),
        attachments: await _db.select(_db.attachments).get(),
        moneyEntries: await _db.select(_db.moneyEntries).get(),
        bills: await _db.select(_db.bills).get(),
        billPayments: await _db.select(_db.billPayments).get(),
        dayLogs: await _db.select(_db.dayLogs).get(),
        goals: await _db.select(_db.goals).get(),
        goalLogs: await _db.select(_db.goalLogs).get(),
        focusPlans: await _db.select(_db.focusPlans).get(),
      );
    });
  }

  Future<String> exportJson() async => (await snapshot()).encode();

  /// e.g. planner-backup-20261124-1630.json
  String suggestedFileName() =>
      'planner-backup-${DateFormat('yyyyMMdd-HHmm').format(_now())}.json';

  BackupSnapshot parse(String json) =>
      BackupSnapshot.parse(json, supportedSchemaVersion: _db.schemaVersion);

  /// Replaces ALL data with [snapshot].
  ///
  /// 1. Saves the current data as a safety copy (if that fails nothing is
  ///    replaced).
  /// 2. Deletes and re-inserts everything in one transaction: any failure
  ///    rolls back and the current data stays.
  Future<RestoreResult> restore(BackupSnapshot snapshot) async {
    final safety = await _safety.save(await exportJson());

    await _db.transaction(() async {
      await _deleteAllRows();

      await _db.batch((b) {
        b.insertAll(_db.categories, snapshot.categories);
        // Goals point to habits, tasks point to goals.
        b.insertAll(_db.habits, snapshot.habits);
        b.insertAll(_db.goals, snapshot.goals);
        b.insertAll(_db.tasks, snapshot.tasks);
        b.insertAll(_db.subtasks, snapshot.subtasks);
        b.insertAll(_db.reminders, snapshot.reminders);
        b.insertAll(_db.recurrenceExceptions, snapshot.recurrenceExceptions);
        b.insertAll(_db.taskCompletions, snapshot.completions);
        b.insertAll(_db.notes, snapshot.notes);
        b.insertAll(_db.habitLogs, snapshot.habitLogs);
        b.insertAll(_db.focusSessions, snapshot.focusSessions);
        b.insertAll(_db.attachments, snapshot.attachments);
        b.insertAll(_db.moneyEntries, snapshot.moneyEntries);
        b.insertAll(_db.bills, snapshot.bills);
        b.insertAll(_db.billPayments, snapshot.billPayments);
        b.insertAll(_db.dayLogs, snapshot.dayLogs);
        b.insertAll(_db.goalLogs, snapshot.goalLogs);
        b.insertAll(_db.focusPlans, snapshot.focusPlans);
      });
    });

    return RestoreResult(summary: snapshot.summary, safetyCopy: safety);
  }

  /// Erases every row (soft-deleted included) and reclaims the freed pages so
  /// no personal data lingers in the file. Used when offloading this device's
  /// copy to the cloud on sign-out. The caller must already hold a verified
  /// cloud backup: this does not make one.
  Future<void> clearAll() async {
    await _db.transaction(_deleteAllRows);
    // VACUUM cannot run inside a transaction; overwrite the freed pages.
    await _db.customStatement('VACUUM');
  }

  Future<void> _deleteAllRows() async {
    // Children first, parents last (foreign keys are enforced).
    await _db.delete(_db.goalLogs).go();
    await _db.delete(_db.focusPlans).go();
    await _db.delete(_db.dayLogs).go();
    await _db.delete(_db.billPayments).go();
    await _db.delete(_db.bills).go();
    await _db.delete(_db.moneyEntries).go();
    await _db.delete(_db.notes).go();
    await _db.delete(_db.attachments).go();
    await _db.delete(_db.focusSessions).go();
    await _db.delete(_db.habitLogs).go();
    await _db.delete(_db.taskCompletions).go();
    await _db.delete(_db.recurrenceExceptions).go();
    await _db.delete(_db.reminders).go();
    await _db.delete(_db.subtasks).go();
    await _db.delete(_db.tasks).go();
    await _db.delete(_db.goals).go();
    await _db.delete(_db.habits).go();
    await _db.delete(_db.categories).go();
  }
}
