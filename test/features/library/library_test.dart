import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/drawer_nav.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  testWidgets('one sidebar item opens categories and templates together', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(find.byTooltip('Menu').first);
    await tester.pumpAndSettle();
    expect(find.text('Categories & templates'), findsOneWidget);
    expect(find.text('Templates'), findsNothing, reason: 'no separate item');
    expect(find.text('Categories'), findsNothing, reason: 'no separate item');
    await tester.tap(find.text('Categories & templates'));
    await tester.pumpAndSettle();

    // Categories tab first, with the add button.
    expect(find.text('Personal'), findsOneWidget);
    expect(find.byTooltip('Add category'), findsOneWidget);

    // Templates tab: the list, and no add-category button.
    await tester.tap(find.widgetWithText(Tab, 'Templates'));
    await tester.pumpAndSettle();
    expect(find.text('Wishlist'), findsOneWidget);
    expect(find.byTooltip('Add category'), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('Back closes an open template first, then the page', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'Templates');
    await tester.tap(find.text('Wishlist'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Back to templates'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Back to templates'), findsNothing);
    expect(find.text('Wishlist'), findsOneWidget, reason: 'template list');
    expect(find.text('Categories & templates'), findsOneWidget, reason: 'page');

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Categories & templates'), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('the empty task list still offers templates', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(find.text('Start from a template'));
    await tester.pumpAndSettle();
    expect(find.text('Wishlist'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('a new category can be added from the combined page', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'Categories');
    await tester.tap(find.byTooltip('Add category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Health');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Health'), findsOneWidget);
    await app.shutDown(tester);
  });
}
