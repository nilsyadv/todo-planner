import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/planner/domain/week_prompt.dart';

import '../support/task_builders.dart';
import '../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);
  final today = DateTime(2026, 11, 27);

  test('lists open tasks by due date, skips done ones', () {
    final text = buildWeekPlanPrompt([
      oneOff('b', due: DateTime(2026, 12, 2), title: 'Write report'),
      oneOff('a', due: DateTime(2026, 11, 28), title: 'Buy gift'),
      oneOff('x', due: DateTime(2026, 11, 29), title: 'Done thing', done: true),
      oneOff('c', title: 'Someday idea'),
    ], today);
    expect(text, startsWith('Plan my week starting Fri 27 Nov'));
    expect(text.indexOf('Buy gift') < text.indexOf('Write report'), isTrue);
    expect(text, contains('Buy gift (due Sat 28 Nov)'));
    expect(text, contains('- Someday idea\n'.trim()));
    expect(text, isNot(contains('Done thing')));
  });

  test('no tasks: just the ask', () {
    expect(buildWeekPlanPrompt(const [], today), isNot(contains('open tasks')));
  });

  test('never longer than the limit', () {
    final many = [
      for (var i = 0; i < 300; i++)
        oneOff('t$i', title: 'A fairly long task title number $i'),
    ];
    final text = buildWeekPlanPrompt(many, today);
    expect(text.length, lessThanOrEqualTo(1900));
    expect(text, endsWith('...and more'));
  });

  testWidgets('Plan my week fills the goal box for review', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(find.byTooltip('AI planner'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plan my week'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField).first);
    expect(field.controller!.text, startsWith('Plan my week starting'));
    await app.shutDown(tester);
  });
}
