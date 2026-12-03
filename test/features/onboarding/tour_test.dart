import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/onboarding/domain/tour_pages.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  test('the tour has a few well-formed slides', () {
    expect(tourPages.length, inInclusiveRange(5, 7));
    for (final p in tourPages) {
      expect(p.title, isNotEmpty);
      expect(p.body, isNotEmpty);
      expect(p.points.length, inInclusiveRange(2, 4), reason: p.title);
    }
    expect(tourPages.map((p) => p.title).toSet(), hasLength(tourPages.length));
  });

  testWidgets('a new account sees the tour once, on the home page', (
    tester,
  ) async {
    final app = TestApp(tour: true);
    await app.pump(tester);
    expect(find.text('Welcome to TODO Planner'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(app.settingsStore.settings.tourSeen, isFalse);
    await app.shutDown(tester);
  });

  testWidgets('Next walks through every slide to Get started', (tester) async {
    final app = TestApp(tour: true);
    await app.pump(tester);
    for (var i = 1; i < tourPages.length; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text(tourPages[i].title), findsOneWidget, reason: '$i');
    }
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('Next'), findsNothing);

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(app.settingsStore.settings.tourSeen, isTrue);
    expect(find.textContaining("What's up"), findsOneWidget, reason: 'home');
    await app.shutDown(tester);
  });

  testWidgets('swiping moves between slides', (tester) async {
    final app = TestApp(tour: true);
    await app.pump(tester);
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text(tourPages[1].title), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('Skip closes it and it does not come back', (tester) async {
    final app = TestApp(tour: true);
    await app.pump(tester);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(app.settingsStore.settings.tourSeen, isTrue);
    expect(find.text('Welcome to TODO Planner'), findsNothing);
    expect(find.textContaining("What's up"), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('the last slide can open focus blocking set-up', (tester) async {
    final app = TestApp(tour: true);
    await app.pump(tester);
    for (var i = 1; i < tourPages.length; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Set up focus blocking'));
    await tester.pumpAndSettle();
    expect(find.text('Focus blocking'), findsWidgets);
    expect(find.text('Block apps while I focus'), findsOneWidget);
    expect(app.settingsStore.settings.tourSeen, isTrue);
    await app.shutDown(tester);
  });

  testWidgets('an existing user (with tasks) is not bothered', (tester) async {
    final app = TestApp(tour: true);
    final n = DateTime.now();
    await DriftTaskRepository(app.db).createTask(
      TaskDraft(title: 'Old task', dueAt: DateTime(n.year, n.month, n.day)),
    );
    await app.pump(tester);
    expect(find.text('Welcome to TODO Planner'), findsNothing);
    expect(
      app.settingsStore.settings.tourSeen,
      isTrue,
      reason: 'marked as seen quietly',
    );
    await app.shutDown(tester);
  });

  testWidgets('a guest never gets the tour', (tester) async {
    final app = TestApp(tour: true, signedIn: false);
    await app.pump(tester);
    await tester.tap(find.text('Continue as guest'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to TODO Planner'), findsNothing);
    expect(find.textContaining("What's up"), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('the tour fits a small phone at a big font', (tester) async {
    final app = TestApp(tour: true);
    await app.pump(tester, size: const Size(320, 568), textScale: 2.0);
    for (var i = 1; i < tourPages.length; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Get started'), findsOneWidget);
    await app.shutDown(tester);
  });
}
