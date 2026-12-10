import 'package:drift/drift.dart';

/// Columns shared by every table: UUID id, audit timestamps, soft delete.
mixin BaseColumns on Table {
  TextColumn get id => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CategoryRow')
class Categories extends Table with BaseColumns {
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get colorValue => integer()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

@DataClassName('TaskRow')
class Tasks extends Table with BaseColumns {
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get notes => text().nullable()();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();

  /// 0 none, 1 low, 2 medium, 3 high.
  IntColumn get priority => integer().withDefault(const Constant(0))();
  BoolColumn get isStarred => boolean().withDefault(const Constant(false))();
  BoolColumn get isDone => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();

  /// Due instant. For date-only tasks (hasDueTime == false) this is local midnight.
  DateTimeColumn get dueAt => dateTime().nullable()();
  BoolColumn get hasDueTime => boolean().withDefault(const Constant(false))();

  /// Stage 2: RFC 5545 RRULE string + IANA timezone id. Unused in Stage 1.
  TextColumn get rrule => text().nullable()();
  TextColumn get timezone => text().nullable()();
}

@DataClassName('SubtaskRow')
@TableIndex(name: 'idx_subtasks_task', columns: {#taskId})
class Subtasks extends Table with BaseColumns {
  TextColumn get taskId => text().references(Tasks, #id)();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  BoolColumn get isDone => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Stage 2: one row per reminder of a task. Unused in Stage 1.
@DataClassName('ReminderRow')
@TableIndex(name: 'idx_reminders_task', columns: {#taskId})
class Reminders extends Table with BaseColumns {
  TextColumn get taskId => text().references(Tasks, #id)();

  /// Minutes before dueAt (0 = at due time).
  IntColumn get offsetMinutes => integer().withDefault(const Constant(0))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
}

/// Stage 2: per-occurrence overrides of a recurring task (skip / modify).
@DataClassName('RecurrenceExceptionRow')
@TableIndex(name: 'idx_rec_exc_task', columns: {#taskId})
class RecurrenceExceptions extends Table with BaseColumns {
  TextColumn get taskId => text().references(Tasks, #id)();
  DateTimeColumn get occurrenceDate => dateTime()();

  /// 'skipped' or 'modified'.
  TextColumn get kind => text()();
  TextColumn get overrideJson => text().nullable()();
}

/// Stage 2: one row per completed occurrence of a recurring task.
@DataClassName('TaskCompletionRow')
@TableIndex(name: 'idx_completions_task', columns: {#taskId})
class TaskCompletions extends Table with BaseColumns {
  TextColumn get taskId => text().references(Tasks, #id)();
  DateTimeColumn get occurrenceDate => dateTime()();
  DateTimeColumn get completedAt => dateTime()();
}

/// Free-form notes (schema v2).
@DataClassName('NoteRow')
class Notes extends Table with BaseColumns {
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();

  /// ARGB color of the card; null = the theme's card color.
  IntColumn get colorValue => integer().nullable()();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
}

/// A habit done on chosen weekdays (schema v3).
@DataClassName('HabitRow')
class Habits extends Table with BaseColumns {
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get colorValue => integer()();

  /// Weekdays the habit counts on: bit 0 = Monday ... bit 6 = Sunday.
  IntColumn get weekdays => integer().withDefault(const Constant(127))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// One row per habit per day it was done (soft deleted when unticked).
@DataClassName('HabitLogRow')
class HabitLogs extends Table with BaseColumns {
  TextColumn get habitId => text().references(Habits, #id)();

  /// Local day as yyyy-MM-dd.
  TextColumn get day => text().withLength(min: 10, max: 10)();
}

/// A finished focus (Pomodoro) block, optionally for one task.
@DataClassName('FocusSessionRow')
class FocusSessions extends Table with BaseColumns {
  TextColumn get taskId => text().nullable().references(Tasks, #id)();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get seconds => integer()();
}

/// A photo or file kept with a task. The file itself lives in the app's
/// private folder; backups hold this row, not the file.
@DataClassName('AttachmentRow')
class Attachments extends Table with BaseColumns {
  TextColumn get taskId => text().references(Tasks, #id)();
  TextColumn get name => text()();
  TextColumn get path => text()();

  /// 'image' or 'file'.
  TextColumn get kind => text().withDefault(const Constant('file'))();
  IntColumn get sizeBytes => integer().withDefault(const Constant(0))();
}

/// One expense or one income (schema v4). Amounts are whole cents.
@DataClassName('MoneyEntryRow')
@TableIndex(name: 'idx_money_day', columns: {#day})
class MoneyEntries extends Table with BaseColumns {
  /// 'expense' or 'income'.
  TextColumn get kind => text()();
  TextColumn get title => text().withDefault(const Constant(''))();
  IntColumn get amountCents => integer()();

  /// Expense category id (see `moneyCategories`); null for income.
  TextColumn get category => text().nullable()();

  /// Local day as yyyy-MM-dd.
  TextColumn get day => text().withLength(min: 10, max: 10)();
}

/// A bill that comes back every month (rent, phone, ...).
@DataClassName('BillRow')
class Bills extends Table with BaseColumns {
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get amountCents => integer()();

  /// Day of the month it is due, 1-31 (short months use their last day).
  IntColumn get dueDay => integer().withDefault(const Constant(1))();
  TextColumn get category => text().nullable()();
}

/// A bill paid in one month; soft deleted when it is un-ticked.
@DataClassName('BillPaymentRow')
@TableIndex(name: 'idx_bill_payments_bill', columns: {#billId})
class BillPayments extends Table with BaseColumns {
  TextColumn get billId => text().references(Bills, #id)();

  /// yyyy-MM
  TextColumn get month => text().withLength(min: 7, max: 7)();
  IntColumn get amountCents => integer()();
}
