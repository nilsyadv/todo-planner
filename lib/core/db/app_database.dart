import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Categories,
    Tasks,
    Subtasks,
    Reminders,
    RecurrenceExceptions,
    TaskCompletions,
    Notes,
    Habits,
    HabitLogs,
    FocusSessions,
    Attachments,
    MoneyEntries,
    Bills,
    BillPayments,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// The home widget completes tasks from a background Flutter engine while
  /// the app may be open too. Sharing one connection across isolates keeps
  /// both in sync (otherwise the open app would not see the widget's writes).
  AppDatabase([QueryExecutor? executor, String name = 'planner'])
    : super(
        executor ??
            driftDatabase(
              name: name,
              native: const DriftNativeOptions(shareAcrossIsolates: true),
            ),
      );

  /// Bump on every schema change and add a step in [migration.onUpgrade].
  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _seedCategories();
    },
    onUpgrade: (m, from, to) async {
      // v2: notes.
      if (from < 2) await m.createTable(notes);
      // v3: habits, focus sessions, attachments.
      if (from < 3) {
        await m.createTable(habits);
        await m.createTable(habitLogs);
        await m.createTable(focusSessions);
        await m.createTable(attachments);
      }
      // v4: money (expenses, income, monthly bills).
      if (from < 4) {
        await m.createTable(moneyEntries);
        await m.createTable(bills);
        await m.createTable(billPayments);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _seedCategories() async {
    const uuid = Uuid();
    final now = DateTime.now();
    const defaults = [
      ('Personal', 0xFF1E88E5),
      ('Work', 0xFFFB8C00),
      ('Study', 0xFF43A047),
    ];
    for (var i = 0; i < defaults.length; i++) {
      await into(categories).insert(
        CategoriesCompanion.insert(
          id: uuid.v4(),
          createdAt: now,
          updatedAt: now,
          name: defaults[i].$1,
          colorValue: defaults[i].$2,
          sortOrder: Value(i),
        ),
      );
    }
  }
}
