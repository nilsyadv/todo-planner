import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:planner/features/tasks/presentation/widgets/task_details_fields.dart';

void main() {
  /// Hosts the form with a live draft, like the create/edit screens do.
  Future<ValueNotifier<TaskDraft>> pump(
    WidgetTester tester,
    TaskDraft initial,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final draft = ValueNotifier(initial);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<TaskDraft>(
            valueListenable: draft,
            builder: (_, d, _) => SingleChildScrollView(
              child: TaskDetailsFields(
                draft: d,
                categories: const [],
                onChanged: (n) => draft.value = n,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return draft;
  }

  Future<void> pickTime(WidgetTester tester) async {
    // The button shows the time once one is set, so find it by its icon.
    await tester.tap(find.widgetWithIcon(OutlinedButton, Icons.schedule));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
  }

  final today = DateTime(2026, 11, 24);

  testWidgets('setting a time adds an "At time" reminder', (tester) async {
    final draft = await pump(tester, TaskDraft(title: 'x', dueAt: today));
    expect(draft.value.reminderOffsets, isEmpty);

    await pickTime(tester);

    expect(draft.value.hasDueTime, isTrue);
    expect(draft.value.reminderOffsets, [0]);
    // It is visible, so the user can see it and untick it.
    final chip = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'At time'),
    );
    expect(chip.selected, isTrue);
  });

  testWidgets('the user can untick it, and changing the time keeps that', (
    tester,
  ) async {
    final draft = await pump(tester, TaskDraft(title: 'x', dueAt: today));
    await pickTime(tester);
    expect(draft.value.reminderOffsets, [0]);

    await tester.tap(find.widgetWithText(FilterChip, 'At time'));
    await tester.pumpAndSettle();
    expect(draft.value.reminderOffsets, isEmpty);

    await pickTime(tester); // time already set: no auto-add this time
    expect(draft.value.reminderOffsets, isEmpty);
  });

  testWidgets(
    'editing the time of a task that has a time but no reminder adds one',
    (tester) async {
      // This is the "I changed the time, why no alarm?" case.
      final draft = await pump(
        tester,
        TaskDraft(
          title: 'x',
          dueAt: DateTime(2026, 11, 24, 18, 18),
          hasDueTime: true,
        ),
      );
      expect(draft.value.reminderOffsets, isEmpty);

      await pickTime(tester);
      expect(draft.value.reminderOffsets, [0]);
    },
  );

  testWidgets('reminders the user already chose are left alone', (
    tester,
  ) async {
    final draft = await pump(
      tester,
      TaskDraft(title: 'x', dueAt: today, reminderOffsets: const [30, 60]),
    );
    await pickTime(tester);
    expect(draft.value.reminderOffsets, [30, 60]);
  });

  testWidgets('a task that already had a time is not changed on open', (
    tester,
  ) async {
    final draft = await pump(
      tester,
      TaskDraft(title: 'x', dueAt: DateTime(2026, 11, 24, 9), hasDueTime: true),
    );
    expect(draft.value.reminderOffsets, isEmpty);
  });

  testWidgets('clearing the time does not add anything', (tester) async {
    final draft = await pump(tester, TaskDraft(title: 'x', dueAt: today));
    await pickTime(tester);
    await tester.tap(find.text('Clear time'));
    await tester.pumpAndSettle();
    expect(draft.value.hasDueTime, isFalse);
  });
}
