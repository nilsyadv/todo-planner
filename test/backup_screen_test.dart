import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/drawer_nav.dart';

import 'package:planner/features/auth/presentation/auth_providers.dart';

import 'support/fake_auth.dart';

import 'package:material_ui/material_ui.dart';
import 'package:planner/app.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/core/notifications/notification_providers.dart';
import 'package:planner/core/providers/database_provider.dart';
import 'package:planner/features/backup/data/backup_service.dart';
import 'package:planner/features/backup/data/drive_gateway.dart';
import 'package:planner/features/backup/presentation/backup_providers.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:planner/features/widget/presentation/widget_providers.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import 'support/fake_backup_gateways.dart';
import 'support/fake_scheduler.dart';
import 'support/fake_widget_gateway.dart';
import 'support/memory_safety_store.dart';

void main() {
  setUpAll(() {
    tz_data.initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;
  late DriftTaskRepository repo;
  late FakeBackupFileGateway files;
  late FakeDriveGateway drive;
  late MemorySafetyCopyStore safety;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftTaskRepository(db);
    files = FakeBackupFileGateway();
    drive = FakeDriveGateway();
    safety = MemorySafetyCopyStore();
  });

  /// A backup file made by "another phone" holding [titles].
  Future<String> backupOf(List<String> titles) async {
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    final otherRepo = DriftTaskRepository(other);
    for (final t in titles) {
      await otherRepo.createTask(TaskDraft(title: t));
    }
    return BackupService(other, MemorySafetyCopyStore()).exportJson();
  }

  Future<void> openBackupScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountStoreProvider.overrideWithValue(
            MemoryAccountStore(testAccount),
          ),
          appDatabaseProvider.overrideWithValue(db),
          reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
          widgetGatewayProvider.overrideWithValue(FakeWidgetGateway()),
          backupFileGatewayProvider.overrideWithValue(files),
          driveGatewayProvider.overrideWithValue(drive),
          safetyCopyStoreProvider.overrideWithValue(safety),
        ],
        child: const PlannerApp(),
      ),
    );
    await tester.pumpAndSettle();
    await openFromDrawer(tester, 'Backup & restore');
  }

  Future<void> shutDown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    // Not pumpAndSettle: the message popup closes itself after 2 s.
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<List<String>> titles() async =>
      (await repo.watchTasks().first).map((t) => t.title).toList();

  group('backup file', () {
    testWidgets('export saves the whole database as JSON', (tester) async {
      await repo.createTask(const TaskDraft(title: 'Buy milk'));
      await openBackupScreen(tester);

      await tapText(tester, 'Export to file');

      expect(files.saved, hasLength(1));
      expect(
        files.saved.single.name,
        matches(r'^planner-backup-\d{8}-\d{4}\.json$'),
      );
      expect(files.saved.single.json, contains('Buy milk'));
      expect(find.text('Backup saved.'), findsOneWidget);
      await shutDown(tester);
    });

    testWidgets('cancelling the save dialog shows nothing', (tester) async {
      files.saveResult = false;
      await openBackupScreen(tester);
      await tapText(tester, 'Export to file');
      expect(find.text('Backup saved.'), findsNothing);
      await shutDown(tester);
    });

    testWidgets('import asks first, then replaces the data', (tester) async {
      await repo.createTask(const TaskDraft(title: 'Old task'));
      files.pickResult = await backupOf(['From backup']);
      await openBackupScreen(tester);

      await tapText(tester, 'Import from file');
      expect(find.text('Replace all data?'), findsOneWidget);
      expect(find.textContaining('1 task,'), findsOneWidget);
      expect(await titles(), ['Old task'], reason: 'not replaced yet');

      await tapText(tester, 'Replace');

      expect(await titles(), ['From backup']);
      expect(find.text('Restored 1 task.'), findsOneWidget);
      // The previous data can be brought back.
      expect(find.text('Undo a restore'), findsOneWidget);
      expect(safety.files.values.single, contains('Old task'));
      await shutDown(tester);
    });

    testWidgets('cancelling the confirmation changes nothing', (tester) async {
      await repo.createTask(const TaskDraft(title: 'Old task'));
      files.pickResult = await backupOf(['From backup']);
      await openBackupScreen(tester);

      await tapText(tester, 'Import from file');
      await tapText(tester, 'Cancel');

      expect(await titles(), ['Old task']);
      expect(safety.files, isEmpty);
      await shutDown(tester);
    });

    testWidgets('a file that is not a backup is refused with a message', (
      tester,
    ) async {
      await repo.createTask(const TaskDraft(title: 'Old task'));
      files.pickResult = '{"hello": 1}';
      await openBackupScreen(tester);

      await tapText(tester, 'Import from file');

      expect(find.text('This file is not a Planner backup.'), findsOneWidget);
      expect(find.text('Replace all data?'), findsNothing);
      expect(await titles(), ['Old task']);
      await shutDown(tester);
    });

    testWidgets('cancelling the file picker does nothing', (tester) async {
      files.pickResult = null;
      await openBackupScreen(tester);
      await tapText(tester, 'Import from file');
      expect(find.text('Replace all data?'), findsNothing);
      await shutDown(tester);
    });

    testWidgets('undoing a restore from its safety copy', (tester) async {
      await repo.createTask(const TaskDraft(title: 'Old task'));
      files.pickResult = await backupOf(['From backup']);
      await openBackupScreen(tester);
      await tapText(tester, 'Import from file');
      await tapText(tester, 'Replace');
      expect(await titles(), ['From backup']);
      await tester.pump(const Duration(seconds: 3)); // popup closes itself
      await tester.pumpAndSettle();

      // Restore the safety copy.
      await tester.tap(find.widgetWithText(TextButton, 'Restore'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Replace');

      expect(await titles(), ['Old task']);
      await shutDown(tester);
    });
  });

  group('Google Drive', () {
    testWidgets('explains itself when the build has no OAuth client', (
      tester,
    ) async {
      drive.isConfigured = false;
      await openBackupScreen(tester);
      expect(find.text('Not set up in this build'), findsOneWidget);
      expect(find.text('Connect Google Drive'), findsNothing);
      await shutDown(tester);
    });

    testWidgets('sign in, back up, then restore', (tester) async {
      await repo.createTask(const TaskDraft(title: 'Task A'));
      await openBackupScreen(tester);

      expect(find.text('Connect Google Drive'), findsOneWidget);
      await tapText(tester, 'Connect Google Drive');
      expect(find.text('me@example.com'), findsOneWidget);
      expect(find.text('No backups yet'), findsOneWidget);

      await tapText(tester, 'Back up now');
      expect(find.text('Backed up to Google Drive.'), findsOneWidget);
      expect(drive.files, hasLength(1));
      expect(find.textContaining('Last backup:'), findsOneWidget);

      // Change data, then restore the Drive copy.
      await repo.createTask(const TaskDraft(title: 'Task B'));
      await tester.pump(const Duration(seconds: 3)); // popup closes itself
      await tester.pumpAndSettle();
      await tapText(tester, 'Restore from Google Drive');
      expect(find.text('Restore from Google Drive'), findsWidgets);
      await tester.tap(find.byType(SimpleDialogOption).first);
      await tester.pumpAndSettle();
      expect(find.text('Replace all data?'), findsOneWidget);
      await tapText(tester, 'Replace');

      expect(await titles(), ['Task A']);
      await shutDown(tester);
    });

    testWidgets('already signed in on open', (tester) async {
      drive.email = 'me@example.com';
      await openBackupScreen(tester);
      expect(find.text('me@example.com'), findsOneWidget);
      expect(find.text('Back up now'), findsOneWidget);
      await shutDown(tester);
    });

    testWidgets('restore with no backups says so', (tester) async {
      drive.email = 'me@example.com';
      await openBackupScreen(tester);
      await tapText(tester, 'Restore from Google Drive');
      expect(find.text('No backups in Google Drive yet.'), findsOneWidget);
      await shutDown(tester);
    });

    testWidgets('sign-in failure shows the reason', (tester) async {
      drive.signInError = const DriveException(
        'Google sign-in is not configured correctly for this build.',
      );
      await openBackupScreen(tester);
      await tapText(tester, 'Connect Google Drive');
      expect(find.textContaining('not configured correctly'), findsOneWidget);
      expect(find.text('Connect Google Drive'), findsOneWidget);
      await shutDown(tester);
    });

    testWidgets('upload failure shows the reason', (tester) async {
      drive.email = 'me@example.com';
      drive.uploadError = const DriveException(
        'No connection to Google Drive.',
      );
      await openBackupScreen(tester);
      await tapText(tester, 'Back up now');
      expect(find.text('No connection to Google Drive.'), findsOneWidget);
      await shutDown(tester);
    });

    testWidgets('sign out', (tester) async {
      drive.email = 'me@example.com';
      await openBackupScreen(tester);
      await tapText(tester, 'Sign out');
      expect(find.text('Connect Google Drive'), findsOneWidget);
      expect(find.text('me@example.com'), findsNothing);
      await shutDown(tester);
    });
  });
}
