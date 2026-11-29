import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/widget/domain/widget_payload.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import '../../support/task_builders.dart';

void main() {
  setUpAll(tz_data.initializeTimeZones);

  // Wednesday 10 June 2026.
  final now = DateTime(2026, 6, 10, 15);
  DateTime day(int d) => DateTime(2026, 6, d);

  TodayWidgetPayload build(List<dynamic> tasks, {int? maxItems}) =>
      buildTodayWidgetPayload(
        tasks.cast(),
        now,
        maxItems: maxItems ?? widgetMaxItems,
      );

  test('only today, open first (all-day then by time), done last', () {
    final p = build([
      oneOff(
        'done-early',
        due: DateTime(2026, 6, 10, 7),
        hasTime: true,
        done: true,
      ),
      oneOff('open-late', due: DateTime(2026, 6, 10, 18), hasTime: true),
      oneOff('all-day', due: day(10)),
      oneOff('open-early', due: DateTime(2026, 6, 10, 8), hasTime: true),
      oneOff('yesterday', due: day(9)),
      oneOff('tomorrow', due: day(11)),
      oneOff('undated'),
    ]);
    expect(p.items.map((i) => i.id), [
      'all-day',
      'open-early',
      'open-late',
      'done-early',
    ]);
    expect(p.items.map((i) => i.done), [false, false, false, true]);
    expect(p.total, 4);
    expect(p.done, 1);
  });

  test('time label only for timed tasks', () {
    final p = build([
      oneOff('a', due: day(10)),
      oneOff('b', due: DateTime(2026, 6, 10, 9, 30), hasTime: true),
    ]);
    expect(p.items[0].time, '');
    // intl puts a narrow no-break space (U+202F) before AM/PM.
    expect(p.items[1].time.replaceAll('\u202f', ' '), '9:30 AM');
  });

  test('recurring: today occurrence with its identity, skipped left out', () {
    final p = build([
      daily('rec', start: DateTime(2026, 6, 8, 12)),
      daily(
        'skipped',
        start: DateTime(2026, 6, 8, 12),
        skipped: {DateTime(2026, 6, 10, 12)},
      ),
    ]);
    expect(p.items, hasLength(1));
    final item = p.items.single;
    expect(item.id, 'rec');
    expect(item.recurring, isTrue);
    expect(item.occurrenceMs, ms(DateTime(2026, 6, 10, 12)));
    expect(p.total, 1);
  });

  test('a completed occurrence is shown as done', () {
    final p = build([
      daily(
        'rec',
        start: DateTime(2026, 6, 8, 12),
        done: {DateTime(2026, 6, 10, 12)},
      ),
    ]);
    expect(p.items.single.done, isTrue);
    expect(p.done, 1);
  });

  test('maxItems truncates the list but not the totals', () {
    final p = build([
      for (var i = 0; i < 5; i++) oneOff('t$i', due: day(10)),
    ], maxItems: 3);
    expect(p.items, hasLength(3));
    expect(p.total, 5);
  });

  test('date strings', () {
    final p = build(const []);
    expect(p.date, '2026-06-10');
    expect(p.label, 'Wed, Jun 10');
    expect(p.total, 0);
    expect(p.items, isEmpty);
  });

  test('JSON matches what TodayWidgetProvider.kt reads', () {
    final p = build([
      oneOff(
        'x',
        due: DateTime(2026, 6, 10, 9),
        hasTime: true,
        title: 'Pay "rent"',
      ),
    ]);
    final json = jsonDecode(p.toJsonString()) as Map<String, dynamic>;
    expect(json.keys.toSet(), {'date', 'label', 'total', 'done', 'items'});
    final item = (json['items'] as List).single as Map<String, dynamic>;
    expect(item.keys.toSet(), {'id', 'title', 'time', 'done', 'rec', 'occ'});
    expect(item['title'], 'Pay "rent"'); // quotes survive encoding
    expect(item['done'], false);
    expect(item['rec'], false);
    expect(item['occ'], isA<int>());
  });
}
