import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/focus_blocking/domain/focus_block.dart';
import 'package:planner/features/focus_blocking/presentation/focus_block_providers.dart'
    show FocusBlocker;
import 'package:planner/features/settings/domain/app_settings.dart';
import 'package:planner/features/shell/presentation/top_nav.dart';

import '../../support/drawer_nav.dart';
import '../../support/fake_focus_block.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  const on = AppSettings(
    focusBlocking: true,
    blockedApps: ['com.instagram.android', 'com.whatsapp'],
  );

  group('shouldBlock', () {
    test('needs the switch, apps, and the source to be enabled', () {
      expect(shouldBlock(on, BlockSource.pomodoro), isTrue);
      expect(shouldBlock(on, BlockSource.clock), isTrue);
      expect(shouldBlock(const AppSettings(), BlockSource.pomodoro), isFalse);
      expect(
        shouldBlock(
          const AppSettings(focusBlocking: true),
          BlockSource.pomodoro,
        ),
        isFalse,
        reason: 'no apps chosen',
      );
      expect(
        shouldBlock(on.copyWith(blockWithClock: false), BlockSource.clock),
        isFalse,
      );
      expect(
        shouldBlock(
          on.copyWith(blockWithPomodoro: false),
          BlockSource.pomodoro,
        ),
        isFalse,
      );
    });

    test('the suggestions are the usual distractions', () {
      expect(suggestedBlockPackages['com.instagram.android'], 'Instagram');
      expect(suggestedBlockPackages['com.whatsapp'], 'WhatsApp');
      expect(suggestedBlockPackages['com.facebook.katana'], 'Facebook');
    });

    test('ready needs usage access and display over apps', () {
      expect(const FocusBlockStatus().ready, isFalse);
      expect(const FocusBlockStatus(usageAccess: true).ready, isFalse);
      expect(
        const FocusBlockStatus(usageAccess: true, overlay: true).ready,
        isTrue,
      );
    });
  });

  group('FocusBlocker', () {
    late FakeFocusBlockGateway gateway;
    var settings = on;
    late FocusBlocker blocker;
    setUp(() {
      gateway = FakeFocusBlockGateway();
      settings = on;
      blocker = FocusBlocker(gateway, () => settings);
    });

    test('starts with the chosen apps and the end time', () async {
      final until = DateTime(2026, 11, 29, 10, 25);
      expect(
        await blocker.begin(BlockSource.pomodoro, until: until),
        BlockStart.started,
      );
      expect(gateway.started.single.packages, on.blockedApps);
      expect(gateway.started.single.until, until);
      expect(blocker.running, isTrue);
    });

    test('does nothing when it is off or not for this source', () async {
      settings = const AppSettings();
      expect(await blocker.begin(BlockSource.pomodoro), BlockStart.notNeeded);
      settings = on.copyWith(blockWithClock: false);
      expect(await blocker.begin(BlockSource.clock), BlockStart.notNeeded);
      expect(gateway.started, isEmpty);
      expect(blocker.running, isFalse);
    });

    test('missing permissions are reported, nothing starts', () async {
      gateway.statusValue = const FocusBlockStatus(usageAccess: true);
      expect(
        await blocker.begin(BlockSource.pomodoro),
        BlockStart.needsPermission,
      );
      expect(gateway.started, isEmpty);
    });

    test('notifications are silenced only with notification access', () async {
      await blocker.begin(BlockSource.pomodoro);
      expect(gateway.started.last.silence, isFalse, reason: 'no access');
      gateway.statusValue = const FocusBlockStatus(
        usageAccess: true,
        overlay: true,
        notificationAccess: true,
      );
      await blocker.begin(BlockSource.pomodoro);
      expect(gateway.started.last.silence, isTrue);
      settings = on.copyWith(blockSilence: false);
      await blocker.begin(BlockSource.pomodoro);
      expect(gateway.started.last.silence, isFalse);
    });

    test('a failing phone call is a result, not a crash', () async {
      gateway.startError = Exception('boom');
      expect(await blocker.begin(BlockSource.pomodoro), BlockStart.failed);
      expect(blocker.running, isFalse);
    });

    test('end stops once, and only after a start', () async {
      await blocker.end();
      expect(gateway.stops, 0);
      await blocker.begin(BlockSource.pomodoro);
      await blocker.end();
      await blocker.end();
      expect(gateway.stops, 1);
    });
  });

  group('screen', () {
    testWidgets('Settings opens it; suggestions come first', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Settings');
      final tile = find.text('Focus blocking');
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.text('Suggested'.toUpperCase()), findsOneWidget);
      final instagram = tester.getTopLeft(find.text('Instagram')).dy;
      final alpha = tester.getTopLeft(find.text('Alpha Game')).dy;
      expect(instagram, lessThan(alpha), reason: 'suggested above the rest');
      await app.shutDown(tester);
    });

    testWidgets('choosing apps and the switch are saved', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Settings');
      await tester.tap(find.text('Focus blocking'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(CheckboxListTile, 'Instagram'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Zebra Notes'));
      await tester.pumpAndSettle();
      expect(app.settingsStore.settings.blockedApps, [
        'com.example.zebra',
        'com.instagram.android',
      ]);

      await tester.tap(
        find.widgetWithText(SwitchListTile, 'Block apps while I focus'),
      );
      await tester.pumpAndSettle();
      expect(app.settingsStore.settings.focusBlocking, isTrue);

      await tester.tap(find.widgetWithText(CheckboxListTile, 'Instagram'));
      await tester.pumpAndSettle();
      expect(app.settingsStore.settings.blockedApps, ['com.example.zebra']);
      await app.shutDown(tester);
    });

    testWidgets('search narrows the list', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Settings');
      await tester.tap(find.text('Focus blocking'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'zeb');
      await tester.pumpAndSettle();
      expect(find.text('Zebra Notes'), findsOneWidget);
      expect(find.text('Instagram'), findsNothing);
      await app.shutDown(tester);
    });

    testWidgets('missing permissions show Allow buttons that open settings', (
      tester,
    ) async {
      final app = TestApp();
      app.focusBlock.statusValue = const FocusBlockStatus();
      await app.pump(tester);
      await openFromDrawer(tester, 'Settings');
      await tester.tap(find.text('Focus blocking'));
      await tester.pumpAndSettle();

      expect(
        find.text('Allow the two needed ones, or nothing can be blocked.'),
        findsOneWidget,
      );
      final allow = find.widgetWithText(OutlinedButton, 'Allow in settings');
      expect(allow, findsNWidgets(4));
      await tester.ensureVisible(allow.first);
      await tester.tap(allow.first);
      await tester.pump();
      expect(app.focusBlock.opened, ['usage']);
      await app.shutDown(tester);
    });

    testWidgets('granted permissions hide their button', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Settings');
      await tester.tap(find.text('Focus blocking'));
      await tester.pumpAndSettle();
      // Usage and overlay are granted in the fake: two buttons remain.
      expect(
        find.widgetWithText(OutlinedButton, 'Allow in settings'),
        findsNWidgets(2),
      );
      await app.shutDown(tester);
    });

    testWidgets('it says how often "I need it" was used', (tester) async {
      final app = TestApp();
      app.focusBlock.bypass = 3;
      await app.pump(tester);
      await openFromDrawer(tester, 'Settings');
      await tester.tap(find.text('Focus blocking'));
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.textContaining('You used "I need it" 3 times'),
        find.byType(CustomScrollView),
        const Offset(0, -300),
      );
      await app.shutDown(tester);
    });
  });

  group('Pomodoro', () {
    const settings = AppSettings(
      focusBlocking: true,
      blockedApps: ['com.instagram.android'],
    );

    testWidgets('Start blocks, Pause and Reset stop it', (tester) async {
      final app = TestApp(settings: settings);
      await app.pump(tester);
      await openFromDrawer(tester, 'Pomodoro');

      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(app.focusBlock.started, hasLength(1));
      expect(app.focusBlock.started.single.packages, ['com.instagram.android']);
      // Until about the end of the 25 minute block.
      final left = app.focusBlock.started.single.until!.difference(
        DateTime.now(),
      );
      expect(left.inMinutes, inInclusiveRange(23, 25));
      expect(find.text('Distracting apps are blocked'), findsOneWidget);

      await tester.tap(find.text('Pause'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(app.focusBlock.stops, 1);
      expect(find.text('Distracting apps are blocked'), findsNothing);
      await app.shutDown(tester);
    });

    testWidgets('nothing is blocked when the setting is off', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Pomodoro');
      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(app.focusBlock.started, isEmpty);
      await app.shutDown(tester);
    });

    testWidgets('missing permissions are explained', (tester) async {
      final app = TestApp(settings: settings);
      app.focusBlock.statusValue = const FocusBlockStatus();
      await app.pump(tester);
      await openFromDrawer(tester, 'Pomodoro');
      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        find.textContaining('Focus blocking needs two permissions'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await app.shutDown(tester);
    });

    testWidgets('the timer and the blocking go on while other pages are open; '
        'leaving the app stops both', (tester) async {
      final app = TestApp(settings: settings);
      await app.pump(tester);
      await openFromDrawer(tester, 'Pomodoro');
      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: 100));
      await openFromDrawer(tester, 'Notes');
      expect(app.focusBlock.stops, 0);
      final left = find.descendant(
        of: find.byType(TopNav),
        matching: find.textContaining(RegExp(r'^2\d:\d\d$')),
      );
      expect(left, findsOneWidget, reason: 'time left in the navigation');
      await app.shutDown(tester);
      expect(app.focusBlock.stops, 1);
    });
  });

  group('Focus clock', () {
    testWidgets('study mode blocks; back to the clock mode stops it', (
      tester,
    ) async {
      final app = TestApp(
        settings: const AppSettings(
          focusBlocking: true,
          blockedApps: ['com.whatsapp'],
        ),
      );
      await app.pump(tester);
      await openFromDrawer(tester, 'Focus clock');

      await tester.tap(find.text('Study'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(app.focusBlock.started, hasLength(1));
      expect(app.focusBlock.started.single.until, isNull);

      await tester.tap(find.text('Clock'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(app.focusBlock.stops, 1);
      await app.shutDown(tester);
    });
  });
}
