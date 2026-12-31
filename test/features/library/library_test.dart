import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/settings/domain/app_settings.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import 'package:planner/features/templates/domain/task_template.dart';

import '../../support/drawer_nav.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  testWidgets('one sidebar item opens categories and templates together', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(find.text('More'));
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
    await tester.tap(find.text('Templates').last);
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

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Back to templates'), findsNothing);
    expect(find.text('Wishlist'), findsOneWidget, reason: 'template list');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Wishlist'), findsNothing, reason: 'back on Today');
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
    await tester.tap(find.text('Save category'));
    await tester.pumpAndSettle();
    expect(find.text('Health'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('tapping a category shows its tasks, done ones too', (
    tester,
  ) async {
    final app = TestApp();
    final rows = await app.db.select(app.db.categories).get();
    final study = rows.firstWhere((c) => c.name == 'Study').id;
    final repo = DriftTaskRepository(app.db);
    final id = await repo.createTask(
      TaskDraft(title: 'Read', categoryId: study),
    );
    await repo.setDone(id, true);
    await repo.createTask(TaskDraft(title: 'Write', categoryId: study));
    await repo.createTask(const TaskDraft(title: 'Elsewhere'));
    await app.pump(tester);
    await openFromDrawer(tester, 'Categories');
    await tester.tap(find.text('Study'));
    await tester.pumpAndSettle();
    expect(find.text('2 tasks'), findsOneWidget);
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Elsewhere'), findsNothing);
    await app.shutDown(tester);
  });

  test('template icons are the ones they are named after', () {
    expect(
      [for (final t in builtInTemplates) t.icon.codePoint],
      [
        for (final i in [
          Icons.work_outline,
          Icons.school_outlined,
          Icons.fitness_center,
          Icons.flight_takeoff,
          Icons.cake_outlined,
          Icons.favorite_border,
        ])
          i.codePoint,
      ],
    );
  });

  group('look', () {
    testWidgets('a category card shows its progress', (tester) async {
      final app = TestApp();
      final rows = await app.db.select(app.db.categories).get();
      final study = rows.firstWhere((c) => c.name == 'Study').id;
      final repo = DriftTaskRepository(app.db);
      final a = await repo.createTask(
        TaskDraft(title: 'Read', categoryId: study),
      );
      await repo.createTask(TaskDraft(title: 'Write', categoryId: study));
      await repo.setDone(a, true);
      await app.pump(tester);
      await openFromDrawer(tester, 'Categories');

      expect(find.text('2 tasks'), findsOneWidget);
      expect(find.text('1 of 2 finished'), findsOneWidget);
      expect(find.text('2 categories'), findsNothing);
      expect(find.textContaining('3 categories'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('the category popup: name and colours', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Categories');
      await tester.tap(find.byTooltip('Add category'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Health');
      await tester.pump();
      expect(find.widgetWithText(TextField, 'Health'), findsOneWidget);
      // 12 colours to pick from.
      expect(find.bySemanticsLabel('Colour'), findsAtLeastNWidgets(12));
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await app.shutDown(tester);
    });

    testWidgets('a template card shows its tasks and count', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Templates');
      expect(find.text('Fitness'), findsOneWidget);
      expect(find.text('4 tasks'), findsWidgets, reason: 'Fitness has 4');
      expect(find.text('Workout'), findsOneWidget, reason: 'a task preview');
      await app.shutDown(tester);
    });

    testWidgets('searching narrows the templates', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openFromDrawer(tester, 'Templates');
      await tester.enterText(find.byType(TextField), 'passport');
      await tester.pumpAndSettle();
      expect(find.text('Travel'), findsOneWidget, reason: 'a task matches');
      expect(find.text('Fitness'), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No template matches "zzz".'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('both tabs work in the flat Sendcircle theme and dark', (
      tester,
    ) async {
      for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
        final app = TestApp(
          settings: AppSettings(themeId: 'sendcircle', themeMode: mode),
        );
        await app.pump(tester);
        await openFromDrawer(tester, 'Categories');
        expect(find.text('Personal'), findsOneWidget);
        await tester.tap(find.text('Templates').last);
        await tester.pumpAndSettle();
        expect(find.text('Wishlist'), findsOneWidget);
        await app.shutDown(tester);
      }
    });
  });
}
