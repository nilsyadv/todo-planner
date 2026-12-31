import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/shell/presentation/top_nav.dart';

/// Taps [label] in the top navigation.
Future<void> openFromTop(WidgetTester tester, String label) async {
  final item = find.descendant(
    of: find.byType(TopNav),
    matching: find.text(label),
  );
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

/// Opens the search page from Today and looks for [query].
Future<void> searchTasks(WidgetTester tester, [String query = '']) async {
  await tester.tap(find.byTooltip('Search tasks'));
  await tester.pumpAndSettle();
  if (query.isEmpty) return;
  await tester.enterText(find.byType(TextField), query);
  await tester.pumpAndSettle();
}

/// Opens the page [label] the way a user does: from the top navigation, the
/// side bar, or Settings (Theme and About).
Future<void> openFromDrawer(WidgetTester tester, String label) async {
  switch (label) {
    case 'Today' || 'Calendar' || 'Pomodoro' || 'Focus':
      return openFromTop(tester, label);
    case 'Focus clock':
      return openFromTop(tester, 'Focus');
    case 'Theme' || 'About':
      await openFromDrawer(tester, 'Settings');
      final row = find.text(label == 'About' ? 'About TODO Planner' : label);
      await tester.scrollUntilVisible(
        row,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      return;
  }
  // Categories and templates share one page (two tabs).
  final name = switch (label) {
    'Mine' => 'Progress',
    'Manage categories' ||
    'Categories' ||
    'Templates' => 'Categories & templates',
    _ => label,
  };
  await openFromTop(tester, 'More');
  final item = find.descendant(
    of: find.byType(Drawer),
    matching: find.text(name),
  );
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
  if (label == 'Templates') {
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<bool>),
        matching: find.text('Templates'),
      ),
    );
    await tester.pumpAndSettle();
  }
}
