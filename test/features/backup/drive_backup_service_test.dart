import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/backup/data/backup_service.dart';
import 'package:planner/features/backup/data/drive_backup_service.dart';
import 'package:planner/features/backup/data/drive_gateway.dart';
import 'package:planner/features/backup/domain/backup_snapshot.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/fake_backup_gateways.dart';
import '../../support/memory_safety_store.dart';

void main() {
  late AppDatabase db;
  late BackupService backup;
  late FakeDriveGateway gateway;
  late DriveBackupService service;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    backup = BackupService(db, MemorySafetyCopyStore());
    gateway = FakeDriveGateway(email: 'me@example.com');
    service = DriveBackupService(gateway, backup);
  });

  tearDown(() => db.close());

  test('backupNow uploads a valid, named snapshot', () async {
    await DriftTaskRepository(db).createTask(const TaskDraft(title: 'A'));

    final uploaded = await service.backupNow();

    expect(uploaded.name, startsWith('planner-backup-'));
    expect(uploaded.name, endsWith('.json'));
    final snap = backup.parse(gateway.files[uploaded.id]!.json);
    expect(snap.tasks.map((t) => t.title), ['A']);
  });

  test('keeps only the newest $driveBackupsToKeep backups', () async {
    final ids = <String>[];
    for (var i = 0; i < driveBackupsToKeep + 3; i++) {
      ids.add((await service.backupNow()).id);
    }
    final remaining = (await gateway.list()).map((b) => b.id).toList();

    expect(remaining, hasLength(driveBackupsToKeep));
    // The newest are kept, newest first.
    expect(remaining, ids.reversed.take(driveBackupsToKeep).toList());
    expect(gateway.deleted, hasLength(3));
  });

  test('a failed prune does not fail the backup', () async {
    for (var i = 0; i < driveBackupsToKeep; i++) {
      await service.backupNow();
    }
    gateway.deleteError = const DriveException('offline');

    final uploaded = await service.backupNow();

    expect(gateway.files.containsKey(uploaded.id), isTrue);
  });

  test('a failed upload surfaces the error and deletes nothing', () async {
    await service.backupNow();
    gateway.uploadError = const DriveException(
      'No connection to Google Drive.',
    );

    await expectLater(
      service.backupNow(),
      throwsA(
        isA<DriveException>().having(
          (e) => e.message,
          'message',
          contains('No connection'),
        ),
      ),
    );
    expect(gateway.deleted, isEmpty);
    expect(gateway.files, hasLength(1));
  });

  test('fetch downloads and validates without touching the data', () async {
    final repo = DriftTaskRepository(db);
    await repo.createTask(const TaskDraft(title: 'Before'));
    final uploaded = await service.backupNow();
    await repo.createTask(const TaskDraft(title: 'After'));

    final snap = await service.fetch(uploaded);

    expect(snap.tasks.map((t) => t.title), ['Before']);
    expect((await repo.watchTasks().first).map((t) => t.title).toSet(), {
      'Before',
      'After',
    }, reason: 'fetch must not restore');
  });

  test('a corrupt file in Drive is rejected with a readable message', () async {
    final uploaded = await gateway.upload(
      'x.json',
      jsonEncode({'format': 'nope'}),
    );
    await expectLater(service.fetch(uploaded), throwsA(isA<BackupException>()));
  });

  test('a backup from a newer app version is refused', () async {
    final doc = jsonDecode(await backup.exportJson()) as Map<String, dynamic>;
    doc['schemaVersion'] = db.schemaVersion + 1;
    final uploaded = await gateway.upload('x.json', jsonEncode(doc));
    await expectLater(
      service.fetch(uploaded),
      throwsA(
        isA<BackupException>().having(
          (e) => e.message,
          'message',
          contains('newer version'),
        ),
      ),
    );
  });
}
