import 'dart:convert';

import '../../../core/db/app_database.dart';

const backupFormat = 'planner-backup';

/// A message that is safe to show to the user.
class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What a restore would bring in. Soft-deleted rows are not counted.
class BackupSummary {
  const BackupSummary({
    required this.tasks,
    required this.categories,
    required this.createdAt,
  });

  final int tasks;
  final int categories;
  final DateTime createdAt;
}

/// Every row of every table, soft-deleted ones included, so a restore brings
/// back exactly what was there (including the trash).
///
/// File format (JSON):
/// ```
/// { "format": "planner-backup", "schemaVersion": 9, "createdAt": "ISO-8601",
///   "tables": { "categories": [...], "tasks": [...], ... } }
/// ```
/// Rows use drift's generated JSON (DateTime = epoch millis). When the
/// database schema changes, bump `schemaVersion` and add an upgrade step in
/// [BackupSnapshot.parse] so old backups stay restorable.
class BackupSnapshot {
  const BackupSnapshot({
    required this.schemaVersion,
    required this.createdAt,
    required this.categories,
    required this.tasks,
    required this.subtasks,
    required this.reminders,
    required this.recurrenceExceptions,
    required this.completions,
    this.notes = const [],
    this.habits = const [],
    this.habitLogs = const [],
    this.focusSessions = const [],
    this.attachments = const [],
    this.moneyEntries = const [],
    this.bills = const [],
    this.billPayments = const [],
    this.dayLogs = const [],
    this.goals = const [],
    this.goalLogs = const [],
    this.focusPlans = const [],
  });

  final int schemaVersion;
  final DateTime createdAt;
  final List<CategoryRow> categories;
  final List<TaskRow> tasks;
  final List<SubtaskRow> subtasks;
  final List<ReminderRow> reminders;
  final List<RecurrenceExceptionRow> recurrenceExceptions;
  final List<TaskCompletionRow> completions;

  /// Added in schema v2; older backups have none.
  final List<NoteRow> notes;

  /// Added in schema v3; older backups have none.
  final List<HabitRow> habits;
  final List<HabitLogRow> habitLogs;
  final List<FocusSessionRow> focusSessions;
  final List<AttachmentRow> attachments;

  /// Added in schema v4; older backups have none.
  final List<MoneyEntryRow> moneyEntries;
  final List<BillRow> bills;
  final List<BillPaymentRow> billPayments;

  /// Added in schema v5; older backups have none.
  final List<DayLogRow> dayLogs;

  /// Added in schema v8; older backups have none.
  final List<GoalRow> goals;
  final List<GoalLogRow> goalLogs;

  /// Added in schema v9; older backups have none.
  final List<FocusPlanRow> focusPlans;

  BackupSummary get summary => BackupSummary(
    tasks: tasks.where((t) => t.deletedAt == null).length,
    categories: categories.where((c) => c.deletedAt == null).length,
    createdAt: createdAt,
  );

  /// Every row the snapshot carries, soft-deleted included. Used to check a
  /// re-downloaded backup is complete before any local data is erased.
  int get totalRows =>
      categories.length +
      tasks.length +
      subtasks.length +
      reminders.length +
      recurrenceExceptions.length +
      completions.length +
      notes.length +
      habits.length +
      habitLogs.length +
      focusSessions.length +
      attachments.length +
      moneyEntries.length +
      bills.length +
      billPayments.length +
      dayLogs.length +
      goals.length +
      goalLogs.length +
      focusPlans.length;

  Map<String, Object?> toJson() => {
    'format': backupFormat,
    'schemaVersion': schemaVersion,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'tables': {
      'categories': [for (final r in categories) r.toJson()],
      'tasks': [for (final r in tasks) r.toJson()],
      'subtasks': [for (final r in subtasks) r.toJson()],
      'reminders': [for (final r in reminders) r.toJson()],
      'recurrenceExceptions': [
        for (final r in recurrenceExceptions) r.toJson(),
      ],
      'taskCompletions': [for (final r in completions) r.toJson()],
      'notes': [for (final r in notes) r.toJson()],
      'habits': [for (final r in habits) r.toJson()],
      'habitLogs': [for (final r in habitLogs) r.toJson()],
      'focusSessions': [for (final r in focusSessions) r.toJson()],
      'attachments': [for (final r in attachments) r.toJson()],
      'moneyEntries': [for (final r in moneyEntries) r.toJson()],
      'bills': [for (final r in bills) r.toJson()],
      'billPayments': [for (final r in billPayments) r.toJson()],
      'dayLogs': [for (final r in dayLogs) r.toJson()],
      'goals': [for (final r in goals) r.toJson()],
      'goalLogs': [for (final r in goalLogs) r.toJson()],
      'focusPlans': [for (final r in focusPlans) r.toJson()],
    },
  };

  String encode() => jsonEncode(toJson());

  /// Reads and fully validates a backup. Throws [BackupException] (never
  /// anything else) so the caller can show the message, and nothing touches
  /// the database before this succeeds.
  static BackupSnapshot parse(
    String source, {
    required int supportedSchemaVersion,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      throw const BackupException('This file is not a valid backup.');
    }
    if (decoded is! Map<String, dynamic> || decoded['format'] != backupFormat) {
      throw const BackupException('This file is not a Planner backup.');
    }

    final version = decoded['schemaVersion'];
    if (version is! int || version < 1) {
      throw const BackupException('This backup has no valid version.');
    }
    if (version > supportedSchemaVersion) {
      throw const BackupException(
        'This backup was made by a newer version of the app. '
        'Update the app and try again.',
      );
    }
    // Older versions (version < supportedSchemaVersion): upgrade the raw
    // tables map here, one step per version, before reading rows.

    final createdRaw = decoded['createdAt'];
    final created = createdRaw is String ? DateTime.tryParse(createdRaw) : null;
    if (created == null) {
      throw const BackupException('This backup has no valid date.');
    }

    final tables = decoded['tables'];
    if (tables is! Map<String, dynamic>) {
      throw const BackupException('This backup has no data.');
    }

    List<T> rows<T>(String name, T Function(Map<String, dynamic>) read) {
      final raw = tables[name];
      if (raw is! List) {
        throw BackupException('This backup is missing "$name".');
      }
      final out = <T>[];
      for (var i = 0; i < raw.length; i++) {
        try {
          out.add(read(raw[i] as Map<String, dynamic>));
        } catch (_) {
          throw BackupException(
            'This backup is damaged ($name, row ${i + 1}).',
          );
        }
      }
      return out;
    }

    final snapshot = BackupSnapshot(
      schemaVersion: version,
      createdAt: created,
      categories: rows('categories', CategoryRow.fromJson),
      tasks: rows('tasks', TaskRow.fromJson),
      subtasks: rows('subtasks', SubtaskRow.fromJson),
      reminders: rows('reminders', ReminderRow.fromJson),
      recurrenceExceptions: rows(
        'recurrenceExceptions',
        RecurrenceExceptionRow.fromJson,
      ),
      completions: rows('taskCompletions', TaskCompletionRow.fromJson),
      // v1 backups have no notes table.
      notes: tables['notes'] == null
          ? const []
          : rows('notes', NoteRow.fromJson),
      // v1 and v2 backups have no habits, focus sessions or attachments.
      habits: tables['habits'] == null
          ? const []
          : rows('habits', HabitRow.fromJson),
      habitLogs: tables['habitLogs'] == null
          ? const []
          : rows('habitLogs', HabitLogRow.fromJson),
      focusSessions: tables['focusSessions'] == null
          ? const []
          : rows('focusSessions', FocusSessionRow.fromJson),
      attachments: tables['attachments'] == null
          ? const []
          : rows('attachments', AttachmentRow.fromJson),
      // v1-v3 backups have no money tables.
      moneyEntries: tables['moneyEntries'] == null
          ? const []
          : rows('moneyEntries', MoneyEntryRow.fromJson),
      bills: tables['bills'] == null
          ? const []
          : rows('bills', BillRow.fromJson),
      billPayments: tables['billPayments'] == null
          ? const []
          : rows('billPayments', BillPaymentRow.fromJson),
      // v1-v4 backups have no day logs.
      dayLogs: tables['dayLogs'] == null
          ? const []
          : rows('dayLogs', DayLogRow.fromJson),
      // v1-v7 backups have no goals (and tasks without a goal).
      goals: tables['goals'] == null
          ? const []
          : rows('goals', GoalRow.fromJson),
      goalLogs: tables['goalLogs'] == null
          ? const []
          : rows('goalLogs', GoalLogRow.fromJson),
      // v1-v8 backups have no focus plans (and sessions without a length).
      focusPlans: tables['focusPlans'] == null
          ? const []
          : rows('focusPlans', FocusPlanRow.fromJson),
    );
    snapshot._checkIntegrity();
    return snapshot;
  }

  /// Unique ids and no dangling references, so the restore transaction
  /// cannot fail halfway on foreign keys.
  void _checkIntegrity() {
    Set<String> ids(String table, Iterable<String> all) {
      final set = <String>{};
      for (final id in all) {
        if (!set.add(id)) {
          throw BackupException(
            'This backup is damaged (duplicate id in $table).',
          );
        }
      }
      return set;
    }

    final categoryIds = ids('categories', categories.map((r) => r.id));
    final taskIds = ids('tasks', tasks.map((r) => r.id));
    ids('subtasks', subtasks.map((r) => r.id));
    ids('reminders', reminders.map((r) => r.id));
    ids('recurrenceExceptions', recurrenceExceptions.map((r) => r.id));
    ids('taskCompletions', completions.map((r) => r.id));
    ids('notes', notes.map((r) => r.id));
    final habitIds = ids('habits', habits.map((r) => r.id));
    ids('habitLogs', habitLogs.map((r) => r.id));
    ids('focusSessions', focusSessions.map((r) => r.id));
    ids('attachments', attachments.map((r) => r.id));
    ids('moneyEntries', moneyEntries.map((r) => r.id));
    final billIds = ids('bills', bills.map((r) => r.id));
    ids('billPayments', billPayments.map((r) => r.id));
    ids('dayLogs', dayLogs.map((r) => r.id));
    final goalIds = ids('goals', goals.map((r) => r.id));
    ids('goalLogs', goalLogs.map((r) => r.id));
    ids('focusPlans', focusPlans.map((r) => r.id));

    void need(bool ok, String what) {
      if (!ok) throw BackupException('This backup is damaged ($what).');
    }

    for (final t in tasks) {
      need(
        t.categoryId == null || categoryIds.contains(t.categoryId),
        'a task points to a missing category',
      );
      need(
        t.goalId == null || goalIds.contains(t.goalId),
        'a task points to a missing goal',
      );
    }
    for (final r in subtasks) {
      need(taskIds.contains(r.taskId), 'a subtask has no task');
    }
    for (final r in reminders) {
      need(taskIds.contains(r.taskId), 'a reminder has no task');
    }
    for (final r in recurrenceExceptions) {
      need(taskIds.contains(r.taskId), 'a skipped occurrence has no task');
    }
    for (final r in completions) {
      need(taskIds.contains(r.taskId), 'a completion has no task');
    }
    for (final r in habitLogs) {
      need(habitIds.contains(r.habitId), 'a habit log has no habit');
    }
    for (final r in focusSessions) {
      need(
        r.taskId == null || taskIds.contains(r.taskId),
        'a focus session points to a missing task',
      );
    }
    for (final r in attachments) {
      need(taskIds.contains(r.taskId), 'an attachment has no task');
    }
    for (final r in billPayments) {
      need(billIds.contains(r.billId), 'a bill payment has no bill');
    }
    for (final r in goals) {
      need(
        r.habitId == null || habitIds.contains(r.habitId),
        'a goal points to a missing habit',
      );
    }
    for (final r in focusPlans) {
      need(taskIds.contains(r.taskId), 'a focus plan has no task');
    }
    for (final r in goalLogs) {
      need(goalIds.contains(r.goalId), 'a goal entry has no goal');
    }
  }
}
