import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/export/data/tasks_pdf.dart';
import 'package:planner/features/export/domain/task_export.dart';

import '../../support/drawer_nav.dart';
import '../../support/task_builders.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);
  final now = DateTime(2026, 11, 27, 12);

  test('rows: sorted by due date, undated last, status words', () {
    final rows = exportRows(
      [
        oneOff('undated'),
        oneOff('late', due: DateTime(2026, 11, 20)),
        oneOff('done', due: DateTime(2026, 11, 22), done: true),
        oneOff('soon', due: DateTime(2026, 11, 30, 9), hasTime: true),
      ],
      const {},
      now: now,
    );
    expect(rows.map((r) => r.title), ['late', 'done', 'soon', 'undated']);
    expect(rows.map((r) => r.status), ['Overdue', 'Done', 'Open', 'Open']);
    expect(rows[2].due, '2026-11-30 09:00');
    expect(rows[0].due, '2026-11-20');
  });

  test('csv quotes commas, quotes and line breaks; blocks formulas', () {
    final csv = buildTasksCsv(
      exportRows(
        [
          oneOff('a', title: 'Buy milk, eggs'),
          oneOff('b', title: 'Say "hi"'),
          oneOff('c', title: '=SUM(A1:A2)'),
        ],
        const {},
        now: now,
      ),
    );
    expect(csv.startsWith('﻿Title,Category,Due'), isTrue);
    expect(csv, contains('"Buy milk, eggs"'));
    expect(csv, contains('"Say ""hi"""'));
    expect(csv, contains("'=SUM(A1:A2)"));
    expect(csv.split('\r\n').length, 5); // header + 3 rows + trailing
  });

  test('pdf is a real PDF', () async {
    final bytes = await buildTasksPdf(
      exportRows([oneOff('a')], const {}, now: now),
      title: 'Tasks',
    );
    expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
  });

  testWidgets('Backup screen exports tasks as CSV', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'Backup & restore');
    final tile = find.text('Export tasks as CSV');
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(app.backupFiles.savedBytes, hasLength(1));
    expect(app.backupFiles.savedBytes.single.mime, 'text/csv');
    expect(app.backupFiles.savedBytes.single.name, endsWith('.csv'));
    await app.shutDown(tester);
  });
}
