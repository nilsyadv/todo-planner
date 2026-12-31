import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/home/presentation/home_screen.dart';
import 'package:planner/features/settings/domain/app_settings.dart';

import '../../support/drawer_nav.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  testWidgets('with the lock on, the app starts locked and unlocks', (
    tester,
  ) async {
    final app = TestApp(settings: const AppSettings(appLock: true));
    app.deviceLock.unlocks = false;
    await app.pump(tester);
    expect(find.text('TODO Planner is locked'), findsOneWidget);

    // A failed unlock keeps it locked.
    expect(app.deviceLock.reasons, isNotEmpty);

    app.deviceLock.unlocks = true;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('TODO Planner is locked'), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('with the lock off nothing is asked', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    expect(find.text('TODO Planner is locked'), findsNothing);
    expect(app.deviceLock.reasons, isEmpty);
    await app.shutDown(tester);
  });

  testWidgets('Settings: turning the lock on asks to confirm first', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'Settings');
    final lock = find.widgetWithText(SwitchListTile, 'Lock the app');
    await tester.ensureVisible(lock);
    await tester.tap(lock);
    await tester.pumpAndSettle();
    expect(app.deviceLock.reasons, ['Confirm to turn on the app lock']);
    expect(app.settingsStore.settings.appLock, isTrue);
    await app.shutDown(tester);
  });

  testWidgets('Settings: no screen lock on the phone, the lock stays off', (
    tester,
  ) async {
    final app = TestApp();
    app.deviceLock.available = false;
    await app.pump(tester);
    await openFromDrawer(tester, 'Settings');
    final lock = find.widgetWithText(SwitchListTile, 'Lock the app');
    await tester.ensureVisible(lock);
    await tester.tap(lock);
    // Not pumpAndSettle: the message popup closes itself after 2 s.
    await tester.pump(const Duration(milliseconds: 600));
    expect(app.settingsStore.settings.appLock, isFalse);
    expect(find.textContaining('Set a screen lock'), findsOneWidget);
    await app.shutDown(tester);
  });
}
