import 'package:flutter_test/flutter_test.dart';

import 'support/drawer_nav.dart';

import 'package:material_ui/material_ui.dart';
import 'package:planner/core/widgets/popup.dart';
import 'package:planner/features/focus_blocking/domain/focus_block.dart';
import 'package:planner/features/goals/data/drift_goal_repository.dart';
import 'package:planner/features/goals/domain/goal.dart';
import 'package:planner/features/habits/data/drift_habit_repository.dart';
import 'package:planner/features/planner/domain/ai_plan.dart';
import 'package:planner/features/planner/domain/planner_settings.dart';
import 'package:planner/features/focus/data/drift_focus_repository.dart';
import 'package:planner/features/habits/domain/habit.dart' show dayKey;
import 'package:planner/features/money/data/drift_money_repository.dart';
import 'package:planner/features/money/domain/money.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/task.dart';

import 'package:planner/features/tasks/presentation/widgets/task_tile.dart';

import 'support/test_app.dart';

/// Every screen on a small phone (320 x 568) with the system font at 200%.
/// Flutter reports a layout overflow as an exception, so an overflow anywhere
/// fails the test. Long lists are scrolled so lazily built rows are checked too.
/// The page's up-down scrollables (the top pill row scrolls sideways).
final _vertical = find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

void main() {
  setUpAll(TestApp.setUpAll);

  const small = Size(320, 568);
  const bigText = 2.0;

  /// The page's own list. `find.byType(Scrollable).first` can be the inner
  /// scrollable of a text field or of a route underneath.
  Finder scrollableOf() {
    final lists = find.byType(ListView);
    if (lists.evaluate().isNotEmpty) {
      return find
          .descendant(of: lists.last, matching: find.byType(Scrollable))
          .first;
    }
    return find.byType(Scrollable).last;
  }

  /// Taps [text], scrolling the first scrollable to it if it is not built or
  /// not on screen yet (lists are lazy, and at 2x font and 320 px a lot is
  /// below the fold).
  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text);
    if (target.evaluate().isEmpty) {
      // Back to the top first: the target may be above where we are.
      await tester.drag(
        scrollableOf(),
        const Offset(0, 5000),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
    }
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(target, 200, scrollable: scrollableOf());
    }
    await tester.ensureVisible(target.first);
    await tester.pumpAndSettle();
    // The length of a lazy list is a guess at first, so that can stop short.
    for (
      var i = 0;
      i < 10 && tester.getCenter(target.first).dy > small.height - 30;
      i++
    ) {
      await tester.drag(scrollableOf(), const Offset(0, -200));
      await tester.pumpAndSettle();
    }
    await tester.tap(target.first);
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester, String item) =>
      openFromDrawer(tester, item);

  Future<void> tab(WidgetTester tester, String label) async {
    await openFromDrawer(tester, label);
  }

  /// Scrolls the first scrollable to its end in steps, pumping each.
  Future<void> scrollThrough(WidgetTester tester) async {
    final scrollable = _vertical;
    if (scrollable.evaluate().isEmpty) return;
    for (var i = 0; i < 8; i++) {
      await tester.drag(
        scrollable.first,
        const Offset(0, -250),
        warnIfMissed: false,
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  /// Page headers scroll with the page: brings them back.
  Future<void> toTop(WidgetTester tester) async {
    await tester.drag(
      _vertical.first,
      const Offset(0, 5000),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
  }

  const longTitle =
      'Prepare the quarterly presentation for the whole leadership team and '
      'collect feedback from every department before Friday';

  Future<TestApp> app(WidgetTester tester, {bool seed = true}) async {
    final a = TestApp();
    if (seed) {
      final n = DateTime.now();
      final today = DateTime(n.year, n.month, n.day);
      final repo = DriftTaskRepository(a.db);
      final cat = (await a.db.select(a.db.categories).get()).first.id;
      await repo.createTask(
        TaskDraft(
          title: longTitle,
          notes: 'Notes ' * 40,
          categoryId: cat,
          priority: Priority.high,
          isStarred: true,
          dueAt: today.add(const Duration(hours: 9)),
          hasDueTime: true,
          repeat: const RepeatRule(
            frequency: RepeatFrequency.weekly,
            interval: 2,
            // Every day, so it always has an occurrence today (the home page
            // lists only today's tasks).
            weekdays: {1, 2, 3, 4, 5, 6, 7},
          ),
          reminderOffsets: const [0, 5, 10, 30, 60, 1440],
          subtaskTitles: ['A very long checklist item ' * 4, 'Short'],
        ),
      );
      await repo.createTask(TaskDraft(title: 'Pay rent', dueAt: today));
      await repo.createTask(const TaskDraft(title: 'No date'));
    }
    await a.pump(tester, size: small, textScale: bigText);
    return a;
  }

  testWidgets('today and search', (tester) async {
    final a = await app(tester);
    await scrollThrough(tester);
    await tester.drag(
      _vertical.first,
      const Offset(0, 3000),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    await searchTasks(tester);
    expect(find.text('3 open tasks'), findsOneWidget);
    await scrollThrough(tester);
    await a.shutDown(tester);
  });

  testWidgets('calendar: month, week, day', (tester) async {
    final a = await app(tester);
    await tab(tester, 'Calendar');
    await scrollThrough(tester);
    for (final item in ['Week', 'Day']) {
      await tester.tap(find.text(item).first);
      await tester.pumpAndSettle();
      await scrollThrough(tester);
    }
    await a.shutDown(tester);
  });

  testWidgets('clock', (tester) async {
    final a = await app(tester);
    await tab(tester, 'Focus clock');
    await scrollThrough(tester);
    await a.shutDown(tester);
  });

  testWidgets('habits: long names, dialog', (tester) async {
    final a = await app(tester);
    final repo = DriftHabitRepository(a.db);
    await repo.createHabit(
      name: longTitle.substring(0, 58),
      colorValue: 0xFF26A69A,
    );
    await repo.createHabit(
      name: 'Read',
      colorValue: 0xFFEC407A,
      weekdays: 0x1F,
    );
    await tab(tester, 'Habits');
    await scrollThrough(tester);
    await toTop(tester);
    await tester.tap(find.byTooltip('New habit'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(Popup),
      const Offset(0, -300),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    await a.shutDown(tester);
  });

  testWidgets('progress: week, month, year', (tester) async {
    final a = await app(tester);
    await DriftHabitRepository(a.db)
        .createHabit(name: longTitle.substring(0, 58), colorValue: 0xFF26A69A);
    final now = DateTime.now();
    final goals = DriftGoalRepository(a.db);
    for (final m in [now.month - 1, now.month]) {
      await goals.createGoal(
        title: longTitle.substring(0, 58),
        month: monthKey(DateTime(now.year, m)),
        kind: GoalKind.number,
        target: 123456,
        unit: 'kilometres',
      );
    }
    await tab(tester, 'Mine');
    await scrollThrough(tester);
    for (final p in ['Month', 'Year']) {
      await tapText(tester, p);
      await scrollThrough(tester);
    }
    await a.shutDown(tester);
  });

  testWidgets('weekly review and pomodoro', (tester) async {
    final a = await app(tester);
    await tab(tester, 'Mine');
    await tapText(tester, 'Weekly review');
    await scrollThrough(tester);
    await toTop(tester);
    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tab(tester, 'Pomodoro');
    await scrollThrough(tester);
    await a.shutDown(tester);
  });

  testWidgets('pomodoro with a plan, and the focus history', (tester) async {
    final a = await app(tester);
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final id = await DriftTaskRepository(a.db)
        .createTask(TaskDraft(title: longTitle, dueAt: day));
    final focus = DriftFocusRepository(a.db);
    await focus.setPlan(id, dayKey(day), 8);
    for (var h = 1; h < 8; h++) {
      await focus.addSession(
        taskId: h.isEven ? id : null,
        startedAt: day.add(Duration(hours: h)),
        seconds: h * 600,
        plannedSeconds: 3000,
      );
    }
    await tab(tester, 'Pomodoro');
    await tapText(tester, 'Start');
    await tester.pump(const Duration(seconds: 1));
    await scrollThrough(tester);
    await toTop(tester);
    await tapText(tester, 'Stop and save');
    await tapText(tester, 'See all history');
    expect(find.text('Focus history'), findsOneWidget);
    await scrollThrough(tester);
    await a.shutDown(tester);
  });

  testWidgets('focus blocking', (tester) async {
    final a = await app(tester);
    a.focusBlock.statusValue = const FocusBlockStatus();
    await tab(tester, 'Settings');
    await tapText(tester, 'Focus blocking');
    await scrollThrough(tester);
    await a.shutDown(tester);
  });

  testWidgets('about and the tour', (tester) async {
    final a = await app(tester);
    await tab(tester, 'About');
    await scrollThrough(tester);
    await tapText(tester, 'Take the tour');
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    await a.shutDown(tester);
  });

  testWidgets('categories and templates, dialog', (tester) async {
    final a = await app(tester);
    await openMenu(tester, 'Categories');
    await scrollThrough(tester);
    await toTop(tester);
    await tester.tap(find.byTooltip('Add category'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(Popup),
      const Offset(0, -300),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await toTop(tester);
    await tester.tap(find.text('Templates'));
    await tester.pumpAndSettle();
    await scrollThrough(tester);
    await a.shutDown(tester);
  });

  testWidgets('money: long names, big amounts, dialogs', (tester) async {
    final a = await app(tester, seed: false);
    final repo = DriftMoneyRepository(a.db);
    final n = DateTime.now();
    final day = moneyDayKey(n);
    await repo.addEntry(
      income: true,
      title: longTitle,
      amountCents: 99999999,
      day: day,
    );
    await repo.addEntry(
      income: false,
      title: longTitle,
      amountCents: 123456789,
      day: day,
      category: 'loans',
    );
    final bill = await repo.createBill(
      name: longTitle.substring(0, 60),
      amountCents: 98765432,
      dueDay: 1,
      category: 'fun',
    );
    await repo.setBillPaid(bill, monthKey(n), true, 98765432);
    await openMenu(tester, 'Money');
    await scrollThrough(tester);
    await tester.drag(
      _vertical.first,
      const Offset(0, 5000),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byTooltip('Add a bill'),
      200,
      scrollable: _vertical.first,
    );
    await tester.ensureVisible(find.byTooltip('Add a bill'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add a bill'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(Popup),
      const Offset(0, -300),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await a.shutDown(tester);
  });

  testWidgets('create task: both steps', (tester) async {
    final a = await app(tester, seed: false);
    await tester.tap(find.byTooltip('New task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), longTitle);
    await tester.pump();
    await tapText(tester, 'Add details');
    await scrollThrough(tester);
    await a.shutDown(tester);
  });

  testWidgets('edit task with everything set', (tester) async {
    final a = await app(tester);
    await searchTasks(tester, 'quarterly');
    await tester.tap(
      find.descendant(
        of: find.byType(TaskTile),
        matching: find.textContaining('Prepare the quarterly'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Edit task'), findsOneWidget);
    await scrollThrough(tester);
    await a.shutDown(tester);
  });

  testWidgets('custom repeat dialog', (tester) async {
    final a = await app(tester, seed: false);
    await tester.tap(find.byTooltip('New task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'x');
    await tester.pump();
    await tapText(tester, 'Add details');
    await tapText(tester, 'Custom…');
    await tapText(tester, 'Done'); // closes the repeat dialog
    await a.shutDown(tester);
  });

  testWidgets('categories', (tester) async {
    final a = await app(tester);
    await openMenu(tester, 'Manage categories');
    await tester.tap(find.byTooltip('Add category'));
    await tester.pumpAndSettle();
    await a.shutDown(tester);
  });

  testWidgets('settings', (tester) async {
    final a = await app(tester);
    await openMenu(tester, 'Settings');
    await scrollThrough(tester);
    await a.shutDown(tester);
  });

  testWidgets('templates and a template review', (tester) async {
    final a = await app(tester);
    await openMenu(tester, 'Templates');
    await scrollThrough(tester);
    await tapText(tester, 'Work');
    await scrollThrough(tester);
    await a.shutDown(tester);
  });

  testWidgets('AI planner: setup, input, results', (tester) async {
    final a = await app(tester);
    a.plannerApi.result = AiPlan.fromJson({
      'summary': 'A long summary that explains the whole plan in some detail',
      'tasks': [
        {
          'title': longTitle,
          'date': '2026-11-25',
          'time': '09:00',
          'priority': 'high',
          'category': 'Study',
          'subtasks': ['one', 'two'],
          'repeat': {
            'frequency': 'weekly',
            'interval': 2,
            'weekdays': [1, 3, 5],
          },
        },
        {'title': 'Short'},
      ],
    });
    await openFromDrawer(tester, 'AI planner');
    await tester.enterText(find.byType(TextField), longTitle * 3);
    await tester.pump();
    // The button is below the fold at this size: scroll the page, not the
    // text field under the finger.
    await tester.drag(
      find.byType(ListView).last,
      const Offset(0, -450),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    expect(find.text('Add 2 tasks'), findsOneWidget);
    await scrollThrough(tester);
    await a.shutDown(tester);
  });

  testWidgets('AI planner settings sheet and error card', (tester) async {
    final a = await app(tester);
    a.plannerStore.settings = const PlannerSettings(); // not set up yet
    await openFromDrawer(tester, 'AI planner');
    await tester.tap(find.byTooltip('AI planner settings'));
    await tester.pumpAndSettle();
    await scrollThrough(tester);
    await a.shutDown(tester);
  });

  testWidgets('backup and restore', (tester) async {
    final a = await app(tester);
    await openMenu(tester, 'Backup & restore');
    await scrollThrough(tester);
    await a.shutDown(tester);
  });
}
