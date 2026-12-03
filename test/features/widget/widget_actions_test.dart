import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/db/app_database.dart';
import 'package:planner/features/tasks/data/drift_task_repository.dart';
import 'package:planner/features/tasks/domain/recurrence.dart';
import 'package:planner/features/tasks/domain/task.dart';
import 'package:planner/features/widget/data/widget_actions.dart';
import 'package:timezone/data/latest.dart' as tz_data;

void main() {
  setUpAll(tz_data.initializeTimeZones);

  group('parseWidgetLaunch', () {
    WidgetLaunch? parse(String s) => parseWidgetLaunch(Uri.parse(s));

    test('new task, open, task id', () {
      expect(parse('planner://widget/new')!.kind, WidgetLaunchKind.newTask);
      expect(parse('planner://widget/open')!.kind, WidgetLaunchKind.open);
      final t = parse('planner://widget/task?id=abc-123')!;
      expect(t.kind, WidgetLaunchKind.task);
      expect(t.taskId, 'abc-123');
    });

    test('task without id falls back to open', () {
      expect(parse('planner://widget/task')!.kind, WidgetLaunchKind.open);
    });

    test('ignores other schemes, hosts and paths', () {
      expect(parse('https://widget/new'), isNull);
      expect(parse('planner://other/new'), isNull);
      expect(parse('planner://widget/unknown'), isNull);
      expect(parseWidgetLaunch(null), isNull);
    });
  });

  group('handleWidgetComplete', () {
    late AppDatabase db;
    late DriftTaskRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftTaskRepository(db);
    });
    tearDown(() => db.close());

    Uri complete(String id, {int? occ, bool rec = false, bool to = true}) =>
        Uri(
          scheme: 'planner',
          host: 'widget',
          path: '/complete',
          queryParameters: {
            'id': id,
            if (occ != null) 'occ': '$occ',
            'rec': rec ? '1' : '0',
            'to': to ? '1' : '0',
          },
        );

    Future<Task> read(String id) async => (await repo.watchTask(id).first)!;

    test('toggles a one-off task done and back', () async {
      final id = await repo.createTask(const TaskDraft(title: 'a'));

      expect(await handleWidgetComplete(complete(id), repo), isTrue);
      expect((await read(id)).isDone, isTrue);

      expect(await handleWidgetComplete(complete(id, to: false), repo), isTrue);
      expect((await read(id)).isDone, isFalse);
    });

    test('repeating task: only the tapped occurrence changes', () async {
      final n = DateTime.now();
      final today = DateTime(n.year, n.month, n.day);
      final id = await repo.createTask(
        TaskDraft(
          title: 'r',
          dueAt: today,
          repeat: const RepeatRule(frequency: RepeatFrequency.daily),
        ),
      );
      final occ = (await read(id)).dueAt!;

      await handleWidgetComplete(
        complete(id, occ: occ.millisecondsSinceEpoch, rec: true),
        repo,
      );
      var t = await read(id);
      expect(t.isDone, isFalse);
      expect(t.dueAt!.isAfter(occ), isTrue); // moved on to the next one

      await handleWidgetComplete(
        complete(id, occ: occ.millisecondsSinceEpoch, rec: true, to: false),
        repo,
      );
      t = await read(id);
      expect(t.dueAt!.isAtSameMomentAs(occ), isTrue);
    });

    test('ignores unrelated URIs and missing ids', () async {
      expect(await handleWidgetComplete(null, repo), isFalse);
      expect(
        await handleWidgetComplete(Uri.parse('planner://widget/new'), repo),
        isFalse,
      );
      expect(
        await handleWidgetComplete(
          Uri.parse('other://widget/complete?id=x'),
          repo,
        ),
        isFalse,
      );
      expect(
        await handleWidgetComplete(
          Uri.parse('planner://widget/complete'),
          repo,
        ),
        isFalse,
      );
    });
  });
}
