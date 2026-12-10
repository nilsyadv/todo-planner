import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/diagnostics/error_reporting.dart';

void main() {
  setUp(AppErrorLog.clear);

  test('records errors, newest last, and keeps only the last 30', () {
    for (var i = 0; i < 35; i++) {
      AppErrorLog.record('boom $i', null, where: 'test');
    }
    final log = AppErrorLog.recent;
    expect(log, hasLength(30));
    expect(log.first, contains('boom 5'));
    expect(log.last, contains('boom 34'));
  });

  test('the list handed out cannot be edited', () {
    AppErrorLog.record('x', null);
    expect(() => AppErrorLog.recent.add('y'), throwsUnsupportedError);
  });
}
