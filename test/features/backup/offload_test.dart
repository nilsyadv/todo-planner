import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/backup/data/backup_service.dart';
import 'package:planner/features/backup/data/drive_backup_service.dart';
import 'package:planner/features/backup/data/drive_gateway.dart';
import 'package:planner/features/backup/data/offload.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/fake_backup_gateways.dart';
import '../../support/memory_safety_store.dart';

class _MemoryOffloadStore implements OffloadStore {
  bool value = false;
  @override
  Future<bool> isOffloaded() async => value;
  @override
  Future<void> set(bool v) async => value = v;
}

void main() {
  late AppDatabase db;
  late BackupService backup;
  late FakeDriveGateway gateway;
  late DriveBackupService drive;
  late _MemoryOffloadStore flag;
  var wiped = 0;

  OffloadService makeService() => OffloadService(
    backup: drive,
    service: backup,
    flag: flag,
    onWipe: () async => wiped++,
  );

  Future<int> taskCount() async =>
      (await DriftTaskRepository(db).watchTasks().first).length;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    backup = BackupService(db, MemorySafetyCopyStore());
    gateway = FakeDriveGateway(email: 'me@example.com');
    drive = DriveBackupService(gateway, backup);
    flag = _MemoryOffloadStore();
    wiped = 0;
  });

  tearDown(() => db.close());

  group('offloadOnSignOut', () {
    test('backs up, verifies, then erases local data', () async {
      await DriftTaskRepository(db).createTask(const TaskDraft(title: 'A'));

      final ok = await makeService().offloadOnSignOut();

      expect(ok, isTrue);
      expect(flag.value, isTrue, reason: 'flag set so login restores');
      expect(wiped, 1, reason: 'attachment files wiped');
      expect(await taskCount(), 0, reason: 'local data erased');
      // The cloud holds a complete, parseable copy.
      final cloud = await drive.backups();
      expect(cloud, hasLength(1));
      expect(
        backup.parse(gateway.files[cloud.first.id]!.json).tasks,
        hasLength(1),
      );
    });

    test('does nothing when there is no cloud account', () async {
      await DriftTaskRepository(db).createTask(const TaskDraft(title: 'A'));
      gateway.email = null;

      final ok = await makeService().offloadOnSignOut();

      expect(ok, isFalse);
      expect(flag.value, isFalse);
      expect(await taskCount(), 1, reason: 'data kept: nowhere to back up');
    });

    test('keeps data when the upload fails', () async {
      await DriftTaskRepository(db).createTask(const TaskDraft(title: 'A'));
      gateway.uploadError = const DriveException('offline');

      final ok = await makeService().offloadOnSignOut();

      expect(ok, isFalse);
      expect(flag.value, isFalse);
      expect(await taskCount(), 1, reason: 'never erase without a safe copy');
    });

    test('keeps data when the cloud copy cannot be verified', () async {
      await DriftTaskRepository(db).createTask(const TaskDraft(title: 'A'));
      // A gateway that uploads but returns a corrupt body on download.
      final corrupt = _CorruptDownloadGateway(email: 'me@example.com');
      drive = DriveBackupService(corrupt, backup);

      final ok = await makeService().offloadOnSignOut();

      expect(ok, isFalse);
      expect(flag.value, isFalse);
      expect(await taskCount(), 1, reason: 'verify failed → keep data');
    });
  });

  group('restoreOnLogin', () {
    test('does nothing when the device was not offloaded', () async {
      flag.value = false;
      expect(await makeService().restoreOnLogin(), isFalse);
    });

    test('restores the latest cloud backup and clears the flag', () async {
      // Offload one task, which erases local data and sets the flag.
      await DriftTaskRepository(db).createTask(const TaskDraft(title: 'A'));
      await makeService().offloadOnSignOut();
      expect(await taskCount(), 0);

      final restored = await makeService().restoreOnLogin();

      expect(restored, isTrue);
      expect(flag.value, isFalse);
      expect(await taskCount(), 1, reason: 'data came back from the cloud');
    });

    test(
      'throws (does not clear the flag) when the cloud copy is gone',
      () async {
        flag.value = true; // offloaded, but the cloud is empty
        await expectLater(
          makeService().restoreOnLogin(),
          throwsA(isA<DriveException>()),
        );
        expect(
          flag.value,
          isTrue,
          reason: 'keep the flag so a retry still works',
        );
      },
    );
  });
}

/// Uploads normally but hands back a corrupt body on download, so the
/// verify step (re-download + parse) fails.
class _CorruptDownloadGateway extends FakeDriveGateway {
  _CorruptDownloadGateway({super.email});

  @override
  Future<String> download(String id) async => 'not json at all';
}
