import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/drawer_nav.dart';
import 'support/in_list.dart';
import 'support/test_app.dart' show noonToday;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/home/presentation/home_screen.dart';
import 'package:planner/app.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/core/notifications/notification_providers.dart';
import 'package:planner/core/providers/database_provider.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:planner/features/tasks/presentation/widgets/task_tile.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import 'package:planner/features/widget/presentation/widget_providers.dart';

import 'package:planner/features/auth/presentation/auth_providers.dart';

import 'support/fake_auth.dart';
import 'support/fake_scheduler.dart';
import 'support/fake_widget_gateway.dart';

void main() {
  setUpAll(tz_data.initializeTimeZones);

  late AppDatabase db;
  late FakeReminderScheduler scheduler;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    scheduler = FakeReminderScheduler();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    // Tall phone-like surface so the whole details form is on screen.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountStoreProvider.overrideWithValue(
            MemoryAccountStore(testAccount),
          ),
          appDatabaseProvider.overrideWithValue(db),
          homeClockProvider.overrideWithValue(noonToday),
          reminderSchedulerProvider.overrideWithValue(scheduler),
          widgetGatewayProvider.overrideWithValue(FakeWidgetGateway()),
        ],
        child: const PlannerApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Unmount before closing the DB so Drift's stream timers settle.
  Future<void> shutDown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  }

  testWidgets('create a task in two steps and see it in the list', (
    tester,
  ) async {
    await pumpApp(tester);

    // Step 1: title.
    await tester.tap(find.byTooltip('New task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Buy milk');
    await tester.pump();
    await tester.tap(find.text('Add details'));
    await tester.pumpAndSettle();

    // Step 2: details, add a checklist item and priority.
    expect(find.text('Details'), findsOneWidget);
    await tester.tap(find.text('High'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextField, 'Add checklist item'),
      'Oat milk',
    );
    await tester.tap(find.byTooltip('Add item'));
    await tester.pump();
    expect(find.text('Oat milk'), findsOneWidget);

    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();

    // Back on list with the new task and its checklist counter.
    expect(inList('Buy milk'), findsOneWidget);
    await searchTasks(tester, 'milk');
    expect(find.text('0/1'), findsOneWidget);

    // Tick it done.
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    final text = tester.widget<Text>(
      find.descendant(
        of: find.byType(TaskTile),
        matching: find.text('Buy milk'),
      ),
    );
    expect(text.style?.decoration, TextDecoration.lineThrough);

    await shutDown(tester);
  });

  testWidgets('weekly repeat + reminder chosen in the form are saved and '
      'scheduled', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byTooltip('New task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Team sync');
    await tester.pump();
    await tester.tap(find.text('Add details'));
    await tester.pumpAndSettle();

    // A new task is for today by default, so reminders are available.
    expect(find.text('Set a due date to add reminders.'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Weekly'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilterChip, 'At time'));
    await tester.pump();
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();

    // List shows repeat + reminder count.
    expect(inList('Team sync'), findsOneWidget);
    await searchTasks(tester);
    expect(find.text('Every week'), findsOneWidget);

    // Permission was requested only because a reminder exists, and the
    // scheduler got the task.
    expect(scheduler.syncCount, greaterThan(0));
    final synced = scheduler.lastSync!.single;
    expect(synced.reminders.single.offsetMinutes, 0);
    expect(synced.isRecurring, isTrue);

    await shutDown(tester);
  });

  testWidgets('ticking a recurring task completes one occurrence and offers '
      'undo', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    await DriftTaskRepository(db).createTask(
      TaskDraft(
        title: 'Stretch',
        dueAt: today,
        repeat: const RepeatRule(frequency: RepeatFrequency.daily),
      ),
    );
    await pumpApp(tester);
    await searchTasks(tester);

    final fmt = DateFormat.MMMd();
    expect(find.text(fmt.format(today)), findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    // Not pumpAndSettle: the message popup closes itself after 2 s.
    await tester.pump(const Duration(milliseconds: 600));

    // Moved on to tomorrow, not struck through.
    expect(find.text(fmt.format(tomorrow)), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byType(TaskTile),
              matching: find.text('Stretch'),
            ),
          )
          .style
          ?.decoration,
      isNot(TextDecoration.lineThrough),
    );
    expect(find.text('Done for ${fmt.format(today)}'), findsOneWidget);

    // Undo brings today back.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text(fmt.format(today)), findsOneWidget);

    await shutDown(tester);
  });

  testWidgets('banner appears when reminders exist but notifications are off', (
    tester,
  ) async {
    scheduler.notificationsEnabled = false;
    await DriftTaskRepository(db).createTask(
      TaskDraft(
        title: 'Call mum',
        dueAt: DateTime.now().add(const Duration(days: 1)),
        hasDueTime: true,
        reminderOffsets: const [0],
      ),
    );
    await pumpApp(tester);

    expect(
      find.text('Notifications are off, so reminders will not show.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();

    expect(scheduler.permissionRequests, 1);
    expect(
      find.text('Notifications are off, so reminders will not show.'),
      findsNothing,
    );

    await shutDown(tester);
  });
}
