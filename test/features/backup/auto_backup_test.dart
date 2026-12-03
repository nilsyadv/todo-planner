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

  test('first run backs up, then waits two hours', () async {
    final s = service();
    expect(await s.runIfDue(), isTrue);
    expect(gateway.files, hasLength(1));

    now = now.add(const Duration(hours: 1, minutes: 59));
    expect(await s.runIfDue(), isFalse);
    expect(gateway.files, hasLength(1));

    now = now.add(const Duration(minutes: 2));
    expect(await s.runIfDue(), isTrue);
    expect(gateway.files, hasLength(2));
  });

  test('does nothing when no cloud is connected or set up', () async {
    gateway.email = null;
    expect(await service().runIfDue(), isFalse);
    gateway.email = 'me@example.com';
    gateway.isConfigured = false;
    expect(await service().runIfDue(), isFalse);
    expect(gateway.files, isEmpty);
  });

  test('a failure is remembered and retried at the next check', () async {
    gateway.uploadError = const DriveException(
      'No connection to Google Drive.',
    );
    final s = service();
    expect(await s.runIfDue(), isFalse);
    expect(store.err, contains('No connection'));
    expect(store.ok, isNull);

    // Too soon: no new attempt (Google's popup must not reopen in a loop).
    gateway.uploadError = null;
    expect(await s.runIfDue(), isFalse);

    now = now.add(AutoBackupService.attemptGap);
    expect(await s.runIfDue(), isTrue);
    expect(store.err, isNull);
  });
}
