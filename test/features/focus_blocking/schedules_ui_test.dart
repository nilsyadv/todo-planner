import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/focus_blocking/domain/block_schedule.dart';
import 'package:planner/features/settings/domain/app_settings.dart';

import '../../support/drawer_nav.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  Future<void> openScreen(WidgetTester tester) async {
    await openFromDrawer(tester, 'Settings');
    final tile = find.text('Focus blocking');
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) async {
    await tester.dragUntilVisible(
      f,
      find.byType(CustomScrollView),
      const Offset(0, -300),
    );
  }

  testWidgets('add a schedule: weekdays 9-5 by default', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await openScreen(tester);

    final add = find.text('Add a schedule');
    await scrollTo(tester, add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('New schedule'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final list = app.settingsStore.settings.blockSchedules;
    expect(list, hasLength(1));
    expect(list.single.days, BlockSchedule.weekdays);
    expect((list.single.startMinutes, list.single.endMinutes), (540, 1020));
    expect(find.textContaining('Weekdays'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('a schedule needs a day', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await openScreen(tester);
    final add = find.text('Add a schedule');
    await scrollTo(tester, add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    // Untick the five weekdays.
    for (final day in ['Mo', 'Tu', 'We', 'Th', 'Fr']) {
      await tester.tap(find.text(day));
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Pick at least one day.'), findsOneWidget);
    expect(app.settingsStore.settings.blockSchedules, isEmpty);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await app.shutDown(tester);
  });

  testWidgets('switch a schedule off, then delete it', (tester) async {
    final app = TestApp(
      settings: const AppSettings(
        blockSchedules: [
          BlockSchedule(
            id: 's1',
            days: BlockSchedule.weekend,
            startMinutes: 600,
            endMinutes: 720,
          ),
        ],
      ),
    );
    await app.pump(tester);
    await openScreen(tester);
    final row = find.textContaining('Weekends');
    await scrollTo(tester, row);

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Weekends  ·  10:00 AM - 12:00 PM'),
        matching: find.byType(Switch),
      ),
    );
    await tester.pumpAndSettle();
    expect(app.settingsStore.settings.blockSchedules.single.enabled, isFalse);

    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(app.settingsStore.settings.blockSchedules, isEmpty);
    await app.shutDown(tester);
  });

  group('sync to the phone', () {
    const sched = BlockSchedule(
      id: 's1',
      days: BlockSchedule.weekdays,
      startMinutes: 540,
      endMinutes: 1020,
    );

    testWidgets('schedules go to the phone when blocking is on', (
      tester,
    ) async {
      final app = TestApp(
        settings: const AppSettings(
          focusBlocking: true,
          blockedApps: ['com.instagram.android'],
          blockSchedules: [sched],
        ),
      );
      await app.pump(tester);
      final call = app.focusBlock.scheduleCalls.last;
      expect(call.enabled, isTrue);
      expect(call.schedules.single.id, 's1');
      expect(call.packages, ['com.instagram.android']);
      await app.shutDown(tester);
    });

    testWidgets('nothing is armed when the master switch is off', (
      tester,
    ) async {
      final app = TestApp(
        settings: const AppSettings(
          blockedApps: ['com.instagram.android'],
          blockSchedules: [sched],
        ),
      );
      await app.pump(tester);
      final call = app.focusBlock.scheduleCalls.last;
      expect(call.enabled, isFalse);
      expect(call.schedules, isEmpty);
      await app.shutDown(tester);
    });

    testWidgets('no apps chosen: nothing is armed', (tester) async {
      final app = TestApp(
        settings: const AppSettings(
          focusBlocking: true,
          blockSchedules: [sched],
        ),
      );
      await app.pump(tester);
      expect(app.focusBlock.scheduleCalls.last.enabled, isFalse);
      await app.shutDown(tester);
    });

    testWidgets('the phone is only told when something changed', (
      tester,
    ) async {
      final app = TestApp(
        settings: const AppSettings(
          focusBlocking: true,
          blockedApps: ['com.whatsapp'],
          blockSchedules: [sched],
        ),
      );
      await app.pump(tester);
      final before = app.focusBlock.scheduleCalls.length;
      // An unrelated setting changes.
      await openFromDrawer(tester, 'Settings');
      await tester.pumpAndSettle();
      expect(app.focusBlock.scheduleCalls.length, before);
      await app.shutDown(tester);
    });
  });
}
