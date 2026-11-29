import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/tenancy/tenant.dart';
import 'package:planner/features/auth/domain/account.dart';
import 'package:planner/features/settings/data/app_settings_store.dart';
import 'package:planner/features/settings/domain/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_app.dart';

Account acct(AuthProvider p, String email) =>
    Account(provider: p, email: email, name: 'X');

void main() {
  setUpAll(TestApp.setUpAll);

  group('tenant key', () {
    test('same person, same key (case-insensitive); others differ', () {
      final a = acct(AuthProvider.google, 'Olivia@Example.com').tenantKey;
      expect(a, acct(AuthProvider.google, 'olivia@example.com').tenantKey);
      expect(a, isNot(acct(AuthProvider.google, 'sam@example.com').tenantKey));
      expect(
        a,
        isNot(acct(AuthProvider.microsoft, 'olivia@example.com').tenantKey),
        reason: 'a different provider is a different account',
      );
      expect(a, matches(RegExp(r'^[0-9a-f]{16}$')), reason: 'file-name safe');
    });

    test('every guest shares one key', () {
      expect(acct(AuthProvider.local, '').tenantKey, 'guest');
    });
  });

  group('registry', () {
    test('the first user inherits the old data, later users get their own', () {
      final r = MemoryTenantRegistry();
      final first = r.resolve('aaa');
      final second = r.resolve('bbb');
      expect(first.dbName, legacyDbName);
      expect(first.prefix, '');
      expect(second.dbName, 'planner_bbb');
      expect(second.prefix, 'u.bbb.');
      // Stable.
      expect(r.resolve('aaa').dbName, legacyDbName);
      expect(r.resolve('bbb').dbName, 'planner_bbb');
    });

    test('the choice survives a restart (stored on disk)', () async {
      SharedPreferences.setMockInitialValues({});
      final r1 = await PrefsTenantRegistry.load();
      r1.resolve('aaa');
      r1.resolve('bbb');
      final r2 = await PrefsTenantRegistry.load();
      expect(r2.resolve('aaa').dbName, legacyDbName);
      expect(r2.resolve('bbb').dbName, 'planner_bbb');
      expect(r2.resolve('ccc').dbName, 'planner_ccc');
    });

    test('the active user is remembered for the widget engine', () async {
      SharedPreferences.setMockInitialValues({});
      final r = await PrefsTenantRegistry.load();
      expect(await PrefsTenantRegistry.active(), isNull);
      r.setActive(r.resolve('aaa'));
      r.setActive(r.resolve('bbb'));
      final active = await PrefsTenantRegistry.active();
      expect(active?.dbName, 'planner_bbb');
      expect(active?.prefix, 'u.bbb.');
      r.setActive(null);
      expect(await PrefsTenantRegistry.active(), isNull);
    });
  });

  test('settings are private to each user', () async {
    SharedPreferences.setMockInitialValues({});
    final a = PrefsAppSettingsStore(prefix: 'u.aaa.');
    final b = PrefsAppSettingsStore(prefix: 'u.bbb.');
    final legacy = PrefsAppSettingsStore();
    await a.save(const AppSettings(themeId: 'teal', fontId: 'poppins'));
    await b.save(const AppSettings(themeId: 'rose'));

    expect((await a.load()).themeId, 'teal');
    expect((await a.load()).fontId, 'poppins');
    expect((await b.load()).themeId, 'rose');
    expect((await b.load()).fontId, isNull);
    expect((await legacy.load()).themeId, defaultThemeId);
  });

  testWidgets('signing out removes the user\'s reminders', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    expect(app.scheduler.syncCount, greaterThan(0));
    await tester.tap(find.byTooltip('Menu').first);
    await tester.pumpAndSettle();
    final item = find.descendant(
      of: find.byType(Drawer),
      matching: find.text('Sign out'),
    );
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();
    expect(app.scheduler.lastSync, isEmpty);
    await app.shutDown(tester);
  });

  testWidgets('reminders are not planned while nobody is signed in', (
    tester,
  ) async {
    final app = TestApp(signedIn: false);
    await app.pump(tester);
    expect(app.scheduler.syncCount, 0);
    await app.shutDown(tester);
  });
}
