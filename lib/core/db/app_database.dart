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
    DayLogs,
    Goals,
    GoalLogs,
    FocusPlans,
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
  int get schemaVersion => 9;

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
      // v5: day logs (water, wake-up time, bedtime).
      if (from < 5) {
        await m.createTable(dayLogs); // already has the v6 mood column
      } else if (from < 6) {
        await m.addColumn(dayLogs, dayLogs.mood);
      }
      if (from < 7) {
        // Water goal is now 3 L (12 glasses); 8 was the old untouched default.
        await customStatement(
          'UPDATE day_logs SET water_goal = 12 WHERE water_goal = 8',
        );
      }
      // v8: monthly goals; a task can be a step of one.
      if (from < 8) {
        await m.createTable(goals);
        await m.createTable(goalLogs);
        // Upgrades do not create indexes by themselves.
        await m.createIndex(idxGoalsMonth);
        await m.createIndex(idxGoalLogsGoal);
        await m.addColumn(tasks, tasks.goalId);
      }
      // v9: planned focus blocks per day, and the length each one was set to.
      if (from < 9) {
        await m.createTable(focusPlans);
        await m.createIndex(idxFocusPlansDay);
        // Before v3 the table was just created above, with the column.
        if (from >= 3) {
          await m.addColumn(focusSessions, focusSessions.plannedSeconds);
        }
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
