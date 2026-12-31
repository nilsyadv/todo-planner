import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:planner/features/tasks/presentation/widgets/calendar_entry_tile.dart';
import 'package:planner/features/tasks/presentation/widgets/month_tiles.dart';
import 'package:planner/features/tasks/presentation/widgets/task_tile.dart';

import 'support/drawer_nav.dart';
import 'support/test_app.dart';

/// A title in the results of the search page.
Finder inTiles(String title) =>
    find.descendant(of: find.byType(TaskTile), matching: find.text(title));

void main() {
  setUpAll(TestApp.setUpAll);

  Future<TestApp> appWithTasks(WidgetTester tester, Size size) async {
    final app = TestApp();
    final repo = DriftTaskRepository(app.db);
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    for (var i = 0; i < 6; i++) {
      await repo.createTask(
        TaskDraft(title: 'Task number $i', dueAt: today, hasDueTime: false),
      );
    }
    await app.pump(tester, size: size);
    return app;
  }

  /// Distinct left edges of the task rows currently on screen.
  Set<int> columnsOf(WidgetTester tester) => {
    for (var i = 0; i < 6; i++)
      if (inTiles('Task number $i').evaluate().isNotEmpty)
        tester.getTopLeft(inTiles('Task number $i')).dx.round(),
  };

  testWidgets('search results: one column on a phone', (tester) async {
    final app = await appWithTasks(tester, const Size(400, 1600));
    await searchTasks(tester);
    expect(columnsOf(tester), hasLength(1));
    await app.shutDown(tester);
  });

  testWidgets('search results: a grid of columns on a wide screen', (
    tester,
  ) async {
    final app = await appWithTasks(tester, const Size(1300, 1600));
    await searchTasks(tester);
    final cols = columnsOf(tester);
    expect(cols.length, inInclusiveRange(2, 4));
    // Same row => same top.
    final tops = {
      for (var i = 0; i < 6; i++)
        tester.getTopLeft(inTiles('Task number $i')).dy.round(),
    };
    expect(tops.length, lessThan(6), reason: 'several tiles share a row');
    await app.shutDown(tester);
  });

  testWidgets('the side bar is never fixed: pull-out on every size', (
    tester,
  ) async {
    for (final size in const [Size(400, 900), Size(1300, 900)]) {
      final app = await appWithTasks(tester, size);
      expect(find.text('More'), findsOneWidget, reason: '$size');
      expect(find.byType(Drawer), findsNothing, reason: 'closed: $size');
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.byType(Drawer), findsOneWidget);
      await app.shutDown(tester);
    }
  });

  testWidgets(
    'calendar: calendar and the day\'s tasks side by side when wide',
    (tester) async {
      final app = await appWithTasks(tester, const Size(1300, 900));
      await openFromDrawer(tester, 'Calendar');
      final cal = tester.getRect(find.byType(MonthTiles));
      final task = tester.getTopLeft(
        find.descendant(
          of: find.byType(CalendarEntryTile),
          matching: find.text('Task number 0'),
        ),
      );
      expect(
        task.dx,
        greaterThan(cal.right - 1),
        reason: 'task panel at right',
      );
      await app.shutDown(tester);
    },
  );

  testWidgets('calendar: stacked on a phone', (tester) async {
    final app = await appWithTasks(tester, const Size(400, 1600));
    await openFromDrawer(tester, 'Calendar');
    final cal = tester.getRect(find.byType(MonthTiles));
    final task = tester.getTopLeft(
      find.descendant(
        of: find.byType(CalendarEntryTile),
        matching: find.text('Task number 0'),
      ),
    );
    expect(task.dy, greaterThan(cal.bottom - 1), reason: 'task list below');
    await app.shutDown(tester);
  });

  testWidgets('forms stay a readable width on a wide screen', (tester) async {
    final app = await appWithTasks(tester, const Size(1600, 900));
    await openFromDrawer(tester, 'Settings');
    final width = tester.getSize(find.byType(Scaffold).last).width;
    expect(width, lessThanOrEqualTo(720));
    await app.shutDown(tester);
  });
}
