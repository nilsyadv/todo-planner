import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/app.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/core/notifications/notification_providers.dart';
import 'package:planner/core/providers/database_provider.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/presentation/providers/calendar_providers.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:planner/features/tasks/presentation/widgets/calendar_entry_tile.dart';
import 'package:planner/features/holidays/domain/holiday.dart';
import 'package:planner/features/holidays/presentation/holiday_providers.dart';
import 'package:planner/features/tasks/presentation/widgets/month_tiles.dart';

import 'support/fake_holidays.dart';

import 'package:timezone/data/latest.dart' as tz_data;

import 'package:planner/features/widget/presentation/widget_providers.dart';

import 'package:planner/features/auth/presentation/auth_providers.dart';

import 'support/fake_auth.dart';
import 'support/fake_scheduler.dart';
import 'support/fake_widget_gateway.dart';

void main() {
  setUpAll(tz_data.initializeTimeZones);

  late AppDatabase db;
  late DriftTaskRepository repo;

  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final tomorrow = DateTime(n.year, n.month, n.day + 1);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftTaskRepository(db);
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    FakeHolidayGateway? holidays,
  }) async {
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
          holidayGatewayProvider.overrideWithValue(
            holidays ?? FakeHolidayGateway(),
          ),
          reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
          widgetGatewayProvider.overrideWithValue(FakeWidgetGateway()),
        ],
        child: const PlannerApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shutDown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  }

  /// Pages are reached from the side bar. ("Mine" is now "Progress".)
  Future<void> openTab(WidgetTester tester, String label) async {
    final name = label == 'Mine' ? 'Progress' : label;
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
  }

  Future<void> setMode(WidgetTester tester, String item) async {
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<CalendarViewMode>),
        matching: find.text(item),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<String> add(String title, DateTime due) =>
      repo.createTask(TaskDraft(title: title, dueAt: due));

  testWidgets('month view lists the selected day and completes from it', (
    tester,
  ) async {
    await add('Write report', today);
    await add('Call dentist', today);
    await add('Tomorrow thing', tomorrow);
    await pumpApp(tester);
    await openTab(tester, 'Calendar');

    expect(find.byType(MonthTiles), findsOneWidget);
    // The task list under the grid (tiles may also show titles in small).
    Finder inList(String t) => find.descendant(
      of: find.byType(CalendarEntryTile),
      matching: find.text(t),
    );
    expect(inList('Write report'), findsOneWidget);
    expect(inList('Call dentist'), findsOneWidget);
    expect(inList('Tomorrow thing'), findsNothing);
    expect(find.text('0 of 2 done'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 done'), findsOneWidget);

    await shutDown(tester);
  });

  testWidgets('a public holiday from the internet shows on its day', (
    tester,
  ) async {
    await pumpApp(
      tester,
      holidays: FakeHolidayGateway(
        live: [Holiday(date: today, name: 'Festival of Tests')],
      ),
    );
    await openTab(tester, 'Calendar');
    // On the day's tile and in the chip under the grid.
    expect(find.text('Festival of Tests'), findsWidgets);
    expect(find.byType(Chip), findsOneWidget);
    await shutDown(tester);
  });

  testWidgets('day view steps between days', (tester) async {
    await add('Today task', today);
    await add('Tomorrow task', tomorrow);
    await pumpApp(tester);
    await openTab(tester, 'Calendar');

    await setMode(tester, 'Day');
    expect(find.text(DateFormat.yMMMMEEEEd().format(today)), findsOneWidget);
    expect(find.text('Today task'), findsOneWidget);

    await tester.tap(find.byTooltip('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Tomorrow task'), findsOneWidget);
    expect(find.text('Today task'), findsNothing);

    await tester.tap(find.byTooltip('Previous'));
    await tester.tap(find.byTooltip('Previous'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing scheduled'), findsOneWidget);

    await shutDown(tester);
  });

  testWidgets('week view shows one row and the toggle switches', (
    tester,
  ) async {
    await add('Today task', today);
    await pumpApp(tester);
    await openTab(tester, 'Calendar');

    await setMode(tester, 'Week');
    expect(tester.widget<MonthTiles>(find.byType(MonthTiles)).weekOnly, isTrue);
    expect(
      find.descendant(
        of: find.byType(CalendarEntryTile),
        matching: find.text('Today task'),
      ),
      findsOneWidget,
    );

    await setMode(tester, 'Month');
    expect(
      tester.widget<MonthTiles>(find.byType(MonthTiles)).weekOnly,
      isFalse,
    );

    await shutDown(tester);
  });

  testWidgets('the + button opens a new task dated for the selected day', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Calendar');
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    expect(find.text('New task'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'From calendar');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final tasks = await repo.watchTasks().first;
    expect(tasks.single.title, 'From calendar');
    expect(dateOnlyForTest(tasks.single.dueAt!), today);
    await shutDown(tester);
  });

  testWidgets('completing a repeating task on the calendar only affects that '
      'day', (tester) async {
    await repo.createTask(
      TaskDraft(
        title: 'Stretch',
        dueAt: today,
        repeat: const RepeatRule(frequency: RepeatFrequency.daily),
      ),
    );
    await pumpApp(tester);
    await openTab(tester, 'Calendar');
    await setMode(tester, 'Day');

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);

    await tester.tap(find.byTooltip('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Stretch'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);

    await shutDown(tester);
  });

  testWidgets('Mine shows today, streak and week', (tester) async {
    final semantics = tester.ensureSemantics();
    final done = await add('Done one', today);
    await add('Open one', today);
    await repo.setDone(done, true);
    await pumpApp(tester);
    await openTab(tester, 'Mine');

    expect(find.text('1 of 2'), findsOneWidget); // today
    expect(find.text('1 to go'), findsOneWidget);
    expect(find.text('1 day'), findsNWidgets(2)); // current + best streak
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('1 of 2 done'), findsOneWidget); // week summary
    expect(find.text('50%'), findsWidgets);
    expect(find.bySemanticsLabel(RegExp(r'1 of 2 done today')), findsOneWidget);

    await shutDown(tester);
    semantics.dispose();
  });

  testWidgets('Mine shows a year heatmap with the completed total', (
    tester,
  ) async {
    final id = await add('Done', today);
    await repo.setDone(id, true);
    await pumpApp(tester);
    await openTab(tester, 'Mine');
    expect(find.text('1 task completed in the last year'), findsOneWidget);
    expect(find.text('Less'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);
    await shutDown(tester);
  });

  testWidgets('Progress: heatmap on top, four cards in a 2 x 2 grid', (
    tester,
  ) async {
    await add('Done', today);
    await pumpApp(tester);
    await openTab(tester, 'Progress');
    Rect r(String t) => tester.getRect(
      find.ancestor(of: find.text(t), matching: find.byType(Card)).first,
    );
    final heat = tester.getRect(
      find
          .ancestor(
            of: find.textContaining('completed in the last year'),
            matching: find.byType(Card),
          )
          .first,
    );
    final today_ = r('Today');
    final streak = r('Streak');
    final week = r('This week');
    final overall = r('Overall');
    expect(heat.width, greaterThan(today_.width * 1.8), reason: 'full width');
    expect(today_.top, greaterThan(heat.bottom - 1));
    expect((today_.top - streak.top).abs(), lessThan(1), reason: 'same row');
    expect((week.top - overall.top).abs(), lessThan(1), reason: 'same row');
    expect(week.top, greaterThan(today_.bottom - 1), reason: 'second row');
    expect((today_.left - week.left).abs(), lessThan(1), reason: 'same column');
    await shutDown(tester);
  });

  testWidgets('Mine with no tasks shows a hint', (tester) async {
    await pumpApp(tester);
    await openTab(tester, 'Mine');
    expect(find.textContaining('Give your tasks a due date'), findsOneWidget);
    expect(find.text('Nothing scheduled today.'), findsOneWidget);
    await shutDown(tester);
  });
}

DateTime dateOnlyForTest(DateTime d) => DateTime(d.year, d.month, d.day);
