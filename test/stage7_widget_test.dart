import 'package:flutter_test/flutter_test.dart';

import 'support/drawer_nav.dart';

import 'package:material_ui/material_ui.dart';
import 'package:planner/core/theme/app_theme.dart';
import 'package:planner/features/settings/domain/app_settings.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/task.dart';

import 'support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester, String item) =>
      openFromDrawer(tester, item);

  Color primary(WidgetTester tester) => tester
      .widget<MaterialApp>(find.byType(MaterialApp))
      .theme!
      .colorScheme
      .primary;

  Color primaryOf(String themeId) =>
      AppTheme.light(themeById(themeId)).colorScheme.primary;

  group('settings and themes', () {
    testWidgets('light / dark / system is remembered', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openMenu(tester, 'Theme');
      await tester.ensureVisible(find.text('Dark'));
      await tester.pumpAndSettle();

      await tapText(tester, 'Dark');
      expect(app.settingsStore.settings.themeMode, AppThemeMode.dark);
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );

      await tapText(tester, 'Light');
      expect(app.settingsStore.settings.themeMode, AppThemeMode.light);
      await app.shutDown(tester);
    });

    testWidgets('a theme applies at once and is saved', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      expect(primary(tester), primaryOf('teal'));
      await openMenu(tester, 'Theme');

      await tapText(tester, 'Indigo');
      expect(app.settingsStore.settings.themeId, 'indigo');
      expect(primary(tester), primaryOf('indigo'));
      await app.shutDown(tester);
    });

    testWidgets('eleven themes, no locks; Jarvis is always dark', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await openMenu(tester, 'Theme');

      expect(appThemeOptions, hasLength(11));
      expect(find.byIcon(Icons.lock), findsNothing);
      await tapText(tester, 'Jarvis');
      expect(app.settingsStore.settings.themeId, 'jarvis');
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );
      expect(primary(tester), primaryOf('jarvis'));
      await app.shutDown(tester);
    });

    testWidgets('a saved theme applies at start', (tester) async {
      final app = TestApp(settings: const AppSettings(themeId: 'ocean'));
      await app.pump(tester);
      expect(primary(tester), primaryOf('ocean'));
      await app.shutDown(tester);
    });

    testWidgets('theme screen: pick the app icon on its own', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openMenu(tester, 'Theme');
      await tester.ensureVisible(find.bySemanticsLabel('Cocoa app icon'));
      await tester.tap(find.bySemanticsLabel('Cocoa app icon'));
      await tester.pumpAndSettle();
      expect(app.settingsStore.settings.appIconId, 'cocoa');
      expect(app.settingsStore.settings.launcherIconId, 'cocoa');
      await app.shutDown(tester);
    });

    testWidgets('my own wallpaper is saved and can be removed', (tester) async {
      final app = TestApp();
      app.media.nextImage = '/fake/wallpaper.jpg';
      await app.pump(tester);
      await openMenu(tester, 'Theme');
      await tester.ensureVisible(find.text('Choose a photo'));
      await tester.tap(find.text('Choose a photo'));
      await tester.pumpAndSettle();
      expect(app.settingsStore.settings.wallpaperPath, '/fake/wallpaper.jpg');
      await tester.ensureVisible(find.text('Use theme wallpaper'));
      await tester.tap(find.text('Use theme wallpaper'));
      await tester.pumpAndSettle();
      expect(app.settingsStore.settings.wallpaperPath, isNull);
      await app.shutDown(tester);
    });

    testWidgets('there is no Premium or ads anywhere in settings', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await openMenu(tester, 'Settings');
      expect(find.textContaining('Premium'), findsNothing);
      expect(find.textContaining('ads'), findsNothing);
      await app.shutDown(tester);
    });
  });

  group('templates', () {
    Future<TestApp> open(WidgetTester tester) async {
      final app = TestApp();
      await app.pump(tester);
      await openMenu(tester, 'Templates');
      return app;
    }

    testWidgets('lists the six templates', (tester) async {
      final app = await open(tester);
      for (final name in [
        'Work',
        'Study',
        'Fitness',
        'Travel',
        'Birthdays',
        'Wishlist',
      ]) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      await app.shutDown(tester);
    });

    testWidgets('review, drop one, add: tasks are created', (tester) async {
      final app = await open(tester);
      await tapText(tester, 'Fitness');

      expect(find.text('Workout'), findsOneWidget);
      expect(find.text('Walk for 20 minutes'), findsOneWidget);
      expect(find.text('Add 4 tasks'), findsOneWidget);

      await tester.tap(find.byType(Checkbox).at(3)); // Stretch before bed
      await tester.pump();
      await tester.tap(find.text('Add 3 tasks'));
      // Not pumpAndSettle: the message popup closes itself after 2 s.
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Added 3 tasks.'), findsOneWidget);
      final tasks = await DriftTaskRepository(app.db).watchTasks().first;
      expect(tasks.map((t) => t.title).toSet(), {
        'Workout',
        'Walk for 20 minutes',
        'Meal prep',
      });
      final workout = tasks.firstWhere((t) => t.title == 'Workout');
      expect(workout.isRecurring, isTrue);
      expect(workout.repeat!.weekdays, {1, 3, 5});
      expect(workout.reminders.map((r) => r.offsetMinutes), [30]);
      expect(workout.subtasks, hasLength(3));
      final personal = (await app.db.select(app.db.categories).get())
          .firstWhere((c) => c.name == 'Personal');
      expect(workout.categoryId, personal.id);
      await app.shutDown(tester);
    });

    testWidgets('Back returns to the list; the system back too', (
      tester,
    ) async {
      final app = await open(tester);
      await tapText(tester, 'Study');
      expect(find.text('Study session'), findsOneWidget);

      await tapText(tester, 'Back');
      expect(find.text('Work'), findsOneWidget);

      await tapText(tester, 'Travel');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Wishlist'), findsOneWidget, reason: 'back to the list');
      await app.shutDown(tester);
    });

    testWidgets('a template can be edited before it is added', (tester) async {
      final app = await open(tester);
      await tapText(tester, 'Birthdays');
      await tester.tap(find.byTooltip('Edit "Birthday: (name)"'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Birthday: (name)'),
        'Birthday: Asha',
      );
      await tester.ensureVisible(find.text('Done'));
      await tapText(tester, 'Done');
      await tapText(tester, 'Add 3 tasks');

      final titles = (await DriftTaskRepository(
        app.db,
      ).watchTasks().first).map((t) => t.title);
      expect(titles, contains('Birthday: Asha'));
      await app.shutDown(tester);
    });

    testWidgets('an empty task list offers templates', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      expect(find.text('No tasks yet'), findsOneWidget);
      await tapText(tester, 'Start from a template');
      expect(find.text('Templates'), findsWidgets);
      expect(find.text('Wishlist'), findsOneWidget);
      await app.shutDown(tester);
    });

    testWidgets('the shortcut is gone once there are tasks', (tester) async {
      final app = TestApp();
      final n = DateTime.now();
      await DriftTaskRepository(app.db).createTask(
        TaskDraft(title: 'x', dueAt: DateTime(n.year, n.month, n.day)),
      );
      await app.pump(tester);
      expect(find.text('Start from a template'), findsNothing);
      await app.shutDown(tester);
    });
  });
}
