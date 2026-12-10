import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/backup/data/auto_backup.dart';
import 'package:planner/features/backup/data/backup_service.dart';
import 'package:planner/features/backup/data/drive_backup_service.dart';
import 'package:planner/features/backup/data/drive_gateway.dart';
import 'package:drift/native.dart';
import 'package:planner/core/db/app_database.dart';

import '../../support/fake_backup_gateways.dart';
import '../../support/memory_safety_store.dart';

class _MemStore implements AutoBackupStore {
  DateTime? ok;
  String? err;
  @override
  Future<DateTime?> lastSuccess() async => ok;
  @override
  Future<String?> lastError() async => err;
  @override
  Future<void> saveSuccess(DateTime at) async {
    ok = at;
    err = null;
  }

  @override
  Future<void> saveError(String m) async => err = m;
}

void main() {
  late AppDatabase db;
  late FakeDriveGateway gateway;
  late _MemStore store;
  var now = DateTime(2026, 6, 1, 10);

  AutoBackupService service() => AutoBackupService(
    backup: DriveBackupService(
      gateway,
      BackupService(db, MemorySafetyCopyStore()),
    ),
    store: store,
    clock: () => now,
  );

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    gateway = FakeDriveGateway(email: 'me@example.com');
    store = _MemStore();
    now = DateTime(2026, 6, 1, 10);
  });
  tearDown(() => db.close());

  test('backing up keeps exactly one file in the cloud', () async {
    final s = service();
    expect(await s.backupNow(force: true), isTrue);
    expect(gateway.files, hasLength(1));
    final first = gateway.files.keys.single;

    expect(await s.backupNow(force: true), isTrue);
    expect(gateway.files, hasLength(1), reason: 'the older one is replaced');
    expect(gateway.files.keys.single, isNot(first));
    expect(gateway.deleted, contains(first));
  });

  test('leaving again within a minute does not upload again', () async {
    final s = service();
    expect(await s.backupNow(), isTrue);
    now = now.add(const Duration(seconds: 30));
    expect(await s.backupNow(), isFalse);
    now = now.add(AutoBackupService.attemptGap);
    expect(await s.backupNow(), isTrue);
  });

  test('sign-out backs up even right after a backup', () async {
    final s = service();
    expect(await s.backupNow(), isTrue);
    expect(await s.backupNow(force: true), isTrue);
  });

  test('does nothing when no cloud account or set up', () async {
    gateway.email = null;
    expect(await service().backupNow(), isFalse);
    gateway.email = 'me@example.com';
    gateway.isConfigured = false;
    expect(await service().backupNow(force: true), isFalse);
    expect(gateway.files, isEmpty);
  });

  test('a failure is remembered and never thrown', () async {
    gateway.uploadError = const DriveException(
      'No connection to Google Drive.',
    );
    final s = service();
    expect(await s.backupNow(force: true), isFalse);
    expect(store.err, contains('No connection'));
    expect(store.ok, isNull);

    gateway.uploadError = null;
    expect(await s.backupNow(force: true), isTrue);
    expect(store.err, isNull);
  });
}
