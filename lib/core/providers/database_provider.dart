import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../db/app_database.dart';
import '../tenancy/tenant_providers.dart';

part 'database_provider.g.dart';

/// The database of the user on screen. Signing in as someone else (or out)
/// closes it and opens theirs; everything that watches it follows.
@Riverpod(keepAlive: true)
AppDatabase appDatabase(Ref ref) {
  final tenant = ref.watch(currentTenantProvider);
  ref.read(tenantRegistryProvider).setActive(tenant);
  // Nobody signed in: an empty throw-away database, never a user's file.
  final db = tenant == null
      ? AppDatabase(NativeDatabase.memory())
      : AppDatabase(null, tenant.dbName);
  ref.onDispose(() {
    // Screens still listening to this user's queries detach in the same
    // frame; closing at once can trip drift's stream bookkeeping. Close a
    // moment later, and never let a close error escape.
    Timer(const Duration(milliseconds: 400), () async {
      try {
        await db.close();
      } catch (e) {
        debugPrint('Closing the previous database: $e');
      }
    });
  });
  return db;
}
