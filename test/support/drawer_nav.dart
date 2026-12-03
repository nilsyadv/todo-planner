import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the side bar and taps [label] (pages are reached from there).
Future<void> openFromDrawer(WidgetTester tester, String label) async {
  // Categories and templates share one page (two tabs).
  final name = switch (label) {
    'Mine' => 'Progress',
    'Manage categories' ||
    'Categories' ||
    'Templates' => 'Categories & templates',
    _ => label,
  };
  await tester.tap(find.byTooltip('Menu').first);
  await tester.pumpAndSettle();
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
        of: find.byType(TabBar),
        matching: find.text('Templates'),
      ),
    );
    await tester.pumpAndSettle();
  }
}
