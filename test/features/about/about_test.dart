import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ListView;
import 'package:planner/features/about/domain/app_features.dart';

import '../../support/drawer_nav.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  test('the feature list is complete and well formed', () {
    expect(appFeatureGroups.length, greaterThanOrEqualTo(8));
    expect(featureCount, greaterThanOrEqualTo(30));
    final titles = <String>[];
    for (final g in appFeatureGroups) {
      expect(g.title, isNotEmpty);
      expect(g.features, isNotEmpty, reason: g.title);
      for (final f in g.features) {
        expect(f.title, isNotEmpty);
        expect(f.description.length, greaterThan(15), reason: f.title);
        titles.add(f.title);
      }
    }
    expect(titles.toSet(), hasLength(titles.length), reason: 'no duplicates');
  });

  test('the main features are all listed', () {
    final titles = {
      for (final g in appFeatureGroups) ...g.features.map((f) => f.title),
    };
    for (final must in [
      'Tasks',
      'Repeating tasks',
      'Smart quick add',
      'Swipe and long-press',
      'Calendar',
      'AI planner',
      'Alarm-style reminders',
      'Daily summary',
      'Pomodoro',
      'Focus clock',
      'Focus blocking',
      'Habits',
      'Progress',
      'Weekly review',
      'Notes',
      'Attachments',
      'Widgets',
      '12 themes',
      'App lock',
      'Backup and restore',
      'Export',
      'Email, Google or guest',
    ]) {
      expect(titles, contains(must));
    }
  });

  testWidgets('About is in the side bar and shows the app and its features', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'About');

    expect(find.text('TODO Planner'), findsOneWidget);
    expect(find.text('Take the tour'), findsOneWidget);
    expect(find.textContaining('FEATURES'), findsOneWidget);
    expect(find.text('Plan your day'), findsOneWidget);
    expect(find.text('Tasks'), findsOneWidget);

    // The rest of the list is below: scroll to the last group.
    await tester.dragUntilVisible(
      find.text('Forgot password'),
      find.byType(ListView).last,
      const Offset(0, -400),
    );
    expect(find.text('Forgot password'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('Take the tour opens the tour', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'About');
    await tester.tap(find.text('Take the tour'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to TODO Planner'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('Settings also links to About and the tour', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'Settings');
    final about = find.text('About TODO Planner');
    await tester.ensureVisible(about);
    await tester.tap(about);
    await tester.pumpAndSettle();
    expect(find.text('Take the tour'), findsOneWidget);
    await app.shutDown(tester);
  });
}
