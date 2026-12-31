import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show SwitchListTile;
import 'package:planner/core/notifications/notification_providers.dart';
import 'package:planner/features/settings/domain/app_settings.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/daily_summary.dart';
import 'package:planner/features/tasks/domain/task.dart';

import '../../support/drawer_nav.dart';
import '../../support/task_builders.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  // Fri 27 Nov 2026, 07:00: before the 8:00 morning summary.
  final now = DateTime(2026, 11, 27, 7);

  List<SummaryNotification> plan(
    List<Task> tasks, {
    bool morning = true,
    bool evening = true,
    DateTime? at,
  }) => planDailySummaries(
    tasks: tasks,
    now: at ?? now,
    morning: morning,
    morningMinutes: 8 * 60,
    evening: evening,
    eveningMinutes: 20 * 60,
  );

  test('nothing when both are off', () {
    expect(
      plan(
        [oneOff('a', due: DateTime(2026, 11, 27))],
        morning: false,
        evening: false,
      ),
      isEmpty,
    );
  });

  test('morning: count and the first timed task', () {
    final p = plan([
      oneOff(
        'b',
        due: DateTime(2026, 11, 27, 14),
        hasTime: true,
        title: 'Dentist',
      ),
      oneOff(
        'a',
        due: DateTime(2026, 11, 27, 9, 30),
        hasTime: true,
        title: 'Team sync',
      ),
      oneOff('c', due: DateTime(2026, 11, 27), title: 'Buy milk'),
    ], evening: false);
    final m = p.firstWhere((n) => n.at == DateTime(2026, 11, 27, 8));
    expect(m.title, 'Good morning');
    expect(m.body, 'Today: 3 tasks. First: Team sync at 9:30 AM.');
  });

  test('morning: untimed tasks name the first one; singular', () {
    final p = plan([
      oneOff('c', due: DateTime(2026, 11, 27), title: 'Buy milk'),
    ], evening: false);
    expect(p.single.body, 'Today: 1 task. First: Buy milk.');
  });

  test('days with nothing planned get no morning summary', () {
    final p = plan([
      oneOff('a', due: DateTime(2026, 11, 30), title: 'Later'),
    ], evening: false);
    expect(p.map((n) => n.at), [DateTime(2026, 11, 30, 8)]);
  });

  test('done and skipped tasks are not counted', () {
    final p = plan([
      oneOff('a', due: DateTime(2026, 11, 27), done: true),
      oneOff('b', due: DateTime(2026, 11, 27), title: 'Open one'),
    ], evening: false);
    expect(p.single.body, startsWith('Today: 1 task.'));
  });

  test('evening today: what is left; none left = no message', () {
    final open = plan([
      oneOff('a', due: DateTime(2026, 11, 27), title: 'X'),
    ], morning: false);
    expect(open.single.at, DateTime(2026, 11, 27, 20));
    expect(open.single.body, startsWith('1 task left today.'));

    final none = plan([
      oneOff('a', due: DateTime(2026, 11, 27), done: true),
    ], morning: false);
    expect(none, isEmpty);
  });

  test('evening on later days is a generic nudge, only if tasks exist', () {
    final p = plan([oneOff('a', due: DateTime(2026, 11, 28))], morning: false);
    expect(p.single.at, DateTime(2026, 11, 28, 20));
    expect(p.single.body, 'How did today go? Tick off what you finished.');
  });

  test('moments in the past are not planned', () {
    final late = plan([
      oneOff('a', due: DateTime(2026, 11, 27)),
    ], at: DateTime(2026, 11, 27, 21));
    expect(late, isEmpty, reason: 'both times today have passed');
  });

  test('ids stay in the summary range and are unique', () {
    final p = plan([
      for (var d = 27; d <= 30; d++) oneOff('t$d', due: DateTime(2026, 11, d)),
    ]);
    final ids = p.map((n) => n.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.every(isSummaryId), isTrue);
    expect(isSummaryId(1234), isFalse);
  });

  testWidgets('settings turn summaries on and the plan reaches the scheduler', (
    tester,
  ) async {
    final n = DateTime.now();
    final app = TestApp();
    await DriftTaskRepository(app.db).createTask(
      TaskDraft(
        title: 'Pay rent',
        dueAt: DateTime(n.year, n.month, n.day + 1, 10),
        hasDueTime: true,
      ),
    );
    await app.pump(tester);
    // Water alerts share the summary channel; only count real summaries.
    List<SummaryNotification> summaries() => [
      for (final s in app.scheduler.summaries)
        if (s.id < waterAlertIdBase) s,
    ];
    expect(summaries(), isEmpty, reason: 'off by default');

    await openFromDrawer(tester, 'Settings');
    final morning = find.widgetWithText(SwitchListTile, 'Morning plan');
    await tester.ensureVisible(morning);
    await tester.tap(morning);
    await tester.pumpAndSettle();

    expect(app.settingsStore.settings.summaryMorning, isTrue);
    expect(app.scheduler.permissionRequests, greaterThan(0));
    expect(summaries(), isNotEmpty);
    expect(summaries().first.body, contains('Pay rent'));
    await app.shutDown(tester);
  });

  test('settings round trip', () {
    const s = AppSettings(summaryMorning: true, summaryMorningMinutes: 450);
    expect(s.copyWith(summaryEvening: true).summaryMorningMinutes, 450);
    expect(const AppSettings().summaryMorning, isFalse);
  });
}
